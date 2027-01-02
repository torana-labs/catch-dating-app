import * as admin from "firebase-admin";
import {programWhatsappPermission} from "../programWhatsappPermission";
import type {Firestore} from "firebase-admin/firestore";
import {
  metaWhatsappAppId,
  metaWhatsappAppSecret,
  metaWhatsappConfigId,
} from "../organizerMessagingSetup";
import {
  MetaWhatsappProvider,
  OrganizerTokenStore,
  metaWhatsappGraphVersion,
} from "../../../platform/delivery/organizerWhatsappProvider";
import {messageTypeForSetting} from
  "../../../platform/messaging/messageTypes";
import type {HandPush} from "../../../platform/messaging/openChannel";
import {
  localDay,
  localMinute,
  quietHoursEnd,
  sendingLimits,
  type SendingLimits,
} from "../../../platform/messaging/quietHours";
import {sendMessage, type Message, type SendToDevice} from
  "../../../platform/messaging/sendMessage";
import {
  activityNotificationId,
  createActivityNotificationIfAbsent,
  type ActivityNotificationType,
} from "../../../platform/push/notifications";
import type {
  OrganizerContactChannelStateDocument,
  OrganizerContactDocument,
  OrganizerProgramDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import type {MomentScope} from "./momentModel";
import {ACTIVITY_TYPES, momentPushCopy} from "./momentPushCopy";
import type {ResolvedRecipient} from "./momentDocuments";
import type {ConsentFacts} from "./momentPolicy";
import type {MomentRunnerDeps} from "./momentRunner";
import type {ProgramMomentSends} from "../programMomentSends";
import {deliverAutomationMessage} from
  "../automationMomentDelivery";
import {contactPermissionRef, contactPermissionStatus,
  readContactPermission} from "../../../platform/contact/contactPermissions";
import {organizerContactChannelStateId} from
  "../../audience/contactChannelState";

/**
 * Production seams for the moment runner. The runner decides who/whether;
 * this module owns how: Meta WhatsApp template sends produce durable
 * intents dispatched by the shared delivery core, FCM + activity items
 * go through platform/notifications, and consent facts come from household
 * consent or user notification preferences.
 */

// Activity items carry only types every shipped Consumer build can decode
// (an unknown type fails the whole activity list there). Other push types,
// such as eventFeedback, keep their own push type and copy, while the item
// falls back to organizerUpdate and still opens the event from its ids.

export function buildMomentRunnerDeps(
  programs: ProgramMomentSends,
  overrides?: Partial<MomentRunnerDeps> & {
    sendNotification?: SendToDevice;
    sendProgramFcm?: HandPush;
  },
): MomentRunnerDeps {
  const firestore = overrides?.firestore ?? (() => admin.firestore());
  const tokenStore = new OrganizerTokenStore();
  const provider = () => new MetaWhatsappProvider({
    appId: metaWhatsappAppId.value(),
    appSecret: metaWhatsappAppSecret.value(),
    configId: metaWhatsappConfigId.value(),
    graphVersion: metaWhatsappGraphVersion.value(),
  });
  const timeZones = new Map<string, Promise<string>>();
  const timeZoneFor = (scope: MomentScope): Promise<string> => {
    const key = `${scope.kind}:${scopeIdOf(scope)}`;
    if (!timeZones.has(key)) {
      timeZones.set(key, loadLimits(firestore(), scope)
        .then((limits) => limits.timeZone));
    }
    return timeZones.get(key)!;
  };

  const deps: MomentRunnerDeps = {
    firestore,
    nowMillis: () => Date.now(),
    quietEndMillis: async (scope, nowMillis) => {
      const {quietHours, timeZone} = await loadLimits(firestore(), scope);
      return quietHoursEnd(quietHours, timeZone, nowMillis);
    },
    localDayKey: async (scope, nowMillis) =>
      localDay(nowMillis, await timeZoneFor(scope)),
    localMinuteOfDay: async (scope, nowMillis) =>
      localMinute(nowMillis, await timeZoneFor(scope)),
    quietHoursFor: async (scope) =>
      (await loadLimits(firestore(), scope)).quietHours,
    dailyCapFor: async (scope) =>
      (await loadLimits(firestore(), scope)).dailyLimit,
    pushCopyFor: (moment) => momentPushCopy(firestore(), moment),
    deliverProgramReminder: (params) => programs.deliverReminder({
      db: firestore(),
      provider: provider(),
      credentials: tokenStore,
      now: () => Date.now(),
      ...params,
    }),
    deliverProgramActivity: (params) => programs.deliverActivity({
      db: firestore(), now: overrides?.nowMillis ?? Date.now,
      send: overrides?.sendProgramFcm, ...params,
    }),
    programActivityJournals: programs.journals,
    deliverAutomationMessage: (params) => deliverAutomationMessage({
      db: firestore(),
      provider: provider(),
      credentials: tokenStore,
      now: () => Date.now(),
      ...params,
    }),
    sendPushToUid: (params) =>
      sendPush(firestore(), params, overrides?.sendNotification),
    writeStaffAttention: (params) =>
      staffAttention(firestore(), params, overrides?.sendNotification),
    loadConsentFacts: (recipient, moment) =>
      consentFacts(firestore(), recipient, moment.scope),
    ...overrides,
  };
  return deps;
}

// --- Scope facts -----------------------------------------------------------

function scopeIdOf(scope: MomentScope): string {
  return scope.kind === "event" ? scope.eventId :
    scope.kind === "program" ? scope.programId : scope.organizerId;
}

function scopeDocRef(db: Firestore, scope: MomentScope) {
  return scope.kind === "event" ?
    db.collection("events").doc(scope.eventId) :
    scope.kind === "program" ?
      db.collection("organizerPrograms").doc(scope.programId) :
      db.collection("organizers").doc(scope.organizerId);
}

async function loadLimits(db: Firestore, scope: MomentScope):
  Promise<SendingLimits> {
  return sendingLimits((await scopeDocRef(db, scope).get()).data());
}

// --- Delivery seams ----------------------------------------------------------

/** IDs are interpolated by the native route parser; preserve exact safe
 *  segments and withhold malformed/encoded routing rather than normalize. */
function routeSafeId(value: unknown): value is string {
  return typeof value === "string" && value.length > 0 && value.length <= 180 &&
    !/[^A-Za-z0-9_.~-]/.test(value) &&
    value !== "." && value !== "..";
}

async function sendPush(
  db: Firestore,
  params: {
    uid: string;
    appRole: "consumer" | "host";
    title: string;
    body: string;
    notificationType: string;
    preferenceKey: string;
    scope: MomentScope;
    runId: string;
    recipientKey: string;
  },
  sendToDevice?: SendToDevice,
): Promise<void> {
  const type = ACTIVITY_TYPES.has(params.notificationType) ?
    params.notificationType as ActivityNotificationType : "organizerUpdate";
  const consumerEvent = params.appRole === "consumer" &&
    params.scope.kind === "event";
  let organizerId: string | undefined;
  if (consumerEvent && params.scope.kind === "event" &&
      routeSafeId(params.scope.eventId)) {
    const event = (await db.collection("events").doc(params.scope.eventId)
      .get()).data();
    const candidate = event &&
      Object.prototype.hasOwnProperty.call(event, "organizerId") ?
      event.organizerId : event?.organizerId;
    if (routeSafeId(candidate)) organizerId = candidate;
  }
  const eventContext = params.scope.kind === "event" &&
      (!consumerEvent || organizerId !== undefined) ?
    {eventId: params.scope.eventId, ...(organizerId ? {organizerId} : {})} : {};
  // The durable send is the activity item; the user's push preference
  // gates only the FCM leg, matching the shipped reminder behavior.
  await createActivityNotificationIfAbsent(db, {
    id: activityNotificationId(type, `${params.runId}`),
    uid: params.uid,
    type,
    title: params.title,
    body: params.body,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
    ...eventContext,
  });
  if (consumerEvent && organizerId === undefined) return;
  const messageType = messageTypeForSetting(params.preferenceKey);
  if (!messageType) return;
  await ring(db, {
    type: messageType,
    uid: params.uid,
    app: params.appRole,
    content: {
      title: params.title,
      body: params.body,
      type: params.notificationType,
      notificationId: activityNotificationId(type, `${params.runId}`),
      recipientUid: params.uid,
      appRole: params.appRole,
      ...eventContext,
    },
  }, sendToDevice);
}

/** Throws when the push failed, so the runner tries the recipient again. */
async function ring(db: Firestore, message: Message,
  sendToDevice?: SendToDevice): Promise<void> {
  const outcome = await sendMessage(db, message, sendToDevice);
  if (outcome.status === "failed") throw outcome.error;
}

async function staffAttention(
  db: Firestore,
  params: {
    uid: string;
    duty: string;
    scopeIds: ReadonlyArray<string> | null;
    severity: "info" | "warning" | "urgent";
    title: string;
    scope: MomentScope;
    runId: string;
  },
  sendToDevice?: SendToDevice,
): Promise<void> {
  // Attention-item projection ownership lives in organizerAttention; the
  // durable signal to the staff member is an activity item + push.
  const id = activityNotificationId(
    "organizerUpdate", `${params.runId}_${params.uid}`);
  await createActivityNotificationIfAbsent(db, {
    id,
    uid: params.uid,
    type: "organizerUpdate",
    title: params.title,
    body: params.title,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
    ...(params.scope.kind === "event" ?
      {eventId: params.scope.eventId} : {}),
  });
  const userSnap = await db.collection("users").doc(params.uid).get();
  if (!userSnap.exists) return;
  await ring(db, {
    type: "staffTask",
    uid: params.uid,
    app: "host",
    content: {
      title: params.title,
      body: params.title,
      type: "organizerUpdate",
      notificationId: id,
      recipientUid: params.uid,
      appRole: "host",
    },
  }, sendToDevice);
}

// --- Consent facts ---------------------------------------------------------

async function consentFacts(
  db: Firestore,
  recipient: ResolvedRecipient,
  scope: MomentScope | undefined,
): Promise<ConsentFacts> {
  const facts: ConsentFacts = {};
  // CRM contacts carry permission + suppression state on organizer docs —
  // the same facts the delivery claim re-reads transactionally.
  if (recipient.recipientKey.startsWith("contact:")) {
    const contactId = recipient.recipientKey.slice("contact:".length);
    const contactSnap = await db.collection("organizerContacts")
      .doc(contactId).get();
    const contact = contactSnap.data() as
      | OrganizerContactDocument
      | undefined;
    if (!contact) return {communicationPermission: "unknown"};
    const sender = {kind: "organizer" as const,
      organizerId: contact.organizerId};
    const [permissionSnap, channelSnap] = await Promise.all([
      contact.linkedUid ?
        contactPermissionRef(db, contact.linkedUid, sender).get() :
        Promise.resolve(null),
      db.collection("organizerContactChannelStates")
        .doc(organizerContactChannelStateId(
          contact.organizerId, contactId)).get(),
    ]);
    const permission = readContactPermission(permissionSnap?.data(), sender);
    const channel = channelSnap.data() as
      | OrganizerContactChannelStateDocument
      | undefined;
    facts.communicationPermission = !contact.phoneE164 || !permission ?
      "unknown" :
      contactPermissionStatus(permission, "whatsapp:marketing",
        contact.phoneE164);
    facts.endpointSuppressed = channel?.adminSuppressed === true ||
      (channel?.suppressionStatus !== undefined &&
        channel.suppressionStatus !== "none");
    return facts;
  }
  if (recipient.householdId !== null) {
    const snap = await db.collection("programHouseholds")
      .doc(recipient.householdId).get();
    const consent = (snap.data() as Record<string, unknown> | undefined)
      ?.messagingConsent;
    if (typeof consent === "object" && consent !== null &&
        typeof (consent as {granted?: unknown}).granted === "boolean") {
      facts.householdConsentGranted =
        (consent as {granted: boolean}).granted;
    }
  }
  if (scope?.kind === "program" && recipient.endpoint.kind === "phone" &&
      facts.householdConsentGranted === undefined) {
    const program = (await db.collection("organizerPrograms")
      .doc(scope.programId).get()).data() as
      OrganizerProgramDocument | undefined;
    if (programWhatsappPermission(null, program) === "unconfirmed") {
      facts.awaitsHostConfirmation = true;
    }
  }
  return facts;
}
