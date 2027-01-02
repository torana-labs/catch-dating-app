import {hasEventCommunityMembership} from
  "../payments/memberships/communityMembershipAuthority";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import type {
  EventDocument,
  UserProfileDocument,
} from "../../platform/generated/firestoreAdminTypes";
import {requireAuth} from "../../platform/access/auth";
import {loadVerifiedRosterPhone, participationAfterPatch,
  readCatchBookingRoster, writeCatchBookingRoster} from "./catchBookingRoster";
import {
  eventOrganizerRef,
  canForEventOrganizer,
  requireEventOrganizer,
} from "../../platform/access/eventOrganizers";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {hasBlockingRelationshipInTransaction} from "../safety/blocking";
import type {EventJoinRequestDecisionCallablePayload} from
  "../../platform/generated/eventJoinRequestDecisionCallablePayload";
import {
  validateEventJoinRequestDecisionCallablePayload,
} from "../../platform/generated/validators/eventJoinRequestDecisionInput";
import {requireDoc, validateCallableWithAjv} from "../../platform/callables/validation";
import {
  activityNotificationId,
  setActivityNotificationInTransaction,
} from "../../platform/push/notifications";
import {sendMessage, type Message, type SendToDevice} from
  "../../platform/messaging/sendMessage";
import {
  eventParticipationId,
  eventParticipationPatch,
  eventBookingsByStatusInTransaction,
  participantUids,
} from "../../platform/access/relationshipDocuments";
import {readBookingCohort} from "../../platform/profiles/bookingPrivateFacts";
import {
  assertPolicyAllowsSignup,
  cohortIdForUser,
  decrementCount,
  eventPolicyFromEvent,
  quotePriceInPaise,
  rosterFromEvent,
  rosterWithReservedWaitlistOffersInTransaction,
} from "../events/eventPolicy";
import {heldSeatCount} from "../events/eventSeatPolicy";
import {requireEventSeatLedger} from "../events/eventSeatLedgers";
import {
  normalizeEventJoinRequestDecisionPayload,
} from "../events/eventPayloadNormalization";
import {signUpUserForEvent} from "./signUpUserForEvent";
import {requireEventTimeRange} from "../events/configuredEvent";
import {updateEventBookingCounters} from "../events/eventDocumentWrites";
import {readEventWithCohortCounts} from
  "../events/eventCohortCounts";
import {eventManagers} from "../../platform/callables/policies";
import {callable} from "../../platform/callables/callable";

export interface DecideEventJoinRequestDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
  serverTimestamp: () => FirebaseFirestore.FieldValue;
  signUpForEvent: typeof signUpUserForEvent;
  sendNotification?: SendToDevice;
}

export type DecisionResult = {
  decision: "approved" | "declined";
  booked: boolean;
};

export const joinRequestDeps: DecideEventJoinRequestDeps = {
  firestore: () => admin.firestore(),
  checkRateLimit,
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
  signUpForEvent: signUpUserForEvent,
};

/**
 * Lets a club host approve or decline a manual event join request.
 * Free approved requests are booked immediately. Paid approved requests stay
 * waitlisted with host approval, which unlocks the attendee payment flow.
 * @param {CallableRequest<unknown>} request Callable request.
 * @param {DecideEventJoinRequestDeps} deps Injectable dependencies.
 * @return {Promise<DecisionResult>} Decision result.
 */
export async function decideEventJoinRequestHandler(
  request: CallableRequest<unknown>,
  deps: DecideEventJoinRequestDeps = joinRequestDeps
): Promise<DecisionResult> {
  const hostUid = requireAuth(request);
  const {eventId, userId, decision} = validateCallableWithAjv<
    EventJoinRequestDecisionCallablePayload
  >(
    request,
    validateEventJoinRequestDecisionCallablePayload,
    normalizeEventJoinRequestDecisionPayload
  );

  await deps.checkRateLimit(deps.firestore(), hostUid,
    "decideEventJoinRequest", {maxRequests: 30, windowMs: 60 * 1000});
  return decideJoinRequest({hostUid, eventId, userId, decision}, deps);
}

/** Why a request was left as it is, as the error's reason. */
export const joinRequestAnswered = "request-answered";
export const joinRequestMoved = "request-moved";
export const joinRequestWithdrawn = "request-withdrawn";

/**
 * Answers one request for a caller already signed in and counted.
 * @param {object} params The host, the guest and the answer. With a pile, it
 *   is answered only while it still waits in that one.
 * @param {DecideEventJoinRequestDeps} deps Injectable dependencies.
 * @return {Promise<DecisionResult>} Decision result.
 */
export async function decideJoinRequest(
  params: {
    hostUid: string;
    eventId: string;
    userId: string;
    decision: EventJoinRequestDecisionCallablePayload["decision"];
    pile?: "letIn" | "notNow";
  },
  deps: DecideEventJoinRequestDeps
): Promise<DecisionResult> {
  const {hostUid, eventId, userId, decision, pile} = params;
  const db = deps.firestore();
  const eventRef = db.collection("events").doc(eventId);
  const participationRef = db
    .collection("eventBookings")
    .doc(eventParticipationId(eventId, userId));
  const requesterRef = db.collection("users").doc(userId);
  let notice: Message | null = null;
  let shouldBookApprovedFreeRequest = false;
  let result: DecisionResult = {
    decision: decision === "approve" ? "approved" : "declined",
    booked: false,
  };

  await db.runTransaction(async (tx) => {
    // Only the attempt that commits may leave a message to send.
    notice = null;
    const [eventSnap, participationSnap, requesterSnap, rosterSlot] = await Promise.all([
      tx.get(eventRef),
      tx.get(participationRef),
      tx.get(requesterRef),
      readCatchBookingRoster({db, tx, eventId, uid: userId,
        verifiedPhone: () => loadVerifiedRosterPhone(userId)}),
    ]);
    const writeRoster = (patch: Record<string, unknown>) =>
      writeCatchBookingRoster({db, tx, slot: rosterSlot,
        booking: participationAfterPatch(participationSnap.data(), patch),
        now: admin.firestore.Timestamp.now()});
    if (!eventSnap.exists) {
      throw new HttpsError("not-found",
        "We couldn't find that event. It may have been removed.");
    }
    if (!requesterSnap.exists) {
      throw new HttpsError("not-found",
        "We couldn't find that profile. It may have been removed.");
    }

    const event = await readEventWithCohortCounts(tx, db, eventId,
      requireDoc<EventDocument>(eventSnap, "EventDocument"));
    const requester = requireDoc<UserProfileDocument>(
      requesterSnap,
      "UserProfileDocument (join request)"
    );
    if (event.status === "cancelled") {
      throw new HttpsError(
        "failed-precondition",
        "This event was canceled, so you can't answer requests."
      );
    }

    const policy = eventPolicyFromEvent(event);
    if (!policy.admission.manualApprovalRequired) {
      throw new HttpsError(
        "failed-precondition",
        "This event does not use request approval."
      );
    }

    const organizerSnap = await tx.get(eventOrganizerRef(db, event));
    const organizer = requireEventOrganizer(organizerSnap, event);
    if (!canForEventOrganizer(organizer, event, hostUid, "guests")) {
      throw new HttpsError(
        "permission-denied",
        "Only an organizer manager can review event requests."
      );
    }

    const participation = participationSnap.exists ?
      participationSnap.data() as {
        status?: string;
        hostApprovalStatus?: string | null;
      } :
      null;

    if (pile !== undefined) {
      const reason = participation?.status !== "waitlisted" ?
        (participation?.status === "cancelled" &&
          participation.hostApprovalStatus === "pending" ?
          joinRequestWithdrawn : joinRequestAnswered) :
        participation.hostApprovalStatus !== "pending" ?
          joinRequestAnswered :
          rosterSlot.existing?.requestPile !== pile ?
            joinRequestMoved : null;
      if (reason) {
        throw new HttpsError("failed-precondition",
          "This request changed since you sorted it.", {reason});
      }
    }

    if (
      decision === "approve" &&
      (participation?.status === "signedUp" ||
        participation?.status === "attended")
    ) {
      result = {decision: "approved", booked: true};
      return;
    }

    if (participation?.status !== "waitlisted") {
      throw new HttpsError(
        "failed-precondition",
        "This person does not have an active request."
      );
    }
    requireEventTimeRange(event);

    const cohortId = await readBookingCohort({db, tx, eventId, uid: userId,
      booking: participation}) ?? cohortIdForUser(requester);
    const decidedAt = deps.serverTimestamp();

    if (decision === "decline") {
      const currentWaitlistedCount = event.waitlistedCount ?? 1;
      updateEventBookingCounters(tx, eventRef, {
        waitlistedCount: Math.max(0, currentWaitlistedCount - 1),
        waitlistedCohortCounts: decrementCount(
          event.waitlistedCohortCounts ?? {},
          cohortId
        ),
      });
      const declined = {
        ...eventParticipationPatch({
          exists: participationSnap.exists,
          eventId,
          organizerId: event.organizerId,
          uid: userId,
          status: "cancelled",
          genderAtSignup: requester.gender,
        }),
        hostApprovalStatus: "declined",
        hostApprovalDecidedAt: decidedAt,
        hostApprovalDecidedBy: hostUid,
      };
      tx.set(participationRef, declined, {merge: true});
      writeRoster(declined);
      notice = recordRequestDecision({
        tx,
        db,
        event,
        eventId,
        userId,
        requester,
        decision: "declined",
      });
      result = {decision: "declined", booked: false};
      return;
    }

    const activeParticipations =
      await eventBookingsByStatusInTransaction(tx, db, eventId, [
        "signedUp",
        "attended",
      ]);
    if (await hasBlockingRelationshipInTransaction(
      tx,
      db,
      userId,
      participantUids(activeParticipations)
    )) {
      throw new HttpsError(
        "failed-precondition",
        "This event is unavailable."
      );
    }

    // Count as signup does: admitted places and holds from the seat ledger,
    // plus places live waitlist offers reserve, so an approval does not
    // promise a place that is already spoken for.
    const seatLedger = await requireEventSeatLedger({db, tx, eventId});
    const roster = await rosterWithReservedWaitlistOffersInTransaction(
      tx,
      db,
      eventId,
      {
        ...rosterFromEvent(event),
        totalBooked: seatLedger.occupied + heldSeatCount(seatLedger),
      },
      {excludeUid: userId}
    );
    assertPolicyAllowsSignup({
      policy,
      cohortId,
      roster,
      hasHostApproval: true,
      hasActiveCommunityMembership: await hasEventCommunityMembership({
        db, tx, organizerId: event.organizerId, uid: userId,
        policy,
      }),
    });
    const amountInPaise = quotePriceInPaise({policy, cohortId, roster});

    const approved = {
      hostApprovalStatus: "approved",
      hostApprovalDecidedAt: decidedAt,
      hostApprovalDecidedBy: hostUid,
    };
    tx.set(participationRef, approved, {merge: true});
    writeRoster(approved);

    if (amountInPaise === 0) {
      shouldBookApprovedFreeRequest = true;
      result = {decision: "approved", booked: true};
      return;
    }

    notice = recordRequestDecision({
      tx,
      db,
      event,
      eventId,
      userId,
      requester,
      decision: "approved",
    });
    result = {decision: "approved", booked: false};
  });

  if (shouldBookApprovedFreeRequest) {
    await deps.signUpForEvent(db, eventId, userId, undefined, {
      hasHostApproval: true,
    });
  }

  if (notice) await sendMessage(db, notice, deps.sendNotification);

  return result;
}

/**
 * Records the decision in the guest's activity.
 * @param {object} params Notification inputs.
 * @return {Message} The message to send once the decision is saved.
 */
function recordRequestDecision(params: {
  tx: FirebaseFirestore.Transaction;
  db: FirebaseFirestore.Firestore;
  event: EventDocument;
  eventId: string;
  userId: string;
  requester: UserProfileDocument;
  decision: "approved" | "declined";
}): Message {
  const copy = requestDecisionCopy(params.event, params.decision);
  setActivityNotificationInTransaction(params.tx, params.db, {
    id: activityNotificationId(
      "eventUpdated",
      `${params.decision}Request_${params.eventId}_${params.userId}`
    ),
    uid: params.userId,
    type: "eventUpdated",
    title: copy.title,
    body: copy.body,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
    eventId: params.eventId,
    organizerId: params.event.organizerId,
  });
  return {
    type: "joinRequestDecision",
    uid: params.userId,
    person: {settings: params.requester},
    content: {
      title: copy.title,
      body: copy.body,
      type: "eventUpdated",
      eventId: params.eventId,
      organizerId: params.event.organizerId,
    },
  };
}

/**
 * Builds user-facing request decision copy for activity and push surfaces.
 * @param {EventDocument} event Event document.
 * @param {string} decision Host decision.
 * @return {object} Notification copy.
 */
function requestDecisionCopy(
  event: EventDocument,
  decision: "approved" | "declined"
): {title: string; body: string} {
  const locationName = event.meetingLocation?.name ?? event.meetingPoint ??
    "venue to be confirmed";
  const eventLabel = typeof event.distanceKm === "number" &&
    Number.isFinite(event.distanceKm) ?
    `${formatDistance(event.distanceKm)} event` :
    event.name?.trim() || "event";
  return decision === "approved" ? {
    title: "Request approved",
    body: `Complete booking for your ${eventLabel} from ${locationName}.`,
  } : {
    title: "Request declined",
    body: `The host declined your request for the ${eventLabel} ` +
      `from ${locationName}.`,
  };
}

/**
 * Formats event distance for compact notification copy.
 * @param {number} distanceKm Event distance in kilometers.
 * @return {string} Display distance.
 */
function formatDistance(distanceKm: number): string {
  if (Number.isInteger(distanceKm)) return `${distanceKm} km`;
  return `${distanceKm.toFixed(1)} km`;
}

export const decideEventJoinRequest = callable({
  name: "decideEventJoinRequest",
  policy: eventManagers,
  input: validateEventJoinRequestDecisionCallablePayload,
  handler: (request) => decideEventJoinRequestHandler(request),
});
