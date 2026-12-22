import {Timestamp} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import {GUEST_PAYMENTS} from "../guestPayments";
import {
  type AttestedDecisionInput, type AttestedPayment, decideAttestedPayment,
  parseAttestedPayment,
} from "./attestedPayment";

/**
 * Reads and writes host-attested payments in guestPayments. Every read and
 * write is checked against the generated contract validator, and the id is
 * the deterministic one, so creating twice is creating once.
 */

function unreadable(paymentId: string): never {
  throw new HttpsError("failed-precondition",
    `Payment record ${paymentId} is not a host-attested payment.`);
}

const paymentRef = (db: FirebaseFirestore.Firestore, paymentId: string) =>
  db.collection(GUEST_PAYMENTS).doc(paymentId);

/**
 * Creates the record unless its id already holds one; then returns the
 * stored one unchanged. A stored record for a different offer, generation
 * or organizer under the same id is refused.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {string} paymentId The record's deterministic id.
 * @param {AttestedPayment} payment The new pending record.
 * @return {Promise<object>} Whether it was created, and the stored record.
 */
export async function createAttestedPaymentIfAbsent(
  db: FirebaseFirestore.Firestore, paymentId: string,
  payment: AttestedPayment):
  Promise<{created: boolean; payment: AttestedPayment}> {
  if (parseAttestedPayment(payment, paymentId) === null ||
      payment.status !== "pending") {
    unreadable(paymentId);
  }
  const ref = paymentRef(db, paymentId);
  return db.runTransaction(async (tx) => {
    const snapshot = await tx.get(ref);
    if (!snapshot.exists) {
      tx.create(ref, payment);
      return {created: true, payment};
    }
    const stored = parseAttestedPayment(snapshot.data(), paymentId);
    if (stored === null) unreadable(paymentId);
    if (stored.organizerId !== payment.organizerId ||
        stored.for.offerId !== payment.for.offerId ||
        stored.for.generation !== payment.for.generation) {
      throw new HttpsError("failed-precondition",
        "This payment record belongs to another offer.");
    }
    return {created: false, payment: stored};
  });
}

/**
 * The record, or null when there is none.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {string} paymentId The record's id.
 * @return {Promise<AttestedPayment|null>} The record.
 */
export async function readAttestedPayment(db: FirebaseFirestore.Firestore,
  paymentId: string): Promise<AttestedPayment | null> {
  const snapshot = await paymentRef(db, paymentId).get();
  if (!snapshot.exists) return null;
  return parseAttestedPayment(snapshot.data(), paymentId) ??
    unreadable(paymentId);
}

/**
 * The organizer's decision on a pending record, in one transaction: marks
 * it received (attested) or rejected. A record of another organizer reads
 * as missing; one already decided is refused.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {string} organizerId The deciding organizer.
 * @param {string} paymentId The record's id.
 * @param {AttestedDecisionInput} decision The decision.
 * @param {Timestamp} now The write time.
 * @return {Promise<AttestedPayment>} The decided record.
 */
export async function decideStoredAttestedPayment(
  db: FirebaseFirestore.Firestore, organizerId: string, paymentId: string,
  decision: AttestedDecisionInput, now: Timestamp = Timestamp.now()):
  Promise<AttestedPayment> {
  const ref = paymentRef(db, paymentId);
  return db.runTransaction(async (tx) => {
    const snapshot = await tx.get(ref);
    const stored = snapshot.exists ?
      parseAttestedPayment(snapshot.data(), paymentId) ??
        unreadable(paymentId) : null;
    if (stored === null || stored.organizerId !== organizerId) {
      throw new HttpsError("not-found", "Payment record not found.");
    }
    const decided = decideAttestedPayment(stored, decision, now);
    tx.set(ref, decided);
    return decided;
  });
}
