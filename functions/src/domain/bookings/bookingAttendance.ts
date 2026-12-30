/**
 * Bookings-owned attendance for Catch bookings. Callers that confirm a guest
 * arrived (a signed venue session, a First Hello mission) decide whether the
 * guest may check in; this module owns what checking in writes: the booking's
 * attended status, its roster row and the event's checked-in counter.
 */

import {docIfAny} from "../../platform/callables/validation";
import * as admin from "firebase-admin";
import type {EventBookingDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {eventParticipationPatch} from "../../platform/access/relationshipDocuments";
import {
  loadVerifiedRosterPhone,
  participationAfterPatch,
  readCatchBookingRoster,
  writeCatchBookingRoster,
} from "./catchBookingRoster";
import {updateEventBookingCounters} from "../events/eventDocumentWrites";
import {readRecordIfAny} from
  "../../platform/records/checkedReads";
import {validateEventBookingDocument} from
  "../../platform/generated/validators/eventBookingDocument";

/** A booking that moved with its guest's place on the list. */
export interface MovedBooking {
  uid: string;
  attended: boolean;
  inviteLinkId: string | null;
}

/**
 * Keeps a guest's Catch booking in step when their place on the guest list is
 * checked in, or a check-in is undone. Everything the guest does during and
 * after an event asks the booking, so a door that marks only the list leaves
 * them outside. Call after every transaction read; the caller owns the list
 * and the event's counter.
 * @param {object} params The booking as read in this transaction (null for a
 *   guest without one), whether the guest is now here, and the time.
 * @return {MovedBooking | null} The booking, if it changed.
 */
export function setBookingArrival(params: {
  tx: FirebaseFirestore.Transaction;
  bookingSnap: FirebaseFirestore.DocumentSnapshot | null;
  arrived: boolean;
  now: FirebaseFirestore.Timestamp | FirebaseFirestore.FieldValue;
}): MovedBooking | null {
  const {tx, bookingSnap, arrived, now} = params;
  const booking = readRecordIfAny(bookingSnap,
    validateEventBookingDocument);
  if (!bookingSnap || !booking ||
      booking.status !== (arrived ? "signedUp" : "attended")) return null;
  tx.update(bookingSnap.ref, {
    status: arrived ? "attended" : "signedUp",
    attendedAt: arrived ? now : null,
    updatedAt: now,
  });
  return {uid: booking.uid, attended: arrived,
    inviteLinkId: booking.inviteLinkId ?? null};
}

/** Reads done; `apply` stages the attendance writes in the same transaction. */
export interface PreparedBookingAttendance {
  /**
   * Marks the booking attended, writes its roster row and adds one to the
   * event's checked-in counter. Call after every transaction read, only for a
   * stored booking the caller has checked is signed up and not yet attended.
   * @param {object} params The booking as read in this transaction and the
   *   event's organizer.
   */
  apply(params: {
    bookingSnap: FirebaseFirestore.DocumentSnapshot;
    organizerId: string;
  }): void;
}

/**
 * Reads the account's roster slot so a later `apply` can mark the booking
 * attended. Runs inside the caller's transaction; opens none of its own.
 * @param {object} params Transaction, event and Catch account.
 * @return {Promise<PreparedBookingAttendance>} The staged attendance write.
 */
export async function prepareMarkBookingAttended(params: {
  db: FirebaseFirestore.Firestore;
  tx: FirebaseFirestore.Transaction;
  eventId: string;
  uid: string;
  /** Test seam for the verified Auth phone lookup. */
  verifiedPhone?: () => Promise<string | null>;
}): Promise<PreparedBookingAttendance> {
  const {db, tx, eventId, uid} = params;
  const slot = await readCatchBookingRoster({db, tx, eventId, uid,
    verifiedPhone: params.verifiedPhone ??
      (() => loadVerifiedRosterPhone(uid))});
  return {
    apply: ({bookingSnap, organizerId}) => {
      const booking = docIfAny<Partial<EventBookingDocument>>(bookingSnap);
      // Someone the host already checked in was counted then.
      if (slot.existing?.status !== "checkedIn") {
        updateEventBookingCounters(tx, db.collection("events").doc(eventId), {
          checkedInCount: admin.firestore.FieldValue.increment(1),
        });
      }
      const attendance = eventParticipationPatch({
        exists: bookingSnap.exists,
        eventId,
        organizerId,
        uid,
        status: "attended",
        genderAtSignup: booking?.genderAtSignup ?? undefined,
        paymentId: booking?.paymentId ?? undefined,
      });
      tx.set(slot.bookingRef, attendance, {merge: true});
      writeCatchBookingRoster({db, tx, slot,
        booking: participationAfterPatch(bookingSnap.data(), attendance),
        now: admin.firestore.Timestamp.now()});
    },
  };
}
