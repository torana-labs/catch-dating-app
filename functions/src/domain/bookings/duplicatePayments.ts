import {FieldValue, Timestamp} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import type {PaymentDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {eventParticipationId} from
  "../../platform/access/relationshipDocuments";
import {bookingPaymentRef, bookingPayments} from "../payments/bookingPayments";

type Db = FirebaseFirestore.Firestore;

/** A payment of a booking paid for more than once. */
export interface DuplicatePayment {
  /** The one the booking stands on; staff give back another. */
  ownsBooking: boolean;
  /** Every payment of the booking that still counts as paid. */
  paid: FirebaseFirestore.QueryDocumentSnapshot[];
}

/**
 * How an in-app payment stands among the payments of the same booking, or
 * null when it is the only one. A booking with more than one payment can't be
 * cancelled, so an account with one can't be deleted either.
 * @param {Db} db Firestore.
 * @param {string} paymentId The payment.
 * @param {Pick<PaymentDocument, "userId" | "eventId">} payment Its booking.
 * @param {FirebaseFirestore.Transaction=} tx The transaction that reads.
 * @return {Promise<DuplicatePayment|null>} Its place among them.
 */
export async function duplicatePayment(db: Db, paymentId: string,
  payment: Pick<PaymentDocument, "userId" | "eventId">,
  tx?: FirebaseFirestore.Transaction): Promise<DuplicatePayment | null> {
  const {userId, eventId} = payment;
  if (!userId || !eventId) return null;
  const payments = bookingPayments(db).where("userId", "==", userId)
    .where("eventId", "==", eventId).where("status", "==", "completed");
  const bookingRef = db.collection("eventBookings")
    .doc(eventParticipationId(eventId, userId));
  const [paid, booking] = await Promise.all(tx ?
    [tx.get(payments), tx.get(bookingRef)] :
    [payments.get(), bookingRef.get()]);
  if (paid.size < 2 || !paid.docs.some((doc) => doc.id === paymentId)) {
    return null;
  }
  return {ownsBooking: booking.data()?.paymentId === paymentId,
    paid: paid.docs};
}

/**
 * Records that the extra payment of a booking paid for twice was given back
 * at the provider. It moves no money. With one payment left, the booking can
 * be cancelled again, so the payment that remains no longer waits for staff.
 * @param {Db} db Firestore.
 * @param {string} paymentId The payment that was given back.
 * @param {number} nowMillis Now.
 * @return {Promise<string>} The payment's status afterwards.
 */
export async function recordDuplicatePaymentRefund(db: Db, paymentId: string,
  nowMillis: number): Promise<string> {
  const ref = bookingPaymentRef(db, paymentId);
  await db.runTransaction(async (tx) => {
    const payment = (await tx.get(ref)).data() as PaymentDocument | undefined;
    const duplicate = payment?.purpose === "booking" &&
      payment.status === "completed" && !payment.cancellationRefund &&
      await duplicatePayment(db, paymentId, payment, tx);
    if (!duplicate || duplicate.ownsBooking) {
      throw new HttpsError("failed-precondition",
        "This payment has changed. Reload Money before you record it.");
    }
    tx.update(ref, {status: "refunded",
      updatedAt: Timestamp.fromMillis(nowMillis)});
    const left = duplicate.paid.filter((doc) => doc.id !== paymentId);
    if (left.length === 1 && left[0].get("deletionBlockedAtMillis")) {
      tx.update(left[0].ref, {deletionBlockedAtMillis: FieldValue.delete()});
    }
  });
  return "refunded";
}
