import type {
  OrganizerEventOfferPaymentDocument,
  OrganizerFormPaymentDocument,
} from "../../shared/generated/firestoreAdminTypes";
import {GUEST_PAYMENTS} from "../../payments/guestPayments";

/**
 * Payments-owned writes to the shared guestPayments ledger for the paid form
 * and event offer checkouts. Each checkout decides the step; this module owns
 * the fields a step sets, on the caller's transaction.
 */
type Db = FirebaseFirestore.Firestore;
type Tx = FirebaseFirestore.Transaction;

const paymentRef = (db: Db, paymentId: string) =>
  db.collection(GUEST_PAYMENTS).doc(paymentId);

/** Stages a new checkout's ledger row. */
export function stageNewGuestPayment(tx: Tx, db: Db, paymentId: string,
  payment: OrganizerFormPaymentDocument | OrganizerEventOfferPaymentDocument
): void {
  tx.create(paymentRef(db, paymentId), payment);
}

/** A captured form payment that cannot become a response is refunded. */
export function stageFormPaymentRefundDue(tx: Tx, db: Db, paymentId: string,
  params: {now: FirebaseFirestore.Timestamp; lastErrorCode: string}): void {
  tx.update(paymentRef(db, paymentId), {status: "refundPending",
    updatedAt: params.now, lastErrorCode: params.lastErrorCode});
}

/** A captured form payment became the submitted response. */
export function stageFormPaymentSubmitted(tx: Tx, db: Db, paymentId: string,
  params: {now: FirebaseFirestore.Timestamp; responseId: string}): void {
  tx.update(paymentRef(db, paymentId), {status: "submitted",
    responseId: params.responseId, reservationReleased: true,
    submittedAt: params.now, updatedAt: params.now, lastErrorCode: null});
}

/** An expired form checkout gives its slot back. */
export function stageFormPaymentReservationReleased(tx: Tx, db: Db,
  paymentId: string, params: {now: FirebaseFirestore.Timestamp;
    status: OrganizerFormPaymentDocument["status"]}): void {
  tx.update(paymentRef(db, paymentId), {status: params.status,
    reservationReleased: true, updatedAt: params.now});
}
