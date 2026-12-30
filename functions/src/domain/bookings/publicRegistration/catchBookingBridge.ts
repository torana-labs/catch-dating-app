import * as admin from "firebase-admin";
import {type CatchBookingRosterSlot, participationAfterPatch,
  readCatchBookingRoster, writeCatchBookingRoster} from "../catchBookingRoster";
import type {
  EventDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {
  eventParticipationId,
  eventParticipationPatch,
} from "../../../platform/access/relationshipDocuments";
import {writeEventGuestDisclosure} from
  "../admissionVisibility";
import {readBookingCohort, writeBookingCohort} from
  "../../../platform/profiles/bookingPrivateFacts";
import {
  activityNotificationId,
  eventActivityNotificationCopy,
  setActivityNotificationInTransaction,
} from "../../../platform/push/notifications";
import {cohortIdForUser, decrementCount, incrementCount} from "../../events/eventPolicy";
import {registrationUnavailable} from
  "../../events/publicRegistrationTerms";
import {readRecord, readRecordIfAny} from
  "../../../platform/records/checkedReads";
import {validateStoredUser} from "../../../platform/records/storedUser";
import {validateEventBookingDocument} from
  "../../../platform/generated/validators/eventBookingDocument";

const PUBLIC_PAYMENT_PREFIX = "pp_";

type Participation = {
  status?: string;
  paymentId?: string | null;
  genderAtSignup?: string | null;
};

/** A Consumer booking whose seat and money belong to an organizer-routed
 * public payment rather than to Catch's native checkout.
 */
export function isPublicPaymentBooking(
  paymentId: unknown,
  expectedPaymentId?: string,
): boolean {
  return typeof paymentId === "string" &&
    paymentId.startsWith(PUBLIC_PAYMENT_PREFIX) &&
    (expectedPaymentId === undefined || paymentId === expectedPaymentId);
}

/** Reads, inside the admission transaction, what the Consumer app needs to
 * show an organizer-routed paid admission as its own booking. Website-only
 * guests have no Catch profile, so their roster row remains the whole booking.
 */
export async function prepareCatchBookingAdmission(input: {
  db: FirebaseFirestore.Firestore;
  tx: FirebaseFirestore.Transaction;
  eventId: string;
  uid: string;
  paymentId: string;
  /** The web registration's roster row: the same guest's row. */
  attendeeId: string;
}) {
  const {db, tx, eventId, uid, paymentId} = input;
  const participationRef = db.collection("eventBookings")
    .doc(eventParticipationId(eventId, uid));
  const [userSnap, participationSnap, rosterSlot] = await Promise.all([
    tx.get(db.collection("users").doc(uid)),
    tx.get(participationRef),
    readCatchBookingRoster({db, tx, eventId, uid,
      attendeeId: input.attendeeId}),
  ]);
  if (!userSnap.exists) return null;
  const user = readRecord(userSnap, validateStoredUser);
  const existing = readRecordIfAny(participationSnap,
    validateEventBookingDocument);
  // The seat snapshot already proved this UID holds no active seat. An active
  // edge without one is drift that must not be silently overwritten.
  if (["signedUp", "attended"].includes(existing?.status ?? "")) {
    registrationUnavailable("You already have a booking for this event. " +
      "Ask the organizer for help.");
  }
  const gender = typeof user.gender === "string" && user.gender ?
    user.gender : null;
  const cohortId = cohortIdForUser(user);
  const wasWaitlisted = existing?.status === "waitlisted";
  const waitlistedCohort = wasWaitlisted ? await readBookingCohort({db, tx,
    eventId, uid, booking: existing}) : undefined;
  return {
    eventCounts(event: EventDocument): Record<string, unknown> {
      return {
        ...(gender ? {[`genderCounts.${gender}`]:
          admin.firestore.FieldValue.increment(1)} : {}),
        cohortCounts: incrementCount(event.cohortCounts ?? {}, cohortId),
        ...(wasWaitlisted ? {
          waitlistedCount: admin.firestore.FieldValue.increment(-1),
          waitlistedCohortCounts: decrementCount(
            event.waitlistedCohortCounts ?? {},
            waitlistedCohort ?? cohortId,
          ),
        } : {}),
      };
    },
    apply(event: EventDocument): void {
      const organizerId = event.organizerId;
      const admission = eventParticipationPatch({
        exists: participationSnap.exists,
        eventId,
        organizerId,
        uid,
        status: "signedUp",
        genderAtSignup: gender ?? undefined,
        paymentId,
      });
      tx.set(participationRef, admission, {merge: true});
      writeBookingCohort({db, tx, eventId, uid, cohortAtSignup: cohortId});
      writeEventGuestDisclosure({db, tx, eventId, uid, event, gender});
      // The admission writes the web row itself; it gains only the booking
      // facts and the pointer here.
      writeCatchBookingRoster({db, tx, slot: rosterSlot,
        booking: participationAfterPatch(participationSnap.data(), admission),
        now: admin.firestore.Timestamp.now(), factsOnly: true});
      const copy = eventActivityNotificationCopy("eventSignup", event);
      setActivityNotificationInTransaction(tx, db, {
        id: activityNotificationId("eventSignup", eventId),
        uid,
        type: "eventSignup",
        title: copy.title,
        body: copy.body,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        eventId,
        organizerId,
      });
    },
  };
}

/** The Consumer edge and event counts released by a guest cancelling an
 * organizer-routed paid admission. A host-cancelled event keeps its edges,
 * matching native bookings on cancelled events.
 */
export function catchBookingCancellation(input: {
  db: FirebaseFirestore.Firestore;
  tx: FirebaseFirestore.Transaction;
  rosterSlot: CatchBookingRosterSlot;
  participationRef: FirebaseFirestore.DocumentReference;
  participation: Participation;
  event: EventDocument;
  eventId: string;
  uid: string;
  /** The cohort the booking was counted under (readBookingCohort). */
  cohortAtSignup?: string;
}): Record<string, unknown> {
  const {tx, participationRef, participation, event, eventId, uid} = input;
  const cancellation = eventParticipationPatch({
    exists: true,
    eventId,
    organizerId: event.organizerId,
    uid,
    status: "cancelled",
  });
  tx.set(participationRef, cancellation, {merge: true});
  writeCatchBookingRoster({db: input.db, tx, slot: input.rosterSlot,
    booking: participationAfterPatch(participation, cancellation),
    now: admin.firestore.Timestamp.now(), factsOnly: true});
  const gender = participation.genderAtSignup;
  return {
    ...(gender ? {[`genderCounts.${gender}`]:
      Math.max(0, (event.genderCounts?.[gender] ?? 1) - 1)} : {}),
    ...(input.cohortAtSignup ? {cohortCounts: decrementCount(
      event.cohortCounts ?? {}, input.cohortAtSignup)} : {}),
  };
}
