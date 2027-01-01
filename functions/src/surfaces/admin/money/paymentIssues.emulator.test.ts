import assert from "node:assert/strict";
import test, {after, before} from "node:test";
import {deleteApp, initializeApp, type App} from "firebase-admin/app";
import {getEmulatorFirestore} from
  "../../../platform/testing/emulatorFirestore";
import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {adminManagePaymentIssuesHandler, openIssues} from
  "./paymentIssues";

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

test("staff see what a deleted guest is owed, and send it once",
  {skip: !emulator}, async () => {
    const at = Timestamp.fromMillis;
    const deletedAt = at(now - 2 * 86_400_000);
    await db.doc("deletedUsers/guest-1").set({uid: "guest-1", deletedAt,
      status: "completed", updatedAt: deletedAt});
    await db.doc("events/event-1").set({name: "Harbour Run",
      organizerId: "organizer-1", status: "active", startTime: at(now),
      capacityLimit: 2, priceInPaise: 12_345, currency: "INR",
      eventPolicy: {version: 2,
        admission: {capacityLimit: 2, format: "open"},
        pricing: {basePriceInPaise: 12_345},
        cancellation: {policyId: "standard"},
        settlement: {hostPayoutTiming: "afterEventCompletion"}}});
    await db.doc("eventBookings/event-1_guest-1").set({eventId: "event-1",
      uid: "guest-1", status: "deleted", paymentId: "owed",
      cancelledAt: null});
    await db.doc("guestPayments/owed").set({purpose: "booking",
      userId: "guest-1", status: "completed", amount: 12_345, currency: "INR",
      paymentId: "owed", eventId: "event-1", userDeleted: true,
      userDeletedAt: deletedAt});
    const sent: string[] = [];
    const call = (data: Record<string, unknown>) =>
      adminManagePaymentIssuesHandler({
        auth: {uid: "operator", token: {adminOwner: true}},
        data: {view: "open", issueId: null, note: null, ...data},
      } as unknown as CallableRequest<unknown>, {db: () => db,
        now: () => now,
        reconcile: async () => assert.fail("no checkout to check"),
        recordRefund: async () => assert.fail("nothing to record"),
        sendPastDeletionRefund: async (_db, issue) => {
          sent.push(`${issue.targetId}:${issue.amountMinor}`);
          await db.doc("guestPayments/owed").update({cancellationRefund: {
            state: "pending", requestedAtMillis: now,
            nextAttemptAtMillis: now, targetAmountMinor: 12_345,
            confirmedAmountMinor: 0, lastErrorCode: null}});
          return "refundPending";
        }});
    const listed = (await call({action: "list"})).issues
      .find((issue) => issue.issueId === "payments:owed");
    assert.equal(listed?.title, "Account deleted, booking not refunded");
    assert.equal(listed?.amountMinor, 12_345);
    assert.equal(listed?.canSendRefund, true);
    assert.deepEqual(sent, []);

    const press = {action: "sendRefund", issueId: "payments:owed"};
    const answer = await call(press);
    assert.equal(answer.outcome?.result, "refunding");
    assert.equal(answer.issues.some((issue) =>
      issue.issueId === "payments:owed"), false);
    await assert.rejects(call(press), /no longer open/u);
    assert.deepEqual(sent, ["owed:12345"]);
    assert.equal((await db.collection("moneyIssueResolutions").get()).size, 1);
  });
