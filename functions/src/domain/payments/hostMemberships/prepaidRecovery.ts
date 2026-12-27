import * as admin from "firebase-admin";
import * as logger from "firebase-functions/logger";
import {onSchedule} from "firebase-functions/v2/scheduler";
import {
  MEMBERSHIP_PAYMENT_COLLECTION,
  appliedRecheckMillis,
  expireMembershipPayment,
  parseMembershipPayment,
  type MembershipPayment,
} from "./prepaidPayment";
import {
  prepaidPaymentExecutionFor,
  type PrepaidPaymentProcessor,
} from "./prepaidRuntime";

const minuteMillis = 60 * 1000;
const dayMillis = 24 * 60 * minuteMillis;
/** How often an unsettled payment is looked up again. */
const pendingRecheckMillis = 5 * minuteMillis;
/** An unpaid payment is watched this long for a late capture. */
const unpaidWatchMillis = dayMillis;
/** An applied payment is watched this long for a provider-side refund. */
const appliedWatchMillis = 45 * dayMillis;
const pageSize = 40;

/**
 * When recovery should look at a payment next, or null when nothing about
 * it can change without a person: refunded, in review, an unpaid checkout
 * past its watch, or an applied period past its refund watch.
 * @param {MembershipPayment} payment The payment after this pass.
 * @param {number} nowMillis Now.
 * @return {number | null} The next due time.
 */
export function nextRecoveryDueAtMillis(payment: MembershipPayment,
  nowMillis: number): number | null {
  switch (payment.status) {
  case "refunded":
  case "reviewRequired":
    return null;
  case "applied": {
    const capturedAt = payment.capturedAt?.toMillis() ?? nowMillis;
    return nowMillis < capturedAt + appliedWatchMillis ?
      nowMillis + appliedRecheckMillis : null;
  }
  case "expired":
  case "failed":
    return payment.capturedAt === null &&
      nowMillis >= payment.createdAt.toMillis() + unpaidWatchMillis ? null :
      nowMillis + pendingRecheckMillis;
  default:
    return nowMillis + pendingRecheckMillis;
  }
}

export interface PrepaidRecoveryOperations {
  execution: (input: {db: FirebaseFirestore.Firestore; paymentId: string}) =>
    Promise<Pick<PrepaidPaymentProcessor, "reconcile">>;
  expire: typeof expireMembershipPayment;
  clock: () => number;
}

const defaultOperations: PrepaidRecoveryOperations = {
  execution: (input) => prepaidPaymentExecutionFor(input),
  expire: expireMembershipPayment,
  clock: Date.now,
};

/**
 * One bounded pass over due membership payments, earliest due first: a
 * pending payment is looked up with its provider, then applied or refunded by
 * the shared processor; an expired hold is released even when the provider
 * cannot be reached. Every visited payment is rescheduled, a failure too, so
 * a broken record moves behind other work instead of holding the page.
 *
 * The queue is one single-field range on recoveryDueAtMillis, ordered by that
 * field, with no other filter: only membership payments carry the field, and
 * a single-field index serves it, so no composite index is needed.
 * @param {object} input Firestore and now.
 * @param {PrepaidRecoveryOperations} ops The processor and clock.
 * @return {Promise<object>} Counts for the log.
 */
export async function reconcilePrepaidMembershipPayments(input: {
  db: FirebaseFirestore.Firestore; nowMillis: number;
}, ops: PrepaidRecoveryOperations = defaultOperations) {
  const {db, nowMillis} = input;
  const deadline = ops.clock() + 8 * minuteMillis;
  const due = await db.collection(MEMBERSHIP_PAYMENT_COLLECTION)
    .where("recoveryDueAtMillis", "<=", nowMillis)
    .orderBy("recoveryDueAtMillis")
    .limit(pageSize)
    .get();
  let cursor = 0;
  let processed = 0;
  let failed = 0;
  await Promise.all(Array.from({length: Math.min(4, due.docs.length)},
    async () => {
      while (cursor < due.docs.length && ops.clock() < deadline) {
        const job = due.docs[cursor++];
        let succeeded = true;
        try {
          await ops.expire({db, paymentId: job.id, nowMillis});
        } catch {
          succeeded = false;
        }
        try {
          if (job.data()?.status !== "reviewRequired") {
            await (await ops.execution({db, paymentId: job.id})).reconcile();
          }
        } catch {
          succeeded = false;
        }
        try {
          await reschedule(db, job.ref, nowMillis);
        } catch {
          succeeded = false;
        }
        if (succeeded) processed++;
        else failed++;
      }
    }));
  return {processed, failed, deferred: due.docs.length - cursor};
}

async function reschedule(db: FirebaseFirestore.Firestore,
  ref: FirebaseFirestore.DocumentReference, nowMillis: number):
  Promise<void> {
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    let next: number | null;
    try {
      next = nextRecoveryDueAtMillis(parseMembershipPayment(snap.data(),
        ref.id), nowMillis);
    } catch {
      // A record that no longer parses is retried later, not dropped.
      next = nowMillis + pendingRecheckMillis;
    }
    if (snap.exists) tx.update(ref, {recoveryDueAtMillis: next});
  });
}

export const reconcileHostMembershipPrepaidPayments = onSchedule({
  schedule: "every 5 minutes",
  timeZone: "Asia/Kathmandu",
  timeoutSeconds: 540,
  maxInstances: 1,
}, async () => {
  try {
    const summary = await reconcilePrepaidMembershipPayments({
      db: admin.firestore(), nowMillis: Date.now()});
    if (summary.processed || summary.failed || summary.deferred) {
      logger.info("Prepaid membership payment reconciliation", summary);
    }
  } catch (error) {
    logger.error("Prepaid membership payment reconciliation failed", {
      code: (error as {code?: unknown}).code,
      message: error instanceof Error ? error.message : String(error),
    });
    throw new Error("Prepaid membership payment recovery is unavailable.");
  }
});
