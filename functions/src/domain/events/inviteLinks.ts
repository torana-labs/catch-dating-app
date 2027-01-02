import {publicRegistrationMode} from "./publicRegistrationTerms";
import {eventTitleLabel} from "../../platform/profiles/eventLabels";
import * as crypto from "crypto";
import * as admin from "firebase-admin";
import * as logger from "firebase-functions/logger";
import {isEventPubliclyAccessible} from "./eventPublicationAccess";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import type {
  EventDocument,
  EventAttendeeDocument,
  EventBookingDocument,
  EventInviteLinkDocument,
  EventInviteLinkSecretDocument,
} from "../../platform/generated/firestoreAdminTypes";
import type {
  CreateEventInviteLinkCallablePayload,
} from "../../platform/generated/createEventInviteLinkCallablePayload";
import type {
  DisableEventInviteLinkCallablePayload,
} from "../../platform/generated/disableEventInviteLinkCallablePayload";
import type {
  RecordEventInviteLinkOpenCallablePayload,
} from "../../platform/generated/recordEventInviteLinkOpenCallablePayload";
import type {GetEventInviteLinkTokenCallablePayload} from
  "../../platform/generated/getEventInviteLinkTokenCallablePayload";
import type {RecordEventShareIntentCallablePayload} from
  "../../platform/generated/recordEventShareIntentCallablePayload";
import type {ResolveEventInviteLandingCallablePayload} from
  "../../platform/generated/resolveEventInviteLandingCallablePayload";
import type {ResolveEventInviteLandingCallableResponse} from
  "../../platform/generated/resolveEventInviteLandingCallableResponse";
import {
  validateCreateEventInviteLinkCallablePayload,
} from "../../platform/generated/validators/createEventInviteLinkInput";
import {
  validateDisableEventInviteLinkCallablePayload,
} from "../../platform/generated/validators/disableEventInviteLinkInput";
import {
  validateGetEventInviteLinkTokenCallablePayload,
} from "../../platform/generated/validators/getEventInviteLinkTokenInput";
import {
  validateRecordEventInviteLinkOpenCallablePayload,
} from
  "../../platform/generated/validators/recordEventInviteLinkOpenInput";
import {
  validateRecordEventShareIntentCallablePayload,
} from "../../platform/generated/validators/recordEventShareIntentInput";
import {
  validateResolveEventInviteLandingCallablePayload,
} from
  "../../platform/generated/validators/resolveEventInviteLandingInput";
import {requireAuth} from "../../platform/access/auth";
import {
  eventOrganizerRef,
  canForEventOrganizer,
  requireEventOrganizer,
} from "../../platform/access/eventOrganizers";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {requireDoc, validateCallableWithAjv} from "../../platform/callables/validation";
import {eventParticipationId} from "../../platform/access/relationshipDocuments";
import {eventAttendeeId, normalizeRosterPhone} from
  "../../platform/contact/rosterIdentity";
import {BRAND} from "../../platform/generated/brand";
import {callable} from "../../platform/callables/callable";
import {confirmedPeople, eventGuests, eventManagers, linkHolder, publicCallable,
  recordOwner} from "../../platform/callables/policies";
import {INVITE_SITE_LINKS_ENABLED, countInviteLinkOpen, inviteAddressToken,
  inviteLinkPeople, inviteLinkRecords, inviteSiteLinkRequest,
  stageEventInviteLink} from "./inviteLinkStore";
import {isLinkToken, issueLink, linkMessageKey} from
  "../../platform/links/siteLinks";
import {errorFacts} from "../../platform/callables/errorFacts";

export type InviteLinkCounterField =
  | "openCount"
  | "requestCount"
  | "confirmedCount"
  | "paidCount"
  | "checkedInCount";

export interface InviteAttribution {
  inviteLinkId: string;
  inviteSource: string | null;
  linkKind?: NonNullable<EventInviteLinkDocument["linkKind"]>;
}

interface EventInviteLinkDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
  timestamp: () => FirebaseFirestore.Timestamp;
  serverTimestamp: () => FirebaseFirestore.FieldValue;
  increment: (value: number) => FirebaseFirestore.FieldValue;
  /** Overrides INVITE_SITE_LINKS_ENABLED; tests only. */
  siteLinks?: boolean;
}

const defaultDeps: EventInviteLinkDeps = {
  firestore: () => admin.firestore(),
  checkRateLimit,
  timestamp: () => admin.firestore.Timestamp.now(),
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
  increment: (value) => admin.firestore.FieldValue.increment(value),
};

/** The gRPC status an update of a missing document fails with. */
const FIRESTORE_NOT_FOUND = 5;
const inviteTouchRetentionMillis = 30 * 24 * 60 * 60 * 1000;
const shareIntentRetentionMillis = 90 * 24 * 60 * 60 * 1000;

export async function createEventInviteLinkHandler(
  request: CallableRequest<unknown>,
  deps: EventInviteLinkDeps = defaultDeps
): Promise<{
  inviteLinkId: string;
  inviteToken: string;
  eventId: string;
  label: string;
  source: string | null;
}> {
  const hostUid = requireAuth(request);
  const payload = validateCallableWithAjv<
    CreateEventInviteLinkCallablePayload
  >(
    request,
    validateCreateEventInviteLinkCallablePayload,
    normalizeInviteLinkPayload
  );
  const db = deps.firestore();
  await deps.checkRateLimit(db, hostUid, "createEventInviteLink", {
    maxRequests: 20, windowMs: 60 * 1000,
  });

  const inviteRef = db.collection("eventInviteLinks").doc();
  const eventRef = db.collection("events").doc(payload.eventId);
  const label = payload.label.trim();
  const source = stringOrNull(payload.source);
  const inviteToken = eventInviteToken(inviteRef.id);
  const linkKind = payload.linkKind ?? "hostChannel";
  const destinationKind = payload.destinationKind ?? "catchEvent";

  await db.runTransaction(async (tx) => {
    const {event, organizerId} = await authorizeInviteLinkManager(tx, db,
      eventRef, hostUid);
    const intendedRecipientContactId = stringOrNull(
      payload.intendedRecipientContactId
    );
    if (linkKind === "directRecipient") {
      if (!intendedRecipientContactId) {
        throw new HttpsError(
          "invalid-argument",
          "A direct-recipient link requires an audience contact."
        );
      }
      const contactSnap = await tx.get(db.collection("organizerContacts")
        .doc(intendedRecipientContactId));
      const contact = contactSnap.data() as {
        organizerId?: string;
        deletedAt?: unknown;
        identityState?: string;
      } | undefined;
      if (!contact || contact.organizerId !== organizerId ||
          contact.deletedAt != null || contact.identityState === "merged") {
        throw new HttpsError("not-found",
          "We couldn't find that person. They may have been removed.");
      }
    } else if (intendedRecipientContactId) {
      throw new HttpsError(
        "invalid-argument",
        "Only direct-recipient links may name a recipient."
      );
    }
    if (linkKind === "attendeeReferrer") {
      throw new HttpsError(
        "invalid-argument",
        "Attendees create referral links from the attendee surface."
      );
    }
    if (destinationKind === "externalBooking" &&
        !event.eventOrigin?.externalEventUrl) {
      throw new HttpsError(
        "failed-precondition",
        "This event has no verified external booking destination."
      );
    }
    if (destinationKind === "eventRuntime" &&
        (!event.runtimeAccess?.enabled ||
          !event.runtimeAccess.publicRuntimeId)) {
      throw new HttpsError(
        "failed-precondition",
        "Turn on check-in for this event before making a check-in link."
      );
    }

    stageEventInviteLink(tx, db, inviteRef.id, inviteLinkRecords({
      eventId: payload.eventId, organizerId, hostUid, label, source,
      inviteToken, linkKind, issuanceChannel: "hostApp", destinationKind,
      campaignId: stringOrNull(payload.campaignId),
      people: {intendedRecipientContactId},
      attributionWindowEndsAt: admin.firestore.Timestamp.fromMillis(
        deps.timestamp().toMillis() + (payload.attributionWindowDays ?? 30) *
          24 * 60 * 60 * 1000
      ),
      now: deps.serverTimestamp(),
    }));
  });

  return {
    inviteLinkId: inviteRef.id,
    inviteToken,
    eventId: payload.eventId,
    label,
    source,
  };
}

/**
 * Reads the event and its organizer in the transaction and checks the caller
 * manages it: the authority every host-issued invite link needs.
 */
export async function authorizeInviteLinkManager(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  eventRef: FirebaseFirestore.DocumentReference,
  hostUid: string
): Promise<{event: EventDocument; organizerId: string}> {
  const eventSnap = await tx.get(eventRef);
  if (!eventSnap.exists) {
    throw new HttpsError("not-found",
      "We couldn't find that event. It may have been removed.");
  }
  const event = requireDoc<EventDocument>(eventSnap, "EventDocument");
  const organizerSnap = await tx.get(eventOrganizerRef(db, event));
  const organizer = requireEventOrganizer(organizerSnap, event);
  if (!canForEventOrganizer(organizer, event, hostUid, "events")) {
    throw new HttpsError(
      "permission-denied",
      "Only an organizer manager can create invite links."
    );
  }
  return {event, organizerId: event.organizerId};
}

/** Creates an attendee-owned referral link after event-scoped eligibility. */
export async function createAttendeeInviteLinkHandler(
  request: CallableRequest<unknown>,
  deps: EventInviteLinkDeps = defaultDeps
): Promise<{
  inviteLinkId: string;
  inviteToken: string;
  eventId: string;
  label: string;
  source: string | null;
}> {
  const actorUid = requireAuth(request);
  const payload = validateCallableWithAjv<
    CreateEventInviteLinkCallablePayload
  >(
    request,
    validateCreateEventInviteLinkCallablePayload,
    normalizeInviteLinkPayload
  );
  if ((payload.linkKind ?? "attendeeReferrer") !== "attendeeReferrer" ||
      stringOrNull(payload.intendedRecipientContactId) ||
      stringOrNull(payload.campaignId)) {
    throw new HttpsError(
      "invalid-argument",
      "Attendee referral links cannot name a recipient or campaign."
    );
  }
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "createAttendeeInviteLink", {
    maxRequests: 5, windowMs: 60 * 60 * 1000,
  });
  const inviteRef = db.collection("eventInviteLinks")
    .doc(attendeeInviteLinkId(payload.eventId, actorUid));
  const secretRef = db.collection("eventInviteLinkSecrets").doc(inviteRef.id);
  const eventRef = db.collection("events").doc(payload.eventId);
  const runtimeRef = db.collection("eventRuntimeParticipants")
    .doc(`${payload.eventId}_${actorUid}`);
  const participationRef = db.collection("eventBookings")
    .doc(eventParticipationId(payload.eventId, actorUid));
  const authPhone = normalizeRosterPhone(
    typeof request.auth?.token.phone_number === "string" ?
      request.auth.token.phone_number : null
  ).value;
  const inviteToken = eventInviteToken(inviteRef.id);
  let returnedToken = inviteToken;
  await db.runTransaction(async (tx) => {
    const [eventSnap, runtimeSnap, participationSnap] =
      await Promise.all([
        tx.get(eventRef),
        tx.get(runtimeRef),
        tx.get(participationRef),
      ]);
    if (!eventSnap.exists) {
      throw new HttpsError(
        "permission-denied",
        "Verify your event access before creating a referral link."
      );
    }
    const event = requireDoc<EventDocument>(eventSnap, "EventDocument");
    const runtime = runtimeSnap.data() as {
      eventId?: string;
      uid?: string;
      eventAttendeeId?: string | null;
      accessStatus?: string;
    } | undefined;
    const participation = participationSnap.data() as
      EventBookingDocument | undefined;
    const validRuntime = runtime?.eventId === payload.eventId &&
      runtime.uid === actorUid && Boolean(runtime.eventAttendeeId) &&
      ["needsInput", "ready"].includes(runtime.accessStatus ?? "");
    const validParticipation = participation?.eventId === payload.eventId &&
      participation.uid === actorUid &&
      ["signedUp", "waitlisted", "attended"].includes(
        participation.status ?? ""
      );
    if (!validRuntime && !validParticipation) {
      throw new HttpsError(
        "permission-denied",
        "Verify your event access before creating a referral link."
      );
    }
    const attendeeId = validRuntime ? runtime!.eventAttendeeId! :
      eventAttendeeId(
        payload.eventId,
        authPhone ? `phone:${authPhone}` : `uid:${actorUid}`
      );
    const [attendeeSnap, edgeSnap] = await Promise.all([
      tx.get(db.collection("eventAttendees").doc(attendeeId)),
      tx.get(db.collection("organizerContactEventEdges").doc(attendeeId)),
    ]);
    const attendee = attendeeSnap.data() as EventAttendeeDocument | undefined;
    const edge = edgeSnap.data() as {
      organizerId?: string;
      contactId?: string;
    } | undefined;
    const organizerId = event.organizerId;
    if (!attendee || attendee.eventId !== payload.eventId ||
        attendee.linkedUid !== actorUid ||
        !edge || edge.organizerId !== organizerId || !edge.contactId) {
      throw new HttpsError(
        "failed-precondition",
        "This audience is still being prepared. Try again in a few minutes."
      );
    }
    const [existingLinkSnap, existingSecretSnap] = await Promise.all([
      tx.get(inviteRef),
      tx.get(secretRef),
    ]);
    if (existingLinkSnap.exists || existingSecretSnap.exists) {
      if (!existingLinkSnap.exists || !existingSecretSnap.exists) {
        throw new HttpsError(
          "internal",
          "The attendee referral link is incomplete. Contact support."
        );
      }
      const existingLink = existingLinkSnap.data() as EventInviteLinkDocument;
      const existingSecret = existingSecretSnap.data() as
        EventInviteLinkSecretDocument;
      const people = inviteLinkPeople(existingLink, existingSecret);
      if (existingLink.eventId !== payload.eventId ||
          people.ownerUid !== actorUid ||
          people.ownerContactId !== edge.contactId ||
          existingLink.linkKind !== "attendeeReferrer" ||
          inviteLinkTokenHash(existingSecret.token) !==
            existingLink.tokenHash) {
        throw new HttpsError("internal", "Referral link integrity failed.");
      }
      returnedToken = inviteAddressToken(existingSecret)!;
      return;
    }
    const destinationKind = payload.destinationKind ??
      defaultAttendeeInviteDestination(event);
    if (destinationKind === "externalBooking" &&
        !event.eventOrigin?.externalEventUrl) {
      throw new HttpsError(
        "failed-precondition",
        "This event has no verified external booking destination."
      );
    }
    if (destinationKind === "eventRuntime" &&
        (!event.runtimeAccess?.enabled ||
          !event.runtimeAccess.publicRuntimeId)) {
      throw new HttpsError(
        "failed-precondition",
        "Check-in isn’t on for this event."
      );
    }
    const siteLink = deps.siteLinks ?? INVITE_SITE_LINKS_ENABLED ?
      await issueLink(tx, db, inviteSiteLinkRequest({
        inviteLinkId: inviteRef.id, purpose: "referral",
        recipient: {kind: "appUser", id: actorUid},
        eventId: payload.eventId, event, destinationKind,
      }), deps.timestamp().toDate()) : null;
    returnedToken = inviteAddressToken({siteLink, token: inviteToken})!;
    stageEventInviteLink(tx, db, inviteRef.id, inviteLinkRecords({
      eventId: payload.eventId, organizerId, hostUid: null, siteLink,
      label: payload.label.trim(), source: stringOrNull(payload.source),
      inviteToken, linkKind: "attendeeReferrer",
      issuanceChannel: payload.source === "runtime_web" ?
        "runtimeWeb" : "consumerApp",
      destinationKind,
      people: {ownerUid: actorUid, ownerContactId: edge.contactId},
      attributionWindowEndsAt: admin.firestore.Timestamp.fromMillis(
        deps.timestamp().toMillis() + (payload.attributionWindowDays ?? 30) *
          24 * 60 * 60 * 1000
      ),
      now: deps.serverTimestamp(),
    }));
  });
  return {
    inviteLinkId: inviteRef.id,
    inviteToken: returnedToken,
    eventId: payload.eventId,
    label: payload.label.trim(),
    source: stringOrNull(payload.source),
  };
}

/** Returns a share token to a current manager or its attendee owner. */
export async function getEventInviteLinkTokenHandler(
  request: CallableRequest<unknown>,
  deps: EventInviteLinkDeps = defaultDeps
): Promise<{inviteLinkId: string; inviteToken: string}> {
  const hostUid = requireAuth(request);
  const payload = validateCallableWithAjv<
    GetEventInviteLinkTokenCallablePayload
  >(
    request,
    validateGetEventInviteLinkTokenCallablePayload,
    normalizeInviteLinkPayload
  );
  const db = deps.firestore();
  await deps.checkRateLimit(db, hostUid, "getEventInviteLinkToken", {
    maxRequests: 60, windowMs: 60 * 1000,
  });
  const linkRef = db.collection("eventInviteLinks").doc(payload.inviteLinkId);
  const secretRef = db.collection("eventInviteLinkSecrets")
    .doc(payload.inviteLinkId);
  return db.runTransaction(async (tx) => {
    const [linkSnap, eventSnap, secretSnap] = await Promise.all([
      tx.get(linkRef),
      tx.get(db.collection("events").doc(payload.eventId)),
      tx.get(secretRef),
    ]);
    if (!linkSnap.exists || !eventSnap.exists) {
      throw new HttpsError("not-found",
        "We couldn't find that invitation. It may have been removed.");
    }
    const link = linkSnap.data() as EventInviteLinkDocument;
    const event = requireDoc<EventDocument>(eventSnap, "EventDocument");
    if (link.eventId !== payload.eventId) {
      throw new HttpsError("not-found",
        "We couldn't find that invitation. It may have been removed.");
    }
    const organizerSnap = await tx.get(eventOrganizerRef(db, event));
    const organizer = requireEventOrganizer(organizerSnap, event);
    const manager = canForEventOrganizer(organizer, event, hostUid, "events");
    const attendeeOwner = link.linkKind === "attendeeReferrer" &&
      inviteLinkPeople(link, secretSnap.data()).ownerUid === hostUid;
    if (!manager && !attendeeOwner) {
      throw new HttpsError(
        "permission-denied",
        "Manager or attendee-link owner access required."
      );
    }
    if (!secretSnap.exists && link.contractVersion !== 2 &&
        link.tokenHash === inviteLinkTokenHash(payload.inviteLinkId)) {
      return {
        inviteLinkId: payload.inviteLinkId,
        inviteToken: payload.inviteLinkId,
      };
    }
    if (!secretSnap.exists) {
      throw new HttpsError("internal", "Invite token is unavailable.");
    }
    const secret = secretSnap.data() as EventInviteLinkSecretDocument;
    if (secret.eventId !== payload.eventId ||
        inviteLinkTokenHash(secret.token) !== link.tokenHash) {
      throw new HttpsError("internal", "Invite token integrity failed.");
    }
    return {inviteLinkId: payload.inviteLinkId,
      inviteToken: inviteAddressToken(secret)!};
  });
}

export async function disableEventInviteLinkHandler(
  request: CallableRequest<unknown>,
  deps: EventInviteLinkDeps = defaultDeps
): Promise<{disabled: boolean}> {
  const hostUid = requireAuth(request);
  const payload = validateCallableWithAjv<
    DisableEventInviteLinkCallablePayload
  >(
    request,
    validateDisableEventInviteLinkCallablePayload,
    normalizeInviteLinkPayload
  );
  const db = deps.firestore();
  await deps.checkRateLimit(db, hostUid, "disableEventInviteLink", {
    maxRequests: 20, windowMs: 60 * 1000,
  });

  await db.runTransaction(async (tx) => {
    const linkRef = db.collection("eventInviteLinks")
      .doc(payload.inviteLinkId);
    const [linkSnap, secretSnap] = await Promise.all([
      tx.get(linkRef),
      tx.get(db.collection("eventInviteLinkSecrets")
        .doc(payload.inviteLinkId)),
    ]);
    if (!linkSnap.exists) {
      throw new HttpsError("not-found",
        "We couldn't find that invitation. It may have been removed.");
    }
    const link = linkSnap.data() as Partial<EventInviteLinkDocument>;
    if (link.eventId !== payload.eventId) {
      throw new HttpsError(
        "failed-precondition",
        "Invite link does not belong to this event."
      );
    }
    const eventSnap = await tx.get(db.collection("events").doc(
      payload.eventId
    ));
    if (!eventSnap.exists) {
      throw new HttpsError("not-found",
        "We couldn't find that event. It may have been removed.");
    }
    const event = requireDoc<EventDocument>(eventSnap, "EventDocument");
    const organizerSnap = await tx.get(eventOrganizerRef(db, event));
    const organizer = requireEventOrganizer(organizerSnap, event);
    const manager = canForEventOrganizer(organizer, event, hostUid, "events");
    const attendeeOwner = link.linkKind === "attendeeReferrer" &&
      inviteLinkPeople(link, secretSnap.data()).ownerUid === hostUid;
    if (!manager && !attendeeOwner) {
      throw new HttpsError(
        "permission-denied",
        "Only an organizer manager or attendee-link owner can disable it."
      );
    }
    if (link.disabledAt != null) return;
    tx.set(linkRef, {
      disabledAt: deps.serverTimestamp(),
      updatedAt: deps.serverTimestamp(),
    }, {merge: true});
  });

  return {disabled: true};
}

export async function recordEventInviteLinkOpenHandler(
  request: CallableRequest<unknown>,
  deps: EventInviteLinkDeps = defaultDeps
): Promise<{
  accepted: boolean;
  disabled: boolean;
  eventId: string;
  inviteLinkId: string;
  label: string | null;
  source: string | null;
}> {
  const payload = validateCallableWithAjv<
    RecordEventInviteLinkOpenCallablePayload
  >(
    request,
    validateRecordEventInviteLinkOpenCallablePayload,
    normalizeInviteLinkPayload
  );
  const db = deps.firestore();
  const resolved = await resolveEventInviteToken({
    db,
    eventId: payload.eventId,
    tokenOrLegacyId: payload.inviteLinkId,
  });
  if (!resolved) {
    return {
      accepted: false,
      disabled: false,
      eventId: payload.eventId,
      inviteLinkId: payload.inviteLinkId,
      label: null,
      source: null,
    };
  }
  const linkRef = db.collection("eventInviteLinks")
    .doc(resolved.inviteLinkId);
  let result = {
    accepted: false,
    disabled: false,
    eventId: payload.eventId,
    inviteLinkId: resolved.inviteLinkId,
    label: null as string | null,
    source: null as string | null,
  };

  await db.runTransaction(async (tx) => {
    const now = deps.timestamp();
    const touchRef = inviteTouchRef({
      db,
      inviteLinkId: resolved.inviteLinkId,
      actorUid: request.auth?.uid ?? null,
      sessionId: payload.sessionId ?? null,
      now,
    });
    const [linkSnap, existingTouch] = await Promise.all([
      tx.get(linkRef),
      tx.get(touchRef),
    ]);
    if (!linkSnap.exists) return;
    const link = linkSnap.data() as Partial<EventInviteLinkDocument>;
    if (link.eventId !== payload.eventId ||
        link.tokenHash !== inviteLinkTokenHash(resolved.validatedToken)) {
      return;
    }
    result = {
      accepted: link.disabledAt == null,
      disabled: link.disabledAt != null,
      eventId: payload.eventId,
      inviteLinkId: resolved.inviteLinkId,
      label: typeof link.label === "string" ? link.label : null,
      source: stringOrNull(link.source),
    };
    if (!result.accepted) return;
    // The redirect already counted an open that came through a site link.
    if (existingTouch.exists || isLinkToken(payload.inviteLinkId)) return;
    const likelyHuman = request.auth != null ||
      typeof payload.sessionId === "string";
    countInviteLinkOpen(tx, db, resolved.inviteLinkId, link, likelyHuman,
      deps);
    tx.create(touchRef, {
      eventId: payload.eventId,
      organizerId: stringOrNull(link.organizerId) ?? link.organizerId,
      inviteLinkId: resolved.inviteLinkId,
      touchKind: "open",
      surface: payload.surface ?? "unknown",
      actorUid: request.auth?.uid ?? null,
      sessionHash: payload.sessionId ? inviteLinkTokenHash(
        `${resolved.inviteLinkId}|${payload.sessionId}`
      ) : null,
      likelyHuman,
      botReason: likelyHuman ? null : "missingClientSignal",
      attributionEligible: likelyHuman,
      createdAt: now,
      expiresAt: admin.firestore.Timestamp.fromMillis(
        now.toMillis() + inviteTouchRetentionMillis
      ),
    });
  });

  return result;
}

/** Resolves a bearer link without requiring a generated public event page. */
export async function resolveEventInviteLandingHandler(
  request: CallableRequest<unknown>,
  deps: EventInviteLinkDeps = defaultDeps
): Promise<ResolveEventInviteLandingCallableResponse> {
  const payload = validateCallableWithAjv<
    ResolveEventInviteLandingCallablePayload
  >(
    request,
    validateResolveEventInviteLandingCallablePayload,
    normalizeInviteLandingPayload
  );
  const db = deps.firestore();
  await deps.checkRateLimit(
    db,
    request.auth?.uid ??
      `invite_${inviteLinkTokenHash(payload.inviteToken).slice(0, 40)}`,
    "resolveEventInviteLanding",
    {maxRequests: 120, windowMs: 60 * 1000}
  );
  const token = await ownInviteToken(db, payload.inviteToken);
  const resolved = await resolveVersionedInviteToken({db, token});
  if (!resolved) {
    throw new HttpsError("not-found",
      "We couldn't find that invitation. It may have been removed.");
  }
  const linkRef = db.collection("eventInviteLinks").doc(resolved.inviteLinkId);
  const eventRef = db.collection("events").doc(resolved.link.eventId!);
  const now = deps.timestamp();
  const touchRef = inviteTouchRef({
    db,
    inviteLinkId: resolved.inviteLinkId,
    actorUid: request.auth?.uid ?? null,
    sessionId: payload.sessionId ?? null,
    now,
  });
  return db.runTransaction(async (tx) => {
    const [freshEventSnap, freshLinkSnap, existingTouch] = await Promise.all([
      tx.get(eventRef), tx.get(linkRef), tx.get(touchRef),
    ]);
    const link = freshLinkSnap.data() as
      Partial<EventInviteLinkDocument> | undefined;
    const event = freshEventSnap.data() as EventDocument | undefined;
    const windowEnd = link?.attributionWindowEndsAt as
      FirebaseFirestore.Timestamp | null | undefined;
    if (!event || !link || link.eventId !== resolved.link.eventId ||
        event.status !== "active" || !isEventPubliclyAccessible(event) ||
        link.disabledAt != null ||
        link.tokenHash !== inviteLinkTokenHash(token) ||
        (windowEnd && windowEnd.toMillis() < now.toMillis())) {
      throw new HttpsError("not-found", "Invitation is no longer available.");
    }
    const endTime = event.endTime;
    const locationName = event.meetingLocation?.name || event.meetingPoint;
    if (!endTime || !Number.isFinite(endTime.toMillis()) || !locationName) {
      throw new HttpsError("failed-precondition",
        "Invitation event details are incomplete.");
    }
    const destinationKind = link.destinationKind ?? "catchEvent";
    const destinationUrl = inviteDestinationUrl({
      event, eventId: resolved.link.eventId!, destinationKind,
      inviteToken: payload.inviteToken, inviteLinkId: resolved.inviteLinkId,
    });
    if (!existingTouch.exists && !isLinkToken(payload.inviteToken)) {
      const likelyHuman = request.auth != null ||
        typeof payload.sessionId === "string";
      countInviteLinkOpen(tx, db, resolved.inviteLinkId, link, likelyHuman,
        deps);
      tx.create(touchRef, {
        eventId: link.eventId,
        organizerId: stringOrNull(link.organizerId) ?? link.organizerId,
        inviteLinkId: resolved.inviteLinkId,
        touchKind: "open", surface: "marketingWeb",
        actorUid: request.auth?.uid ?? null,
        sessionHash: payload.sessionId ? inviteLinkTokenHash(
          `${resolved.inviteLinkId}|${payload.sessionId}`
        ) : null,
        likelyHuman, botReason: likelyHuman ? null : "missingClientSignal",
        attributionEligible: likelyHuman, createdAt: now,
        expiresAt: admin.firestore.Timestamp.fromMillis(
          now.toMillis() + inviteTouchRetentionMillis),
      });
    }
    return {
      eventId: resolved.link.eventId!,
      title: eventTitleLabel(event),
      startTimeMillis: event.startTime.toMillis(),
      endTimeMillis: endTime.toMillis(),
      locationName,
      destinationKind, destinationUrl,
      ...(destinationKind === "catchEvent" ? {
        paidBookingAvailable: Number.isSafeInteger(event.priceInPaise) &&
          (event.priceInPaise ?? 0) >= 100,
        registrationMode: event.startTime.toMillis() > now.toMillis() ?
          publicRegistrationMode(event) : "closed" as const,
      } : {}),
      sourceLabel: inviteSourceLabel(event, destinationKind),
    };
  });
}

/** Records only a Catch-owned share action, never a claimed send. */
export async function recordEventShareIntentHandler(
  request: CallableRequest<unknown>,
  deps: EventInviteLinkDeps = defaultDeps
): Promise<{recorded: boolean}> {
  const actorUid = requireAuth(request);
  const payload = validateCallableWithAjv<
    RecordEventShareIntentCallablePayload
  >(
    request,
    validateRecordEventShareIntentCallablePayload,
    normalizeInviteLinkPayload
  );
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "recordEventShareIntent", {
    maxRequests: 60, windowMs: 60 * 1000,
  });
  const linkRef = db.collection("eventInviteLinks").doc(payload.inviteLinkId);
  const now = deps.timestamp();
  await db.runTransaction(async (tx) => {
    const [linkSnap, secretSnap] = await Promise.all([
      tx.get(linkRef),
      tx.get(db.collection("eventInviteLinkSecrets")
        .doc(payload.inviteLinkId)),
    ]);
    if (!linkSnap.exists) {
      throw new HttpsError("not-found",
        "We couldn't find that invitation. It may have been removed.");
    }
    const link = linkSnap.data() as EventInviteLinkDocument;
    if (link.eventId !== payload.eventId || link.disabledAt != null) {
      throw new HttpsError(
        "failed-precondition",
        "Invite link is unavailable."
      );
    }
    const hostAuthorized = link.hostUid === actorUid;
    const ownerAuthorized =
      inviteLinkPeople(link, secretSnap.data()).ownerUid === actorUid;
    if (!hostAuthorized && !ownerAuthorized) {
      throw new HttpsError(
        "permission-denied",
        "Only this link's Host or attendee owner can record a share intent."
      );
    }
    tx.create(db.collection("eventShareIntents").doc(), {
      eventId: payload.eventId,
      organizerId: link.organizerId,
      inviteLinkId: payload.inviteLinkId,
      actorUid,
      actorKind: hostAuthorized && link.linkKind !== "attendeeReferrer" ?
        "host" : "attendee",
      surface: payload.surface,
      creativeId: stringOrNull(payload.creativeId),
      channelHint: payload.channelHint ?? null,
      createdAt: now,
      expiresAt: admin.firestore.Timestamp.fromMillis(
        now.toMillis() + shareIntentRetentionMillis
      ),
    });
    tx.update(linkRef, {
      shareIntentCount: deps.increment(1),
      updatedAt: deps.serverTimestamp(),
    });
  });
  return {recorded: true};
}

export async function resolveInviteAttribution(params: {
  db: FirebaseFirestore.Firestore;
  eventId: string;
  inviteLinkId?: string | null;
}): Promise<InviteAttribution | null> {
  const inviteLinkId = stringOrNull(params.inviteLinkId);
  if (!inviteLinkId) return null;
  const resolved = await resolveEventInviteToken({
    db: params.db,
    eventId: params.eventId,
    tokenOrLegacyId: inviteLinkId,
  });
  if (!resolved) return null;
  const snap = await params.db.collection("eventInviteLinks")
    .doc(resolved.inviteLinkId).get();
  return inviteAttributionFromSnapshot({
    eventId: params.eventId,
    inviteLinkId: resolved.inviteLinkId,
    validatedToken: resolved.validatedToken,
    data: snap.data(),
  });
}

/** Resolves a bearer token before callers enter their own transaction. */
export async function resolveInviteAttributionToken(params: {
  db: FirebaseFirestore.Firestore;
  eventId: string;
  inviteToken?: string | null;
}): Promise<InviteAttribution | null> {
  return resolveInviteAttribution({
    db: params.db,
    eventId: params.eventId,
    inviteLinkId: params.inviteToken,
  });
}

export function inviteAttributionWriteFields(
  attribution: InviteAttribution | null | undefined
): Record<string, unknown> {
  if (!attribution) return {};
  return {
    inviteLinkId: attribution.inviteLinkId,
    inviteSource: attribution.inviteSource,
    inviteCapturedAt: admin.firestore.FieldValue.serverTimestamp(),
  };
}

export function incrementInviteLinkCounterInTransaction(params: {
  tx: FirebaseFirestore.Transaction;
  db: FirebaseFirestore.Firestore;
  attribution: InviteAttribution | null | undefined;
  field: InviteLinkCounterField;
  delta?: number;
}) {
  if (!params.attribution) return;
  params.tx.set(params.db.collection("eventInviteLinks")
    .doc(params.attribution.inviteLinkId), {
    [params.field]: admin.firestore.FieldValue.increment(params.delta ?? 1),
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  }, {merge: true});
}

export async function incrementInviteLinkCounterBestEffort(params: {
  db: FirebaseFirestore.Firestore;
  inviteLinkId?: string | null;
  field: InviteLinkCounterField;
  delta?: number;
}): Promise<void> {
  const inviteLinkId = stringOrNull(params.inviteLinkId);
  if (!inviteLinkId) return;
  try {
    await params.db.collection("eventInviteLinks").doc(inviteLinkId).update({
      [params.field]: admin.firestore.FieldValue.increment(params.delta ?? 1),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });
  } catch (error) {
    // The link was deleted with its event, so there is nothing to count on.
    if ((error as {code?: unknown}).code === FIRESTORE_NOT_FOUND) return;
    logger.error("Failed to update invite link counter", {
      inviteLinkId,
      field: params.field,
      error: errorFacts(error),
      reasonMessage: error instanceof Error ? error.message : String(error),
    });
  }
}

export function inviteLinkTokenHash(inviteLinkId: string): string {
  return crypto.createHash("sha256").update(inviteLinkId).digest("hex");
}

export function eventInviteToken(inviteLinkId: string): string {
  const random = crypto.randomBytes(32).toString("base64url");
  return `v2_${inviteLinkId}_${random}`;
}

export function attendeeInviteLinkId(eventId: string, uid: string): string {
  return `eal_${inviteLinkTokenHash(`${eventId}|${uid}`).slice(0, 48)}`;
}

function inviteTouchRef(params: {
  db: FirebaseFirestore.Firestore;
  inviteLinkId: string;
  actorUid: string | null;
  sessionId: string | null;
  now: FirebaseFirestore.Timestamp;
}): FirebaseFirestore.DocumentReference {
  const tenMinuteBucket = Math.floor(params.now.toMillis() / (10 * 60 * 1000));
  const identity = params.actorUid ?? params.sessionId ??
    crypto.randomBytes(16).toString("base64url");
  const id = `eit_${inviteLinkTokenHash(
    `${params.inviteLinkId}|${identity}|${tenMinuteBucket}`
  ).slice(0, 48)}`;
  return params.db.collection("eventInviteTouches").doc(id);
}

/**
 * The invite link's own token for a site link's token, so every check below
 * stays the same whichever address the guest used. Anything else is returned
 * as it is.
 */
async function ownInviteToken(db: FirebaseFirestore.Firestore,
  value: string): Promise<string> {
  const inviteLinkId = isLinkToken(value) ?
    await linkMessageKey(db, value, ["broadcast", "referral"]) : null;
  if (!inviteLinkId) return value;
  const secret = (await db.collection("eventInviteLinkSecrets")
    .doc(inviteLinkId).get()).data() as
      EventInviteLinkSecretDocument | undefined;
  return secret?.token ?? value;
}

export async function resolveEventInviteToken(params: {
  db: FirebaseFirestore.Firestore;
  eventId: string;
  tokenOrLegacyId: string;
}): Promise<{inviteLinkId: string; validatedToken: string} | null> {
  const token = await ownInviteToken(params.db,
    params.tokenOrLegacyId.trim());
  if (!isVersionedInviteToken(token)) {
    const snap = await params.db.collection("eventInviteLinks")
      .doc(token).get();
    const link = snap.data() as Partial<EventInviteLinkDocument> | undefined;
    if (!link || link.eventId !== params.eventId ||
        link.contractVersion === 2 ||
        link.tokenHash !== inviteLinkTokenHash(token)) return null;
    return {inviteLinkId: token, validatedToken: token};
  }
  const inviteLinkId = inviteLinkIdFromToken(token);
  if (!inviteLinkId) return null;
  const snap = await params.db.collection("eventInviteLinks")
    .doc(inviteLinkId).get();
  const link = snap.data() as Partial<EventInviteLinkDocument> | undefined;
  if (!link || link.eventId !== params.eventId || link.contractVersion !== 2 ||
      link.tokenHash !== inviteLinkTokenHash(token)) return null;
  return {inviteLinkId, validatedToken: token};
}

async function resolveVersionedInviteToken(params: {
  db: FirebaseFirestore.Firestore;
  token: string;
}): Promise<{
  inviteLinkId: string;
  link: Partial<EventInviteLinkDocument>;
} | null> {
  const inviteLinkId = inviteLinkIdFromToken(params.token);
  if (!inviteLinkId) return null;
  const snap = await params.db.collection("eventInviteLinks")
    .doc(inviteLinkId).get();
  const link = snap.data() as Partial<EventInviteLinkDocument> | undefined;
  if (!link || link.contractVersion !== 2 || !link.eventId ||
      link.tokenHash !== inviteLinkTokenHash(params.token)) return null;
  return {inviteLinkId, link};
}

function inviteDestinationUrl(params: {
  event: EventDocument;
  eventId: string;
  destinationKind: NonNullable<EventInviteLinkDocument["destinationKind"]>;
  inviteToken: string;
  inviteLinkId: string;
}): string | null {
  if (params.destinationKind === "catchEvent") return null;
  if (params.destinationKind === "eventRuntime") {
    const runtimeId = params.event.runtimeAccess?.publicRuntimeId;
    if (params.event.runtimeAccess?.enabled !== true || !runtimeId) {
      throw new HttpsError(
        "failed-precondition", "Event mode is no longer available."
      );
    }
    return `${BRAND.web.origin}/join/${encodeURIComponent(runtimeId)}/` +
      `#i=${encodeURIComponent(params.inviteToken)}`;
  }
  if (params.destinationKind === "externalBooking") {
    const url = params.event.eventOrigin?.externalEventUrl;
    if (params.event.eventOrigin?.mode !== "externalCompanion" || !url) {
      throw new HttpsError(
        "failed-precondition", "External registration is unavailable."
      );
    }
    const destination = new URL(url);
    destination.searchParams.set("utm_source", "catch");
    destination.searchParams.set("utm_medium", "organizer_invite");
    destination.searchParams.set("catch_ref", params.inviteLinkId);
    return destination.toString();
  }
  return `${BRAND.web.origin}/events/${encodeURIComponent(params.eventId)}/` +
    `#i=${encodeURIComponent(params.inviteToken)}`;
}

function defaultAttendeeInviteDestination(
  event: EventDocument
): NonNullable<EventInviteLinkDocument["destinationKind"]> {
  return event.eventOrigin?.mode === "externalCompanion" &&
    Boolean(event.eventOrigin.externalEventUrl) ?
    "externalBooking" : "catchEvent";
}

function inviteSourceLabel(
  event: EventDocument,
  destinationKind: NonNullable<EventInviteLinkDocument["destinationKind"]>
): string {
  if (destinationKind !== "externalBooking") return BRAND.name;
  const labels: Record<string, string> = {
    luma: "Luma",
    eventbrite: "Eventbrite",
    partiful: "Partiful",
    posh: "POSH",
    bookmyshow: "BookMyShow",
    district: "District",
    sortmyscene: "SortMyScene",
    airbnb: "Airbnb",
    generic: "the booking provider",
  };
  return labels[event.eventOrigin?.provider ?? "generic"] ??
    "the booking provider";
}

function isVersionedInviteToken(value: string): boolean {
  return /^v2_[A-Za-z0-9_-]{1,180}_[A-Za-z0-9_-]{43}$/.test(value);
}

function inviteLinkIdFromToken(token: string): string | null {
  const match = /^v2_([A-Za-z0-9_-]{1,180})_[A-Za-z0-9_-]{43}$/.exec(token);
  return match?.[1] ?? null;
}

function inviteAttributionFromSnapshot(params: {
  eventId: string;
  inviteLinkId: string;
  validatedToken: string;
  data: FirebaseFirestore.DocumentData | undefined;
}): InviteAttribution | null {
  const link = params.data as Partial<EventInviteLinkDocument> | undefined;
  if (!link) return null;
  if (link.eventId !== params.eventId) return null;
  if (link.disabledAt != null) return null;
  if (link.tokenHash !== inviteLinkTokenHash(params.validatedToken)) {
    return null;
  }
  const windowEnd = link.attributionWindowEndsAt as
    FirebaseFirestore.Timestamp | null | undefined;
  if (windowEnd && windowEnd.toMillis() < Date.now()) return null;
  const source = stringOrNull(link.source) ?? stringOrNull(link.label);
  return {
    inviteLinkId: params.inviteLinkId,
    inviteSource: source,
    linkKind: link.linkKind ?? "hostChannel",
  };
}

function normalizeInviteLinkPayload(data: unknown): unknown {
  if (typeof data !== "object" || data === null || Array.isArray(data)) {
    return data;
  }
  const payload = {...data as Record<string, unknown>};
  for (const key of [
    "eventId",
    "inviteLinkId",
    "label",
    "source",
    "intendedRecipientContactId",
    "campaignId",
    "creativeId",
  ]) {
    if (typeof payload[key] === "string") {
      payload[key] = payload[key].trim();
    }
  }
  return payload;
}

function normalizeInviteLandingPayload(data: unknown): unknown {
  if (typeof data !== "object" || data === null || Array.isArray(data)) {
    return data;
  }
  const payload = {...data as Record<string, unknown>};
  if (typeof payload.inviteToken === "string") {
    payload.inviteToken = payload.inviteToken.trim();
  }
  return payload;
}

function stringOrNull(value: unknown): string | null {
  if (typeof value !== "string") return null;
  const trimmed = value.trim();
  return trimmed.length > 0 ? trimmed : null;
}

/** A guest's own referral link opens to them as well as to the managers. */
const linkManagers = confirmedPeople(
  "the event's managers, and the guest whose referral link it is");

export const createEventInviteLink = callable({
  name: "createEventInviteLink",
  policy: eventManagers,
  input: validateCreateEventInviteLinkCallablePayload,
  handler: (request) => createEventInviteLinkHandler(request),
});

export const createAttendeeInviteLink = callable({
  name: "createAttendeeInviteLink",
  policy: eventGuests,
  input: validateCreateEventInviteLinkCallablePayload,
  handler: (request) => createAttendeeInviteLinkHandler(request),
});

export const getEventInviteLinkToken = callable({
  name: "getEventInviteLinkToken",
  policy: linkManagers,
  input: validateGetEventInviteLinkTokenCallablePayload,
  handler: (request) => getEventInviteLinkTokenHandler(request),
});

export const disableEventInviteLink = callable({
  name: "disableEventInviteLink",
  policy: linkManagers,
  input: validateDisableEventInviteLinkCallablePayload,
  handler: (request) => disableEventInviteLinkHandler(request),
});

export const recordEventInviteLinkOpen = callable({
  name: "recordEventInviteLinkOpen",
  policy: publicCallable("counts invitation opens before a guest signs in"),
  input: validateRecordEventInviteLinkOpenCallablePayload,
  handler: (request) => recordEventInviteLinkOpenHandler(request),
});

export const resolveEventInviteLanding = callable({
  name: "resolveEventInviteLanding",
  policy: linkHolder("invitation"),
  input: validateResolveEventInviteLandingCallablePayload,
  handler: (request) => resolveEventInviteLandingHandler(request),
});

export const recordEventShareIntent = callable({
  name: "recordEventShareIntent",
  policy: recordOwner,
  input: validateRecordEventShareIntentCallablePayload,
  handler: (request) => recordEventShareIntentHandler(request),
});
