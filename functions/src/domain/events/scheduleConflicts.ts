import {HttpsError} from "firebase-functions/v2/https";
import type {
  EventDocument,
} from "../../platform/generated/firestoreAdminTypes";
import {EVENT_MAX_DURATION_MINUTES} from "../../platform/businessRules";
import {withoutProgramEvents} from "../../platform/records/programEvents";
import {readRecord} from
  "../../platform/records/checkedReads";
import {validateEventDocument} from
  "../../platform/generated/validators/eventDocument";

const MINUTE_MS = 60 * 1000;
const USER_SCHEDULE_STATUSES = ["signedUp", "waitlisted", "attended"];

interface EventWindow {
  eventId: string;
  startTimeMillis: number;
  endTimeMillis: number;
}

interface OrganizerScheduleParams extends EventWindow {
  organizerId: string;
}

interface UserScheduleParams extends EventWindow {
  uid: string;
}

/** Reads through a transaction, or straight from the database. */
type ScheduleReader = Pick<FirebaseFirestore.Transaction, "get">;

/**
 * Validates the server-owned event duration invariant.
 * @param {number} startTimeMillis Event start in epoch milliseconds.
 * @param {number} endTimeMillis Event end in epoch milliseconds.
 */
export function assertValidEventTimeRange(
  startTimeMillis: number,
  endTimeMillis: number
) {
  if (endTimeMillis <= startTimeMillis) {
    throw new HttpsError(
      "invalid-argument",
      "Event end time must be after the start time."
    );
  }

  const durationMinutes = (endTimeMillis - startTimeMillis) / MINUTE_MS;
  if (durationMinutes > EVENT_MAX_DURATION_MINUTES) {
    throw new HttpsError(
      "invalid-argument",
      `Events cannot be longer than ${EVENT_MAX_DURATION_MINUTES / 1440} days.`
    );
  }
}

/**
 * Refuses an event that overlaps another active event of the organizer.
 *
 * Nothing is reserved: the query runs in the transaction that saves the
 * event, so if two overlapping events are saved at once Firestore retries
 * one, and it then sees the other.
 * @param {FirebaseFirestore.Transaction} tx Firestore transaction.
 * @param {FirebaseFirestore.Firestore} db Firestore instance.
 * @param {OrganizerScheduleParams} params Event schedule params.
 */
export async function assertOrganizerScheduleFreeInTransaction(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  params: OrganizerScheduleParams
) {
  assertValidEventTimeRange(params.startTimeMillis, params.endTimeMillis);
  const snap = await tx.get(db
    .collection("events")
    .where("organizerId", "==", params.organizerId)
    .where("status", "==", "active"));
  // A program's functions overlap each other and the organizer's own events.
  if (withoutProgramEvents(snap.docs).some((doc) => doc.id !== params.eventId &&
      eventDocOverlaps(readRecord(doc,
        validateEventDocument), params.startTimeMillis,
      params.endTimeMillis))) {
    throw new HttpsError(
      "failed-precondition",
      "This organizer already has an event during that time.",
      {reason: "organizer_schedule_conflict"}
    );
  }
}

/**
 * Refuses a booking or waitlist place that overlaps another of the guest's.
 * Must run in the transaction that saves the booking, for the same reason as
 * the organizer check.
 * @param {FirebaseFirestore.Transaction} tx Firestore transaction.
 * @param {FirebaseFirestore.Firestore} db Firestore instance.
 * @param {UserScheduleParams} params User schedule params.
 */
export async function assertUserScheduleFreeInTransaction(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  params: UserScheduleParams
) {
  if (await readUserScheduleConflict(tx, db, params)) throw userConflict();
}

/**
 * Checks before a payment order is created, outside any transaction. The
 * booking itself checks again as it is saved.
 * @param {FirebaseFirestore.Firestore} db Firestore instance.
 * @param {UserScheduleParams} params User schedule params.
 */
export async function assertNoUserEventScheduleConflict(
  db: FirebaseFirestore.Firestore,
  params: UserScheduleParams
) {
  const direct = {get: (source: {get(): Promise<unknown>}) => source.get()} as
    unknown as ScheduleReader;
  if (await readUserScheduleConflict(direct, db, params)) throw userConflict();
}

function userConflict(): HttpsError {
  return new HttpsError("failed-precondition",
    "You are already booked or waitlisted for another event at that time.");
}

async function readUserScheduleConflict(
  reader: ScheduleReader,
  db: FirebaseFirestore.Firestore,
  params: UserScheduleParams
): Promise<boolean> {
  assertValidEventTimeRange(params.startTimeMillis, params.endTimeMillis);
  const bookings = await reader.get(db.collection("eventBookings")
    .where("uid", "==", params.uid)
    .where("status", "in", USER_SCHEDULE_STATUSES));
  const events = await Promise.all(bookings.docs
    .map((doc) => doc.data().eventId)
    .filter((eventId): eventId is string =>
      typeof eventId === "string" && eventId !== params.eventId)
    .map((eventId) => reader.get(db.collection("events").doc(eventId))));
  return events.some((snap) => snap.exists &&
    eventDocOverlaps(readRecord(snap,
      validateEventDocument), params.startTimeMillis,
    params.endTimeMillis));
}

function eventDocOverlaps(
  event: EventDocument,
  startTimeMillis: number,
  endTimeMillis: number
): boolean {
  if (event.status === "cancelled") return false;
  const progressive = event as EventDocument & {
    publicationState?: unknown;
    setupRevision?: unknown;
  };
  // First-page private events have a start but no committed end, so they
  // take up no time until their details are configured.
  if (event.endTime == null && progressive.publicationState === "private" &&
      Number.isSafeInteger(progressive.setupRevision) &&
      (progressive.setupRevision as number) >= 1) return false;
  if (typeof event.startTime?.toMillis !== "function" ||
      typeof event.endTime?.toMillis !== "function") {
    throw new HttpsError("failed-precondition",
      "An active event has an incomplete schedule.");
  }
  return intervalsOverlap(
    startTimeMillis,
    endTimeMillis,
    event.startTime.toMillis(),
    event.endTime.toMillis()
  );
}

function intervalsOverlap(
  startA: number,
  endA: number,
  startB: number,
  endB: number
): boolean {
  return startA < endB && startB < endA;
}
