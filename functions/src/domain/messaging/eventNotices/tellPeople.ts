import {Timestamp} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import type {EventDocument, EventRunUpdateDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import type {Channel} from "../../../platform/messaging/channels";
import {channelsForPhone} from "../../../platform/messaging/channels";
import {chooseChannels} from "../../../platform/messaging/chooser";
import {messageRules} from "../../../platform/messaging/messageTypes";
import {messageReachesApp, sendMessage, type Outcome, type SendToDevice}
  from "../../../platform/messaging/sendMessage";
import {
  activityNotificationId,
  allowsPushPreference,
  eventActivityNotificationCopy,
  type NotificationPreferenceDocument,
  setActivityNotificationInTransaction,
} from "../../../platform/push/notifications";
import {RECORDS_KEPT_MILLIS, updateId} from "../eventRunUpdates/tellGuests";
import {EVENT_RUN_UPDATES, isPractice} from "../eventRunUpdates/readUpdate";
import {loadAccountContact} from "../transactional/channels";
import {type BridgeConfig, bridgeConfig, lanesFor} from
  "../transactional/config";
import {prepareTransactionalMessages} from "../transactional/enqueue";
import {errorFacts} from "../../../platform/callables/errorFacts";
import type {Lane} from "../transactional/model";
import type {LoadAccountContact} from "../transactional/registry";
import {ourWhatsappPermission} from "../transactional/whatsappPermission";
import {TransactionalMessageWorker} from "../transactional/worker";
import {appNotices, type NoticeKind, noticeTypes, type Person} from
  "./people";

// Tells each person one piece of news about their event once, by the first
// way that reaches them: the app, then WhatsApp, then email. The record is
// made before anything is sent, so a repeated run tells nobody twice.

/** News the app keeps in its list of notifications even when nothing rings.
 * Bookings and reminders write their own entry where they are made. */
const LISTED_IN_APP: ReadonlySet<NoticeKind> = new Set(
  ["changed", "cancelled"]);

/** People told at once. */
const AT_ONCE = 20;

export interface TellPeopleDeps {
  now: () => number;
  config: () => BridgeConfig;
  account: LoadAccountContact;
  sendNotification?: SendToDevice;
  /** Sends a queued message now; the sweep sends what is left. */
  deliver: (db: FirebaseFirestore.Firestore, messageId: string) =>
    Promise<unknown>;
}

export const tellPeopleDeps: TellPeopleDeps = {
  now: Date.now,
  config: bridgeConfig,
  account: loadAccountContact,
  deliver: (db, messageId) =>
    new TransactionalMessageWorker(db).process(messageId),
};

export interface News {
  eventId: string;
  event: EventDocument;
  kind: NoticeKind;
  /** Names what happened. One person hears of one occurrence once. */
  occurrence: string;
  planChangeRevision?: number;
}

/**
 * Tells everyone listed.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {News} news What happened, and to which event.
 * @param {Person[]} people Who to tell.
 * @param {TellPeopleDeps} deps Senders; tests replace them.
 * @return {Promise<number>} How many were newly told.
 */
export async function tellPeople(db: FirebaseFirestore.Firestore, news: News,
  people: readonly Person[], deps: TellPeopleDeps = tellPeopleDeps):
  Promise<number> {
  let told = 0;
  const failed: unknown[] = [];
  for (let index = 0; index < people.length; index += AT_ONCE) {
    const results = await Promise.allSettled(people
      .slice(index, index + AT_ONCE)
      .map((person) => tellPerson(db, news, person, deps)));
    for (const result of results) {
      if (result.status === "rejected") failed.push(result.reason);
      else if (result.value) told++;
    }
  }
  // One person's failure never keeps the news from the rest. The trigger
  // runs again, and those already told are skipped.
  if (failed.length > 0) {
    logger.error("Some people were not told about their event.", {
      eventId: news.eventId, kind: news.kind, failed: failed.length,
      error: failed[0]});
    throw new Error("Event news is not finished and needs a retry");
  }
  return told;
}

async function tellPerson(db: FirebaseFirestore.Firestore, news: News,
  person: Person, deps: TellPeopleDeps): Promise<boolean> {
  const {eventId, event, kind} = news;
  const {uid, attendeeId} = person;
  const type = noticeTypes[kind];
  const settings = uid === null ? undefined : (await db.collection("users")
    .doc(uid).get()).data() as NotificationPreferenceDocument | undefined;
  const usesApp = messageRules[type].legs.flat().includes("app");
  const rings = usesApp && uid !== null && settings !== undefined &&
    await messageReachesApp(db, {type, uid, person: {settings}});
  const route = rings ? "app" :
    await laneFor(db, news, person, settings, deps);

  const now = deps.now();
  const id = updateId(eventId, person, news.occurrence);
  const ref = db.collection(EVENT_RUN_UPDATES).doc(id);
  const queue = (tx: FirebaseFirestore.Transaction, lane: Lane,
    createdAt: number) => prepareTransactionalMessages(db, tx, {
    context: {mode: "live", messageType: type, subjectId: id, uid},
    lanes: [lane], createdAt, now: Math.max(now, createdAt)});
  const listed = settings !== undefined && LISTED_IN_APP.has(kind);
  if (route === null && !listed) return false;

  const queued = await db.runTransaction(async (tx) => {
    if ((await tx.get(ref)).exists) return null;
    const message = route === null || route === "app" ? null :
      await queue(tx, route, now);
    if (listed) listInApp(tx, db, news, uid!);
    // With no way to reach them there is nothing to send twice.
    if (route === null) return [];
    tx.create(ref, {
      eventId, organizerId: event.organizerId!, kind, uid, attendeeId,
      entryId: null, contestId: null, roundIndex: null,
      ...(news.planChangeRevision === undefined ? {} :
        {planChangeRevision: news.planChangeRevision}),
      route, createdAtMillis: now,
      expireAt: Timestamp.fromMillis(now + RECORDS_KEPT_MILLIS),
    } satisfies EventRunUpdateDocument);
    message?.commit();
    return message?.messageIds ?? [];
  });
  if (queued === null || route === null) return false;
  if (route !== "app") {
    await deliver(db, queued, deps);
    return true;
  }

  const copy = eventActivityNotificationCopy(appNotices[kind], event);
  const outcome = await sendMessage(db, {type, uid: uid!,
    person: {settings}, content: {...copy, type: appNotices[kind], eventId,
      organizerId: event.organizerId}}, deps.sendNotification);
  if (!neverRang(outcome)) return true;
  // The phone is gone, so the news goes the next way.
  const next = await laneFor(db, news, person, settings, deps);
  if (next === null) return false;
  await deliver(db, await db.runTransaction(async (tx) => {
    const message = await queue(tx, next, now);
    tx.update(ref, {route: next});
    message.commit();
    return message.messageIds;
  }), deps);
  return true;
}

/** Sends now what can be sent now. A failure is left to the sweep. */
async function deliver(db: FirebaseFirestore.Firestore,
  messageIds: readonly string[], deps: TellPeopleDeps): Promise<void> {
  for (const messageId of messageIds) {
    try {
      await deps.deliver(db, messageId);
    } catch (error) {
      logger.warn("An event message waits for the sweep.",
        {messageId, error: errorFacts(error)});
    }
  }
}

/**
 * Whether the app certainly did not ring. After a lost answer it may have,
 * so nothing else is sent: nobody hears the same news twice.
 */
function neverRang(outcome: Outcome): boolean {
  return outcome.status === "notSent" || outcome.status === "failed" &&
    (outcome.error as {code?: unknown} | null)?.code ===
      "messaging/registration-token-not-registered";
}

function listInApp(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore, {eventId, event, kind}: News, uid: string) {
  const type = appNotices[kind];
  setActivityNotificationInTransaction(tx, db, {
    id: activityNotificationId(type, eventId), uid, type,
    ...eventActivityNotificationCopy(type, event),
    createdAt: Timestamp.now(), eventId, organizerId: event.organizerId,
  });
}

/** The way that reaches someone the app can't, or null for none. */
async function laneFor(db: FirebaseFirestore.Firestore, {event, kind}: News,
  person: Person, settings: NotificationPreferenceDocument | undefined,
  deps: TellPeopleDeps): Promise<Lane | null> {
  const type = noticeTypes[kind];
  const rule = messageRules[type];
  const config = deps.config();
  const lanes = lanesFor(config, type);
  if (lanes.length === 0 || isPractice(event)) return null;
  const contact = person.uid === null ? null : await deps.account(person.uid);
  if (person.uid !== null && (!contact || contact.disabled)) return null;
  const email = contact?.email ?? person.email;
  const phoneE164 = contact?.phoneE164 ?? person.phoneE164;
  const byWhatsapp = lanes.includes("whatsapp") && phoneE164 !== null &&
    config.catchWhatsapp !== null;
  const reachable = new Set<Channel>([
    ...(byWhatsapp ? ["whatsapp" as const] : []),
    ...(lanes.includes("email") && email ? ["email" as const] : []),
  ]);
  const choice = chooseChannels(rule, {
    country: channelsForPhone(phoneE164),
    // Someone without a profile has turned nothing off.
    settingOff: settings !== undefined && rule.setting !== null &&
      !allowsPushPreference(settings, rule.setting),
    permission: byWhatsapp ? {whatsapp: await ourWhatsappPermission(
      (ref) => ref.get(), db, {type, scope: config.catchWhatsapp!,
        uid: person.uid, phoneE164: phoneE164!})} : {},
    reachable,
  });
  return choice.legs.flat().find((channel): channel is Lane =>
    channel === "whatsapp" || channel === "email") ?? null;
}
