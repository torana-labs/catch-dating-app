import * as logger from "firebase-functions/logger";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import type {EventBookingDocument, EventDocument} from
  "../../platform/generated/firestoreAdminTypes";
import type {AnswerEventRequestsCallablePayload} from
  "../../platform/generated/answerEventRequestsCallablePayload";
import type {AnswerEventRequestsCallableResponse} from
  "../../platform/generated/answerEventRequestsCallableResponse";
import type {SortEventRequestsCallablePayload} from
  "../../platform/generated/sortEventRequestsCallablePayload";
import type {SortEventRequestsCallableResponse} from
  "../../platform/generated/sortEventRequestsCallableResponse";
import {validateAnswerEventRequestsCallablePayload} from
  "../../platform/generated/validators/answerEventRequestsInput";
import {validateSortEventRequestsCallablePayload} from
  "../../platform/generated/validators/sortEventRequestsInput";
import {requireAuth} from "../../platform/access/auth";
import {canForEventOrganizer, eventOrganizerRef, requireEventOrganizer} from
  "../../platform/access/eventOrganizers";
import {eventParticipationId} from
  "../../platform/access/relationshipDocuments";
import {callableWithLimits} from "../../platform/callables/callable";
import {eventManagers} from "../../platform/callables/policies";
import {requireDoc, validateCallableWithAjv} from
  "../../platform/callables/validation";
import {decideJoinRequest, joinRequestAnswered, joinRequestDeps,
  joinRequestMoved, joinRequestWithdrawn} from "./decideEventJoinRequest";
import type {DecideEventJoinRequestDeps} from "./decideEventJoinRequest";

type SortOutcome =
  SortEventRequestsCallableResponse["guests"][number]["outcome"];
type AnswerOutcome =
  AnswerEventRequestsCallableResponse["guests"][number]["outcome"];
type SortDeps = Pick<DecideEventJoinRequestDeps,
  "firestore" | "checkRateLimit">;

/**
 * Moves people who asked to join between the team's piles, without telling
 * anyone or answering a request. The pile sits on the guest's roster row,
 * which only the event's team can read; their own booking never shows it.
 * @param {CallableRequest<unknown>} request The manager's moves.
 * @param {SortDeps} deps What the handler reads and writes through.
 * @return {Promise<object>} What became of each move, in order.
 */
export async function sortEventRequestsHandler(
  request: CallableRequest<unknown>, deps: SortDeps = joinRequestDeps,
): Promise<SortEventRequestsCallableResponse> {
  const hostUid = requireAuth(request);
  const data = validateCallableWithAjv<SortEventRequestsCallablePayload>(
    request, validateSortEventRequestsCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, hostUid, "sortEventRequests",
    {maxRequests: 120, windowMs: 60 * 1000});
  // One guest sent twice takes their last move.
  const moves = new Map(data.guests.map((move) => [move.userId, move.pile]));
  const outcomes = await db.runTransaction(async (tx) => {
    await requireGuestManager(db, tx, data.eventId, hostUid);
    const rows = await Promise.all([...moves].map(async ([uid, pile]) => {
      const booking = (await tx.get(db.collection("eventBookings")
        .doc(eventParticipationId(data.eventId, uid)))).data() as
        EventBookingDocument | undefined;
      const row = booking?.attendeeId ? db.collection("eventAttendees")
        .doc(booking.attendeeId) : null;
      return {uid, pile, booking, row,
        known: row !== null && (await tx.get(row)).exists};
    }));
    return new Map(rows.map(({uid, pile, booking, row, known}):
      [string, SortOutcome] => {
      if (booking?.status !== "waitlisted" ||
          booking.hostApprovalStatus !== "pending") return [uid, "decided"];
      if (!row || !known) return [uid, "unavailable"];
      tx.update(row, {requestPile: pile});
      return [uid, "saved"];
    }));
  });
  return {eventId: data.eventId, guests: data.guests.map(({userId}) =>
    ({userId, outcome: outcomes.get(userId)!}))};
}

/**
 * Answers people who asked to join as the team sorted them, one after
 * another: each approval takes a place the next one has to see. Someone a
 * teammate moved or answered meanwhile is left alone, and one the event has
 * no place for never holds up the rest.
 * @param {CallableRequest<unknown>} request The guests, and the pile the
 *   manager saw each in.
 * @param {DecideEventJoinRequestDeps} deps Injectable dependencies.
 * @return {Promise<object>} What became of each request, in order.
 */
export async function answerEventRequestsHandler(
  request: CallableRequest<unknown>,
  deps: DecideEventJoinRequestDeps = joinRequestDeps,
): Promise<AnswerEventRequestsCallableResponse> {
  const hostUid = requireAuth(request);
  const data = validateCallableWithAjv<AnswerEventRequestsCallablePayload>(
    request, validateAnswerEventRequestsCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, hostUid, "answerEventRequests",
    {maxRequests: 20, windowMs: 60 * 1000});
  await db.runTransaction((tx) =>
    requireGuestManager(db, tx, data.eventId, hostUid));
  const guests: AnswerEventRequestsCallableResponse["guests"] = [];
  for (const {userId, pile} of data.guests) {
    let outcome: AnswerOutcome = "sent";
    try {
      await decideJoinRequest({hostUid, eventId: data.eventId, userId, pile,
        decision: pile === "letIn" ? "approve" : "decline"}, deps);
    } catch (error) {
      outcome = refusal(error, data.eventId);
    }
    guests.push({userId, outcome});
  }
  return {eventId: data.eventId, guests};
}

async function requireGuestManager(db: FirebaseFirestore.Firestore,
  tx: FirebaseFirestore.Transaction, eventId: string, hostUid: string):
  Promise<void> {
  const event = requireDoc<EventDocument>(
    await tx.get(db.collection("events").doc(eventId)), "EventDocument");
  const organizer = requireEventOrganizer(
    await tx.get(eventOrganizerRef(db, event)), event);
  if (!canForEventOrganizer(organizer, event, hostUid, "guests")) {
    throw new HttpsError("permission-denied",
      "Only an organizer manager can review event requests.");
  }
}

/** Why one guest was not answered; the rest still are. */
function refusal(error: unknown, eventId: string): AnswerOutcome {
  const reason = error instanceof HttpsError ?
    (error.details as {reason?: unknown} | undefined)?.reason : undefined;
  switch (reason) {
  case joinRequestAnswered: return "answered";
  case joinRequestMoved: return "moved";
  case joinRequestWithdrawn: return "unavailable";
  case "full":
  case "generalCapacityUnavailable":
  case "pairCapacityUnavailable":
  case "cohortCapacityUnavailable":
    return "full";
  case "membershipRequired":
  case "outOfRatioReviewRequired":
    return "notAllowed";
  }
  logger.warn("event_request_answer_failed", {eventId,
    code: error instanceof HttpsError ? error.code : "internal"});
  return "failed";
}

export const sortEventRequests = callableWithLimits(
  {timeoutSeconds: 60, maxInstances: 20},
  {
    name: "sortEventRequests",
    policy: eventManagers,
    input: validateSortEventRequestsCallablePayload,
    handler: (request) => sortEventRequestsHandler(request),
  },
);

export const answerEventRequests = callableWithLimits(
  {timeoutSeconds: 120, maxInstances: 20},
  {
    name: "answerEventRequests",
    policy: eventManagers,
    input: validateAnswerEventRequestsCallablePayload,
    handler: (request) => answerEventRequestsHandler(request),
  },
);
