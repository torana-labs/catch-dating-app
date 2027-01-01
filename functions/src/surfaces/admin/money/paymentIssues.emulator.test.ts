import assert from "node:assert/strict";
import test, {after, before} from "node:test";
import {deleteApp, initializeApp, type App} from "firebase-admin/app";
import {getEmulatorFirestore} from
  "../../../platform/testing/emulatorFirestore";
import {openIssues} from "./paymentIssues";

const emulator = process.env.FIRESTORE_EMULATOR_HOST;
const projectId = "demo-catch-payment-issues";
const now = 10 * 86_400_000;
let app: App;
let db: FirebaseFirestore.Firestore;

before(async () => {
  if (!emulator) return;
  await fetch(`http://${emulator}/emulator/v1/projects/${projectId}` +
    "/databases/(default)/documents", {method: "DELETE"});
  app = initializeApp({projectId}, `payment-issues-${Date.now()}`);
  db = getEmulatorFirestore(app);
});
after(async () => {
  if (app) await deleteApp(app);
});

test("Admin finds stuck refunds and payments that block a deletion",
  {skip: !emulator}, async () => {
    const booking = {purpose: "booking", status: "completed", amount: 100,
      currency: "INR", eventId: "event-1"};
    const refund = {state: "pending", requestedAtMillis: now - 3 * 86_400_000,
      nextAttemptAtMillis: now, targetAmountMinor: 100,
      confirmedAmountMinor: 0, lastErrorCode: null};
    const payments = {
      fresh: {...booking, cancellationRefund: {...refund,
        requestedAtMillis: now - 60_000}},
      late: {...booking, userDeleted: true, cancellationRefund: refund},
      refused: {...booking, userDeleted: true, cancellationRefund: {...refund,
        state: "reviewRequired",
        lastErrorCode: "providerAuthorityMismatch"}},
      paid: {...booking, cancellationRefund: {...refund, state: "complete"}},
      blocked: {...booking, deletionBlockedAtMillis: now - 5},
      website: {purpose: "publicEvent", status: "admitted", amountPaise: 100,
        organizerId: "organizer-1", deletionBlockedAtMillis: now - 4},
      untouched: booking,
    };
    for (const [id, payment] of Object.entries(payments)) {
      await db.doc(`guestPayments/${id}`).set(payment);
    }
    const issues = await openIssues(db, now);
    assert.deepEqual(issues.map(({issueId, kind}) => [issueId, kind]).sort(),
      [["payments:blocked", "review"], ["payments:late", "refund"],
        ["payments:refused", "refund"], ["publicEvent:website", "review"]]);
  });
