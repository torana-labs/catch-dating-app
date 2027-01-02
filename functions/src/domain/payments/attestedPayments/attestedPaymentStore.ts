import {Timestamp} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import {GUEST_PAYMENTS} from "../guestPayments";
import {
  type AttestedDecisionInput, type AttestedPayment,
  attestedSubjectPaymentId, decideAttestedPayment, parseAttestedPayment,
} from "./attestedPayment";

/**
 * Reads and writes host-attested payments in guestPayments. Every read and
 * write is checked against the generated contract validator, and the id is
 * the deterministic one, so creating twice is creating once.
 *
 * Firestore needs every read in a transaction before its first write: a
 * caller reads with readAttestedPaymentIn, decides with the pure resolve
 * functions, and writes last with writeAttestedPaymentIn.
 */

function unreadable(paymentId: string): never {
  throw new HttpsError("failed-precondition",
    `Payment record ${paymentId} is not a host-attested payment.`);
}

const paymentRef = (db: FirebaseFirestore.Firestore, paymentId: string) =>
  db.collection(GUEST_PAYMENTS).doc(paymentId);

/**
 * The record inside a transaction, or null when there is none. A document
 * under the id that is not an attested record is refused.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {FirebaseFirestore.Transaction} tx The transaction.
 * @param {string} paymentId The record's id.
 * @return {Promise<AttestedPayment|null>} The record.
 */
export async function readAttestedPaymentIn(db: FirebaseFirestore.Firestore,
  tx: FirebaseFirestore.Transaction, paymentId: string):
  Promise<AttestedPayment | null> {
  const snapshot = await tx.get(paymentRef(db, paymentId));
  if (!snapshot.exists) return null;
  return parseAttestedPayment(snapshot.data(), paymentId) ??
    unreadable(paymentId);
}

/**
 * Whether a new pending record is created, given what its id already holds:
 * created when nothing is stored, else the stored one unchanged. A stored
 * record for a different offer, generation or organizer is refused.
 * @param {AttestedPayment|null} stored What the id holds, as read.
 * @param {string} paymentId The record's deterministic id.
 * @param {AttestedPayment} payment The new pending record.
 * @return {object} Whether it is created, and the record to keep.
 */
export function resolveAttestedPaymentCreate(stored: AttestedPayment | null,
  paymentId: string, payment: AttestedPayment):
  {created: boolean; payment: AttestedPayment} {
  if (parseAttestedPayment(payment, paymentId) === null ||
      payment.status !== "pending") {
    unreadable(paymentId);
  }
  if (stored === null) return {created: true, payment};
  if (stored.organizerId !== payment.organizerId ||
      attestedSubjectPaymentId(stored.for) !==
        attestedSubjectPaymentId(payment.for)) {
    throw new HttpsError("failed-precondition",
      "This payment record belongs to another offer.");
  }
  return {created: false, payment: stored};
}

/**
 * The organizer's decision on a stored record. A record of another
 * organizer, or none, reads as missing; one already decided is refused.
 * @param {AttestedPayment|null} stored The record, as read.
 * @param {string} organizerId The deciding organizer.
 * @param {AttestedDecisionInput} decision The decision.
 * @param {Timestamp} now The write time.
 * @return {AttestedPayment} The decided record.
 */
export function resolveAttestedPaymentDecision(
  stored: AttestedPayment | null, organizerId: string,
  decision: AttestedDecisionInput, now: Timestamp): AttestedPayment {
  if (stored === null || stored.organizerId !== organizerId) {
    throw new HttpsError("not-found",
      "We couldn't find that payment. It may have been removed.");
  }
  return decideAttestedPayment(stored, decision, now);
}

/**
 * Writes a record inside a transaction, after every read: creates it when
 * the id held nothing when read, else replaces the stored one.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {FirebaseFirestore.Transaction} tx The transaction.
 * @param {string} paymentId The record's id.
 * @param {AttestedPayment} payment The record, checked by the resolvers.
 * @param {boolean} existed Whether the id held a record when read.
 */
export function writeAttestedPaymentIn(db: FirebaseFirestore.Firestore,
  tx: FirebaseFirestore.Transaction, paymentId: string,
  payment: AttestedPayment, existed: boolean): void {
  if (parseAttestedPayment(payment, paymentId) === null) {
    unreadable(paymentId);
  }
  const ref = paymentRef(db, paymentId);
  if (existed) {
    tx.set(ref, payment);
  } else {
    tx.create(ref, payment);
  }
}
