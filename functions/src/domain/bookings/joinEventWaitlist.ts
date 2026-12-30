import {eventAgeEligibility} from "../profiles/eventProfileRequirements";
import {hasEventCommunityMembership} from
  "../payments/memberships/communityMembershipAuthority";
import {HttpsError, CallableRequest} from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import {requireAuth} from "../../platform/access/auth";
import {assertNoBlockingRelationshipInTransaction} from "../safety/blocking";
import {assertAccountMayBook} from "../safety/accountStanding";
import type {
  EventIdCallablePayload,
} from "../../platform/generated/eventIdCallablePayload";
import {
  validateEventIdCallablePayload,
} from "../../platform/generated/validators/eventIdInput";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {
  participantUids,
  eventParticipationId,
  eventWaitlistOfferId,
  eventParticipationPatch,
  eventBookingsByStatusInTransaction,
} from "../../platform/access/relationshipDocuments";
import {deleteEventGuestDisclosure, writeEventGuestDisclosure} from
  "./admissionVisibility";
import {readBookingCohort, writeBookingCohort} from
  "../../platform/profiles/bookingPrivateFacts";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {
  assertUserScheduleFreeInTransaction,
} from "../events/scheduleConflicts";
import {normalizeEventIdPayload} from "../events/eventPayloadNormalization";
import {requireCatchBookingAuthority} from "../events/eventOrigin";
import {requirePublicConfiguredEvent} from
  "../events/configuredEvent";
import {requireEventSeatLedger} from "../events/eventSeatLedgers";
import {loadVerifiedRosterPhone, participationAfterPatch,
  readCatchBookingRoster, writeCatchBookingRoster} from "./catchBookingRoster";
import {
  cohortIdForUser,
  eventPolicyFromEvent,
  incrementCount,
  decrementCount,
  normalizeInviteCode,
  assertPolicyAllowsMembership,
} from "../events/eventPolicy";
import {assertBookingReadyUserProfile} from "../../platform/profiles/profileReadiness";
import {assertRunPreferencesReadyForEvent} from
  "../../platform/profiles/runPreferencesReadiness";
import {
  incrementInviteLinkCounterInTransaction,
  inviteAttributionWriteFields,
  resolveInviteAttribution,
  InviteAttribution,
} from "../events/inviteLinks";
import {updateEventBookingCounters} from "../events/eventDocumentWrites";
import {readEventWithCohortCounts} from
  "../events/eventCohortCounts";
import {eligibleGuests, recordOwner} from "../../platform/callables/policies";
import {callable} from "../../platform/callables/callable";
import {readRecord} from
  "../../platform/records/checkedReads";
import {validateEventDocument} from
  "../../platform/generated/validators/eventDocument";
import {validateUserProfileDocument} from
  "../../platform/generated/validators/userProfileDocument";
import {validateEventBookingDocument} from
  "../../platform/generated/validators/eventBookingDocument";

interface WaitlistDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
  resolveInviteAttribution: (params: {db: FirebaseFirestore.Firestore;
    eventId: string; inviteLinkId?: string | null}) =>
    Promise<InviteAttribution | null>;
}

const defaultDeps: WaitlistDeps = {
  firestore: () => admin.firestore(), checkRateLimit,
  resolveInviteAttribution,
};

/** Safety cancellations reuse the guest's own path without its rate limit. */
export const safetyLeaveWaitlistDeps: WaitlistDeps = {
  ...defaultDeps,
  checkRateLimit: async () => undefined,
};

/**
 * Adds a user to an event waitlist after applying the same block boundary as
 * booking. Kept server-side so block state is not exposed through rules.
 */
export async function joinEventWaitlistHandler(
  request: CallableRequest<unknown>, deps: WaitlistDeps = defaultDeps
): Promise<{waitlisted: boolean}> {
  const userId = requireAuth(request);
  const {eventId, inviteCode, inviteLinkId} =
    validateCallableWithAjv<EventIdCallablePayload>(
      request,
      validateEventIdCallablePayload,
      normalizeEventIdPayload
    );

  const db = deps.firestore();
  await deps.checkRateLimit(db, userId, "joinEventWaitlist", {
    maxRequests: 10, windowMs: 60 * 1000,
  });
  const inviteAttribution = await deps.resolveInviteAttribution({
    db,
    eventId,
    inviteLinkId,
  });

  const eventRef = db.collection("events").doc(eventId);
  const participationRef = db
    .collection("eventBookings")
    .doc(eventParticipationId(eventId, userId));

  await db.runTransaction(async (tx) => {
    const [
      eventSnap,
      userSnap,
      participationSnap,
      activeParticipations,
      privateAccessSnap,
    ] =
      await Promise.all([
        tx.get(eventRef),
        tx.get(db.collection("users").doc(userId)),
        tx.get(participationRef),
        eventBookingsByStatusInTransaction(tx, db, eventId, [
          "signedUp",
          "attended",
        ]),
        tx.get(db.collection("eventPrivateAccess").doc(eventId)),
      ]);
    if (!eventSnap.exists) {
      throw new HttpsError("not-found", "Event not found.");
    }
    if (!userSnap.exists) {
      throw new HttpsError("not-found", "User profile not found.");
    }
    await assertAccountMayBook(tx, db, userId,
      eventSnap.data()?.organizerId ?? null, Date.now());
    await requireEventSeatLedger({db, tx, eventId});

    const event = await readEventWithCohortCounts(tx, db, eventId,
      readRecord(eventSnap, validateEventDocument));
    const user = readRecord(userSnap, validateUserProfileDocument);
    if (event.status === "cancelled") {
      throw new HttpsError(
        "failed-precondition",
        "This event has been cancelled."
      );
    }
    requireCatchBookingAuthority(event);
    const configuredEvent = requirePublicConfiguredEvent(event);
    const existingParticipation = participationSnap.exists ?
      readRecord(participationSnap, validateEventBookingDocument) :
      null;
    if (
      existingParticipation?.status === "signedUp" ||
      existingParticipation?.status === "attended"
    ) {
      throw new HttpsError(
        "already-exists",
        "You are already booked for this event."
      );
    }

    assertBookingReadyUserProfile(user, event);
    if (eventAgeEligibility(event, user, new Date())?.eligible === false) {
      throw new HttpsError("failed-precondition",
        "Your age does not meet this event's requirements.");
    }
    assertRunPreferencesReadyForEvent(user, event);

    if (existingParticipation?.status === "waitlisted") {
      return;
    }

    await assertNoBlockingRelationshipInTransaction(
      tx,
      db,
      userId,
      participantUids(activeParticipations)
    );

    const policy = eventPolicyFromEvent(event);
    assertEventTakesWaitlist(policy);
    const submittedInviteCode = normalizeInviteCode(inviteCode);
    const storedInviteCode = normalizeInviteCode(
      privateAccessSnap.data()?.inviteCode
    );
    const hasValidInvite =
      storedInviteCode !== null &&
      submittedInviteCode !== null &&
      storedInviteCode.toLowerCase() === submittedInviteCode.toLowerCase();
    if (policy.admission.inviteRequired && !hasValidInvite) {
      throw new HttpsError(
        "failed-precondition",
        "Enter a valid invite code to join the waitlist."
      );
    }

    assertPolicyAllowsMembership({policy,
      hasActiveCommunityMembership: await hasEventCommunityMembership({
        db, tx, organizerId: event.organizerId, uid: userId,
        policy,
      }),
    });
    const cohortAtSignup = cohortIdForUser(user);
    const rosterSlot = await readCatchBookingRoster({db, tx, eventId,
      uid: userId, verifiedPhone: () => loadVerifiedRosterPhone(userId)});
    await assertUserScheduleFreeInTransaction(tx, db, {
      uid: userId,
      eventId,
      startTimeMillis: event.startTime.toMillis(),
      endTimeMillis: configuredEvent.endTime.toMillis(),
    });

    updateEventBookingCounters(tx, eventRef, {
      waitlistedCount: admin.firestore.FieldValue.increment(1),
      waitlistedCohortCounts: incrementCount(
        event.waitlistedCohortCounts ?? {},
        cohortAtSignup
      ),
    });
    const waitlisting = {
      ...eventParticipationPatch({
        exists: participationSnap.exists,
        eventId,
        organizerId: event.organizerId,
        uid: userId,
        status: "waitlisted",
        genderAtSignup: user.gender,
      }),
      ...inviteAttributionWriteFields(inviteAttribution),
    };
    tx.set(participationRef, waitlisting, {merge: true});
    writeBookingCohort({db, tx, eventId, uid: userId, cohortAtSignup});
    writeEventGuestDisclosure({db, tx, eventId, uid: userId, event,
      gender: user.gender});
    incrementInviteLinkCounterInTransaction({
      tx,
      db,
      attribution: inviteAttribution,
      field: "requestCount",
    });
    const requestState = {
      waitlistOfferStatus: admin.firestore.FieldValue.delete(),
      waitlistOfferedAt: admin.firestore.FieldValue.delete(),
      waitlistOfferExpiresAt: admin.firestore.FieldValue.delete(),
      waitlistOfferAcceptedAt: admin.firestore.FieldValue.delete(),
      waitlistOfferId: admin.firestore.FieldValue.delete(),
      ...(policy.admission.manualApprovalRequired ? {
        hostApprovalStatus: "pending",
        hostApprovalDecidedAt: null,
        hostApprovalDecidedBy: null,
      } : {
        hostApprovalStatus: admin.firestore.FieldValue.delete(),
        hostApprovalDecidedAt: admin.firestore.FieldValue.delete(),
        hostApprovalDecidedBy: admin.firestore.FieldValue.delete(),
      }),
    };
    tx.set(participationRef, requestState, {merge: true});
    writeCatchBookingRoster({db, tx, slot: rosterSlot,
      booking: participationAfterPatch(participationAfterPatch(
        participationSnap.data(), waitlisting), requestState),
      now: admin.firestore.Timestamp.now()});
  });

  return {waitlisted: true};
}

/** A host who turned the waitlist off still takes join requests: on an
 * approval event the waitlist entry is the request itself.
 */
export function assertEventTakesWaitlist(policy: {admission: {
  waitlistPolicy?: {mode: string}; manualApprovalRequired?: boolean}}): void {
  if (policy.admission.waitlistPolicy?.mode === "disabled" &&
      policy.admission.manualApprovalRequired !== true) {
    throw new HttpsError("failed-precondition",
      "This event does not take a waitlist.");
  }
}

export const joinEventWaitlist = callable({
  name: "joinEventWaitlist",
  policy: eligibleGuests,
  input: validateEventIdCallablePayload,
  handler: (request) => joinEventWaitlistHandler(request),
});

/**
 * Removes the caller from an event waitlist through the same callable boundary
 * as joining, so clients never update the canonical event document directly.
 */
export async function leaveEventWaitlistHandler(
  request: CallableRequest<unknown>, deps: WaitlistDeps = defaultDeps
): Promise<{waitlisted: boolean}> {
  const userId = requireAuth(request);
  const {eventId} = validateCallableWithAjv<EventIdCallablePayload>(
    request,
    validateEventIdCallablePayload,
    normalizeEventIdPayload
  );

  const db = deps.firestore();
  await deps.checkRateLimit(db, userId, "leaveEventWaitlist", {
    maxRequests: 10, windowMs: 60 * 1000,
  });

  const eventRef = db.collection("events").doc(eventId);
  const participationRef = db
    .collection("eventBookings")
    .doc(eventParticipationId(eventId, userId));
  const offerRef = db
    .collection("eventWaitlistOffers")
    .doc(eventWaitlistOfferId(eventId, userId));

  await db.runTransaction(async (tx) => {
    const [eventSnap, participationSnap, offerSnap] = await Promise.all([
      tx.get(eventRef),
      tx.get(participationRef),
      tx.get(offerRef),
    ]);
    if (!eventSnap.exists) {
      throw new HttpsError("not-found", "Event not found.");
    }
    await requireEventSeatLedger({db, tx, eventId});

    const event = await readEventWithCohortCounts(tx, db, eventId,
      readRecord(eventSnap, validateEventDocument));
    const existingParticipation = participationSnap.exists ?
      readRecord(participationSnap, validateEventBookingDocument) :
      null;
    const isWaitlisted = existingParticipation?.status === "waitlisted";

    if (!isWaitlisted) {
      return;
    }

    const cohortAtSignup = await readBookingCohort({db, tx, eventId,
      uid: userId, booking: existingParticipation});
    const currentWaitlistedCount =
      event.waitlistedCount ?? 1;
    const rosterSlot = await readCatchBookingRoster({db, tx, eventId,
      uid: userId, verifiedPhone: () => loadVerifiedRosterPhone(userId)});
    updateEventBookingCounters(tx, eventRef, {
      waitlistedCount: Math.max(0, currentWaitlistedCount - 1),
      ...(cohortAtSignup ?
        {
          waitlistedCohortCounts: decrementCount(
            event.waitlistedCohortCounts ?? {},
            cohortAtSignup
          ),
        } :
        {}),
    });
    const leaving = eventParticipationPatch({
      exists: participationSnap.exists,
      eventId,
      organizerId: event.organizerId,
      uid: userId,
      status: "cancelled",
    });
    tx.set(participationRef, leaving, {merge: true});
    deleteEventGuestDisclosure({db, tx, eventId, uid: userId});
    writeCatchBookingRoster({db, tx, slot: rosterSlot,
      booking: participationAfterPatch(participationSnap.data(), leaving),
      now: admin.firestore.Timestamp.now()});
    const offerStatus = offerSnap.data()?.status;
    if (offerStatus === "active" || offerStatus === "accepted") {
      tx.set(offerRef, {
        status: "cancelled",
        decidedAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      }, {merge: true});
    }
  });

  return {waitlisted: false};
}

export const leaveEventWaitlist = callable({
  name: "leaveEventWaitlist",
  policy: recordOwner,
  input: validateEventIdCallablePayload,
  handler: (request) => leaveEventWaitlistHandler(request),
});
