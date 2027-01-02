import {eventGuestCancellationQuote} from "./eventCancellationPolicy";
import type {EventPaymentLedger, EventSeatPaymentState,
  EventPaymentAdmissionReader} from "./eventPaymentState";
import {Timestamp} from "firebase-admin/firestore";
import {readCatchBookingRoster} from "../catchBookingRoster";
import {updateEventBookingCounters} from
  "../../events/eventDocumentWrites";
import type {EventDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {HttpsError} from "firebase-functions/v2/https";
import {validateEventAttendeeDocument} from
  "../../../platform/generated/validators/eventAttendeeDocument";
import {eventParticipationId} from "../../../platform/access/relationshipDocuments";
import {readBookingCohort} from "../../../platform/profiles/bookingPrivateFacts";
import {FirestoreSeatIdentityAuthority, SeatIdentityAuthorityError} from
  "../seatIdentityAuthority";
import {FirestoreSeatTransaction, assertCurrentReadySeatSnapshot} from
  "../seatAuthority/firestoreAdapter";
import {applySeatPlan, prepareSeatCommand, reservationPlaces} from
  "../seatAuthority/seatAuthority";
import {catchBookingCancellation, isPublicPaymentBooking} from
  "../publicRegistration/catchBookingBridge";
import {readEventWithCohortCounts} from
  "../../events/eventCohortCounts";
import {SeatAuthorityError} from "../../events/eventSeatPolicy";
function unavailable(): never {
  throw new HttpsError("failed-precondition",
    "This paid booking can’t be cancelled here. Contact support.");
}

/** Host-event cancellation consumer and authenticated guest cancellation.
 * The event is reread in the same
 * transaction as seat release and refund intent; it does not cancel an event
 * itself. The immutable admission receipt remains historical financial proof.
 * A live settlement lease is preserved for refund coordination, not bypassed.
 */
export async function cancelPaidEventAdmission<P extends EventSeatPaymentState>(
  input: {
  ledger: EventPaymentLedger<P>;
  readAdmission: EventPaymentAdmissionReader<P>;
  db: FirebaseFirestore.Firestore; paymentId: string; nowMillis: number;
  guest?: {uid: string; expectedRefundAmountPaise: number};
  /** The guest deleted their account before deletions cancelled bookings. The
   * terms of that moment count, whether or not the event has been since. */
  pastDeletion?: {deletedAtMillis: number; expectedRefundAmountPaise: number};
}): Promise<boolean> {
  const {db, paymentId, nowMillis, pastDeletion} = input;
  const byGuest = input.guest ?? pastDeletion;
  if (!Number.isSafeInteger(nowMillis) || nowMillis <= 0) unavailable();
  return db.runTransaction(async (tx) => {
    const ref = db.collection(input.ledger.collection).doc(paymentId);
    const payment = input.ledger.parse((await tx.get(ref)).data(), paymentId);
    if (input.guest && payment.recipientUid !== input.guest.uid) {
      throw new HttpsError("permission-denied", "Admission unavailable.");
    }
    // Its refund is saved already; it never gets a second one.
    if (payment.cancellation && pastDeletion) return false;
    if (payment.cancellation) {
      if (input.guest && (payment.cancellation.reason !== "guestCancelled" ||
          payment.cancellation.refundAmountPaise !==
            input.guest.expectedRefundAmountPaise)) unavailable();
      // A later host cancellation restores a full refund even when a guest
      // previously accepted no refund. The seat was already released.
      if (!input.guest && payment.status === "cancelled" &&
          payment.cancellation.reason === "guestCancelled" &&
          payment.cancellation.refundAmountPaise === 0) {
        const event = (await tx.get(db.collection("events")
          .doc(payment.eventId))).data();
        if (event?.status !== "cancelled") return false;
        if ((event.organizerId) !== payment.organizerId) {
          unavailable();
        }
        await input.readAdmission({db, tx, payment, paymentId});
        tx.update(ref, {status: "refundPending",
          cancellation: {...payment.cancellation,
            reason: "eventCancelled", refundAmountPaise: payment.amountPaise,
            requestedAtMillis: nowMillis},
          updatedAt: Timestamp.fromMillis(nowMillis)});
      }
      return true;
    }
    if (!payment.admissionReceiptId || payment.status !== "admitted") {
      return false;
    }
    const {eventId, organizerId, recipientUid} = payment;
    const eventRef = db.collection("events").doc(eventId);
    const stored = (await tx.get(eventRef)).data();
    const event = stored ?
      await readEventWithCohortCounts(tx, db, eventId, stored) : stored;
    const quote = byGuest ? eventGuestCancellationQuote(payment,
      pastDeletion?.deletedAtMillis ?? nowMillis) : {refundAmountPaise: payment.amountPaise};
    if (input.guest) {
      const startsAt = event?.startTime?.toMillis?.();
      if (!quote || quote.refundAmountPaise !==
          input.guest.expectedRefundAmountPaise || event?.status !== "active" ||
          !Number.isSafeInteger(startsAt) || startsAt <= nowMillis) {
        throw new HttpsError("failed-precondition",
          "Cancellation terms changed. Refresh before confirming.");
      }
    } else if (pastDeletion) {
      if (!event || event.status === "cancelled" ||
          quote?.refundAmountPaise !==
            pastDeletion.expectedRefundAmountPaise) return false;
    } else if (event?.status !== "cancelled") return false;
    if (!quote) unavailable();
    const [receipt, participationSnap] = await Promise.all([
      input.readAdmission({db, tx, payment, paymentId}),
      tx.get(db.collection("eventBookings")
        .doc(eventParticipationId(eventId, recipientUid))),
    ]);
    if ((event.organizerId) !== organizerId ||
        payment.refundedAmountPaise !== 0 || !payment.providerPaymentId ||
        !payment.providerOrderId) unavailable();
    const attendeeRef = db.collection("eventAttendees").doc(receipt.attendeeId);
    const attendee = (await tx.get(attendeeRef)).data();
    if (!validateEventAttendeeDocument(attendee) ||
        attendee.eventId !== eventId || attendee.organizerId !== organizerId ||
        attendee.linkedUid !== (pastDeletion ? null : recipientUid) ||
        !(byGuest ? ["registered"] : ["registered", "checkedIn"])
          .includes(attendee.status) ||
        attendee.revenueOrderReference !== payment.providerOrderId ||
        attendee.revenueAmountMinor !== payment.amountPaise) {
      unavailable();
    }
    const identity = await new FirestoreSeatIdentityAuthority().resolve({
      db, tx, eventId, organizerId,
      subject: {kind: "importAttendee", attendeeId: receipt.attendeeId}});
    if (!identity || identity.key !== payment.canonicalSeatKey) unavailable();
    const seatTx = new FirestoreSeatTransaction(db, tx);
    const [ledger, reservation] = await Promise.all([
      seatTx.ledger(eventId), seatTx.reservation(eventId, identity.key),
    ]);
    assertCurrentReadySeatSnapshot({event, eventId, organizerId, identity,
      ledger, reservation, expectedActive: true});
    if (!ledger || !reservation || reservation.checkoutHold ||
        reservation.temporaryHold) unavailable();
    const participation = participationSnap.data();
    const participationActive = !!participation &&
      ["signedUp", "attended"].includes(participation.status);
    // A Consumer edge created by this admission shares its seat and money; an
    // independent Catch booking keeps the seat and owns its own cancellation.
    const bridgedBooking = participationActive &&
      isPublicPaymentBooking(participation?.paymentId, paymentId);
    const seatRetained = participationActive && !bridgedBooking;
    if (seatRetained && (participation?.eventId !== eventId ||
        participation?.uid !== recipientUid ||
        (participation?.organizerId) !==
          organizerId)) {
      unavailable();
    }
    const release = seatRetained ? null : await prepareSeatCommand({
      tx: seatTx, command: {eventId, subject: identity, operation: "release",
        requestId: `cancel_paid_${paymentId}`,
        expectedLedgerRevision: ledger.revision,
        expectedCapacityRevision: ledger.capacityRevision,
        expectedMigrationRevision: ledger.migrationRevision,
        expectedReservationRevision: reservation.revision, nowMillis},
      resolveIdentity: async () => identity});
    const rosterSlot = bridgedBooking && input.guest ?
      await readCatchBookingRoster({db, tx, eventId, uid: recipientUid,
        attendeeId: receipt.attendeeId}) : null;
    const bridgedCohort = bridgedBooking && input.guest ?
      await readBookingCohort({db, tx, eventId, uid: recipientUid,
        booking: participation}) : undefined;
    const now = Timestamp.fromMillis(nowMillis);
    if (bridgedBooking && (participation?.eventId !== eventId ||
        participation?.uid !== recipientUid ||
        (participation?.organizerId) !==
          organizerId)) {
      unavailable();
    }
    const bridgedCounts = bridgedBooking && input.guest ?
      catchBookingCancellation({db, tx, rosterSlot: rosterSlot!,
        participationRef: db
          .collection("eventBookings")
          .doc(eventParticipationId(eventId, recipientUid)),
        participation: participation!, event: event as EventDocument,
        eventId, uid: recipientUid, cohortAtSignup: bridgedCohort}) : {};
    if (release) {
      applySeatPlan(seatTx, release);
      // A multi-place booking returns every place it held at once.
      const bookedCount = ledger.occupied - reservationPlaces(reservation);
      updateEventBookingCounters(tx, eventRef, {bookedCount, ...bridgedCounts});
    }
    tx.update(attendeeRef, {status: "cancelled", cancelledAt: now,
      preCheckInStatus: null, updatedAt: now});
    tx.update(ref, {status: quote.refundAmountPaise > 0 ?
      "refundPending" : "cancelled", reservationReleased: true,
    cancellation: {reason: byGuest ? "guestCancelled" : "eventCancelled",
      requestedAtMillis: nowMillis,
      attendeeId: receipt.attendeeId, refundAmountPaise:
        quote.refundAmountPaise,
      seatRetained},
    updatedAt: now, lastErrorCode: null});
    return true;
  }).catch((error) => {
    if (error instanceof SeatAuthorityError ||
        error instanceof SeatIdentityAuthorityError) unavailable();
    throw error;
  });
}
