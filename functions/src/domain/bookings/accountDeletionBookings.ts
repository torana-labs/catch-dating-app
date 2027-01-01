import {createHash} from "node:crypto";
import {Timestamp} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import type {EventAttendeeDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {logHiddenCause} from "../../platform/callables/hiddenCause";
import {eventParticipationId} from
  "../../platform/access/relationshipDocuments";
import {bookingPayments} from "../payments/bookingPayments";
import {GUEST_PAYMENTS} from "../payments/guestPayments";
import {cancelFutureBookingsForSafety, type SafetyBookingDeps} from
  "../safety/accountActionBookings";
import {eventGuestCancellationQuote} from
  "./eventCheckout/eventCancellationPolicy";
import type {EventSeatPaymentState} from "./eventCheckout/eventPaymentState";
import {updateEventBookingCounters} from "../events/eventDocumentWrites";
import {FirestoreSeatIdentityAuthority, seatIdentityValueHash} from
  "./seatIdentityAuthority";
import {applyFirestoreSeat, FirestoreSeatTransaction, prepareFirestoreSeat}
  from "./seatAuthority/firestoreAdapter";
import {reservationPlaces} from "./seatAuthority/seatAuthority";

/** Cancels one booking paid to the organizer's own account. */
type CancelPaidAdmission = (input: {
  db: FirebaseFirestore.Firestore;
  paymentId: string;
  nowMillis: number;
  guest?: {uid: string; expectedRefundAmountPaise: number};
}) => Promise<boolean>;

/** The guest's own cancellation paths; the entry passes the deployed ones. */
export interface DeletionBookingDeps extends SafetyBookingDeps {
  /** One per guest payment that admits to an event, by its purpose. */
  cancelPaidAdmission: Record<"publicEvent" | "offer", CancelPaidAdmission>;
}

interface DeletionBookingInput {
  db: FirebaseFirestore.Firestore;
  uid: string;
  nowMillis: number;
}

/** Said when a payment page is still open, so nothing may be deleted yet. */
export const UNFINISHED_PAYMENT_MESSAGE =
  "You have a payment that isn’t finished. Finish it or wait a few " +
  "minutes, then delete your account.";

/**
 * Cancels every upcoming booking of an account that is being deleted, the
 * way its guest would, so each event's own refund rules apply. A refund is
 * recorded on the payment in the transaction that cancels the booking. The
 * payment jobs finish it from that record alone, after the person is gone.
 *
 * It runs before anything of the person is removed, and refuses, naming the
 * event, when a booking cannot be cancelled. Running it again continues with
 * what is left.
 * @param {DeletionBookingInput} input The account and the time.
 * @param {DeletionBookingDeps} deps The cancellation paths.
 */
export async function cancelBookingsBeforeDeletion(
  input: DeletionBookingInput, deps: DeletionBookingDeps): Promise<void> {
  const {db, uid, nowMillis} = input;
  await assertNoOpenCheckout(db, uid);
  const failed = await cancelPaidAdmissions(input, deps);
  const outcome = await cancelFutureBookingsForSafety(db, uid, nowMillis,
    deps);
  outcome.failedEventIds.forEach((eventId) => failed.add(eventId));
  // What is left either needs the organizer's checkout, and failed above, or
  // is a guest-list row without a Catch booking.
  for (const eventId of outcome.needsOrganizerEventIds) {
    const booking = (await db.collection("eventBookings")
      .doc(eventParticipationId(eventId, uid)).get()).data();
    if (booking?.status === "signedUp") failed.add(eventId);
    else if (!failed.has(eventId)) await cancelOwnRows(input, eventId, failed);
  }
  if (failed.size > 0) {
    await showToStaff(input, failed);
    await refuse(db, [...failed][0]);
  }
}

/** A checkout that still holds a place may yet take the person's money. */
async function assertNoOpenCheckout(db: FirebaseFirestore.Firestore,
  uid: string): Promise<void> {
  const aliases = await db.collection("eventSeatIdentityAliases")
    .where("valueHash", "==", seatIdentityValueHash("uid", uid)).get();
  for (const alias of aliases.docs) {
    const {state, eventId, canonicalKey} = alias.data();
    if (state !== "ready") continue;
    const held = await db.runTransaction((tx) =>
      new FirestoreSeatTransaction(db, tx).reservation(eventId, canonicalKey));
    if (held?.checkoutHold) {
      throw new HttpsError("failed-precondition", UNFINISHED_PAYMENT_MESSAGE);
    }
  }
}

/** Bookings paid to the organizer's own account: refunded from there. */
async function cancelPaidAdmissions(input: DeletionBookingInput,
  deps: DeletionBookingDeps): Promise<Set<string>> {
  const {db, uid, nowMillis} = input;
  const failed = new Set<string>();
  const [payments, rows] = await Promise.all([
    db.collection(GUEST_PAYMENTS).where("recipientUid", "==", uid).get(),
    db.collection("eventAttendees").where("linkedUid", "==", uid).get(),
  ]);
  for (const doc of payments.docs) {
    const payment = doc.data() as EventSeatPaymentState & {purpose: string};
    // A payment our staff are looking at keeps its booking until they are done.
    const inReview = payment.status === "reviewRequired" &&
      payment.admissionReceiptId !== null && !payment.cancellation;
    if (payment.purpose !== "publicEvent" && payment.purpose !== "offer" ||
        payment.status !== "admitted" && !inReview) continue;
    const {eventId} = payment;
    const event = (await db.collection("events").doc(eventId).get()).data();
    const eventCancelled = event?.status === "cancelled";
    if (!eventCancelled && !(event?.startTime?.toMillis() > nowMillis)) {
      continue;
    }
    // Someone already let in, or taken off by the organizer, has no booking
    // left to cancel.
    const row = rows.docs.find((found) => found.data().eventId === eventId &&
      found.data().revenueOrderReference === payment.providerOrderId);
    if (row && row.data().status !== "registered" &&
        !(eventCancelled && row.data().status === "checkedIn")) continue;
    const quote = eventCancelled ? null :
      eventGuestCancellationQuote(payment, nowMillis);
    try {
      const cancelled = !inReview && (eventCancelled || quote !== null) &&
        await deps.cancelPaidAdmission[payment.purpose]({db,
          paymentId: doc.id, nowMillis,
          // The host's own cancellation gives everything back, and its
          // refund is queued here because the guest-list row that proves the
          // booking is about to lose its person.
          ...(quote ? {guest: {uid,
            expectedRefundAmountPaise: quote.refundAmountPaise}} : {})});
      if (!cancelled) failed.add(eventId);
    } catch (error) {
      logHiddenCause("cancelling a paid booking before account deletion",
        error);
      failed.add(eventId);
    }
  }
  return failed;
}

/**
 * Takes the person off the list of an event they registered for, free, on
 * the website. Rows the organizer added stay the organizer's.
 */
async function cancelOwnRows(input: DeletionBookingInput, eventId: string,
  failed: Set<string>): Promise<void> {
  const {db, uid, nowMillis} = input;
  const rows = await db.collection("eventAttendees")
    .where("linkedUid", "==", uid).where("eventId", "==", eventId)
    .limit(3).get();
  for (const {ref, id} of rows.docs) {
    try {
      await db.runTransaction(async (tx) => {
        const row = (await tx.get(ref)).data() as EventAttendeeDocument |
          undefined;
        if (!row || row.source !== "webOtp" || row.status !== "registered" ||
            row.linkedUid !== uid) return;
        const identity = await new FirestoreSeatIdentityAuthority().resolve({
          db, tx, eventId, organizerId: row.organizerId,
          subject: {kind: "importAttendee", attendeeId: id}});
        const seats = new FirestoreSeatTransaction(db, tx);
        const ledger = await seats.ledger(eventId);
        const reservation = identity ?
          await seats.reservation(eventId, identity.key) : null;
        if (!identity || !ledger || !reservation?.active) {
          throw new Error("The registration has no seat to release.");
        }
        const requestId = "delete_" + createHash("sha256")
          .update(`${eventId}\u001f${id}\u001f${reservation.revision}`)
          .digest("hex").slice(0, 48);
        const release = await prepareFirestoreSeat({db, tx,
          identityAuthority: {resolve: async () => identity},
          command: {eventId, subject: identity, operation: "release",
            requestId, expectedLedgerRevision: ledger.revision,
            expectedCapacityRevision: ledger.capacityRevision,
            expectedMigrationRevision: ledger.migrationRevision,
            expectedReservationRevision: reservation.revision, nowMillis}});
        applyFirestoreSeat(release);
        updateEventBookingCounters(tx, db.collection("events").doc(eventId),
          {bookedCount: ledger.occupied - reservationPlaces(reservation)});
        const now = Timestamp.fromMillis(nowMillis);
        tx.update(ref, {status: "cancelled", cancelledAt: now,
          preCheckInStatus: null, updatedAt: now});
      });
    } catch (error) {
      logHiddenCause("cancelling a registration before account deletion",
        error);
      failed.add(eventId);
    }
  }
}

/**
 * Some bookings can never be cancelled by trying again: one paid for twice,
 * or a payment that no longer matches its order. Marking the payment puts it
 * among Admin's payment issues, where it stays until the booking is
 * cancelled. A payment in review is listed there already.
 */
async function showToStaff(input: DeletionBookingInput,
  eventIds: Set<string>): Promise<void> {
  const {db, uid, nowMillis} = input;
  const found = await Promise.all([...eventIds].flatMap((eventId) => [
    bookingPayments(db).where("userId", "==", uid)
      .where("eventId", "==", eventId).limit(20).get(),
    db.collection(GUEST_PAYMENTS).where("recipientUid", "==", uid)
      .where("eventId", "==", eventId).limit(20).get(),
  ]));
  for (const {ref} of found.flatMap((payments) => payments.docs)) {
    await db.runTransaction(async (tx) => {
      const payment = (await tx.get(ref)).data();
      if (!payment || payment.deletionBlockedAtMillis ||
          payment.status !== "completed" && payment.status !== "admitted") {
        return;
      }
      tx.update(ref, {deletionBlockedAtMillis: nowMillis});
    });
  }
}

async function refuse(db: FirebaseFirestore.Firestore, eventId: string):
  Promise<never> {
  const name = (await db.collection("events").doc(eventId).get())
    .data()?.name;
  const event = typeof name === "string" && name.trim() ?
    `“${name.trim().slice(0, 60)}”` : "an upcoming event";
  throw new HttpsError("failed-precondition",
    `We couldn’t cancel your booking for ${event}, so your account isn’t ` +
      "deleted yet. Try again later. If it still doesn’t work, contact " +
      "support.", {reason: "bookingNotCancelled", eventId});
}
