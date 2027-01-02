import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {FakeDocRef, FakeFirestore} from
  "../../../platform/testing/programFirestore";
import {
  adminManagePaymentIssuesHandler,
  billIssue,
  checkoutIssue,
  nativeIssue,
  overCapWithholdingIssue,
} from "./paymentIssues";
import {resolutionId} from "../../../domain/payments/issueResolutions";

const now = 10 * 86_400_000;
const at = (ms: number) => Timestamp.fromMillis(ms);

test("a capture the sweep has not admitted in 15 minutes is an issue", () => {
  const paid = {status: "captured", organizerId: "moonmoth", eventId: "ev",
    eventName: "Nightfall: Run + Rave", displayName: "Rhea Kapoor",
    amountPaise: 150_000, capturedAt: at(now - 20 * 60_000),
    admissionReceiptId: null, providerPaymentId: "pay_1", lastErrorCode: null};
  const issue = checkoutIssue("publicEvent", "pp_1", paid, now);
  assert.equal(issue?.kind, "payment");
  assert.equal(issue?.title, "₹1,500 paid, booking not confirmed");
  assert.equal(issue?.subtitle, "Rhea Kapoor · Nightfall: Run + Rave");
  assert.equal(issue?.canConfirmBooking, true);
  assert.equal(issue?.issueId, "publicEvent:pp_1");
  assert.equal(checkoutIssue("publicEvent", "pp_1",
    {...paid, capturedAt: at(now - 60_000)}, now), null);
  assert.equal(checkoutIssue("publicEvent", "pp_1",
    {...paid, admissionReceiptId: "r"}, now), null);
});

test("stale refunds and review records are issues; admitted ones are not",
  () => {
    const refund = checkoutIssue("offer", "op", {
      status: "refundPending", amountPaise: 50_000,
      updatedAt: at(now - 2 * 86_400_000)}, now);
    assert.equal(refund?.kind, "refund");
    assert.equal(refund?.canConfirmBooking, false);
    assert.equal(checkoutIssue("offer", "op", {
      status: "refundPending", updatedAt: at(now - 60_000)}, now), null);
    assert.equal(checkoutIssue("publicEvent", "p", {
      status: "reviewRequired", amountPaise: 100, updatedAt: at(1)}, now)?.kind,
    "review");
    assert.equal(checkoutIssue("publicEvent", "p", {
      status: "admitted"}, now), null);
  });

test("a refund the sweep keeps retrying still surfaces after a day", () => {
  // The sweep stamps updatedAt every attempt; the refund clock ignores it.
  const retried = {status: "refundPending", amountPaise: 50_000,
    updatedAt: at(now - 60_000), createdAt: at(now - 9 * 86_400_000),
    cancellation: {reason: "guestCancelled",
      requestedAtMillis: now - 2 * 86_400_000}};
  const issue = checkoutIssue("publicEvent", "pp_2", retried, now);
  assert.equal(issue?.kind, "refund");
  assert.equal(issue?.waitingSinceMillis, now - 2 * 86_400_000);
  // A cancellation asked an hour ago is not late, however old the payment.
  assert.equal(checkoutIssue("publicEvent", "pp_2", {...retried,
    cancellation: {requestedAtMillis: now - 3_600_000}}, now), null);
  // A capture that came after its place was released owes it from capture.
  const lateCapture = {status: "refundPending", updatedAt: at(now - 60_000),
    capturedAt: at(now - 2 * 86_400_000)};
  assert.equal(checkoutIssue("offer", "op_2", lateCapture, now)?.kind,
    "refund");
  assert.equal(checkoutIssue("offer", "op_2",
    {...lateCapture, capturedAt: at(now - 3_600_000)}, now), null);
});

test("a membership payment that never reached the membership is an issue",
  () => {
    const paid = {purpose: "membership", status: "captured", chargeId: null,
      organizerId: "lantern", planName: "Lantern Regulars", currency: "NPR",
      amountPaise: 90_000, capturedAt: at(now - 20 * 60_000),
      refundedAmountPaise: 0, providerPaymentId: "khalti_1"};
    const issue = checkoutIssue("membership", "mp_1", paid, now);
    assert.equal(issue?.issueId, "membership:mp_1");
    assert.equal(issue?.kind, "payment");
    assert.match(issue?.title ?? "", /900 paid, membership not updated$/u);
    assert.equal(issue?.subtitle, "A member · Lantern Regulars");
    assert.equal(issue?.canConfirmBooking, true);
    assert.equal(checkoutIssue("membership", "mp_1",
      {...paid, chargeId: "mp_1"}, now), null);
    // The provider refunded a period that was applied: staff look at it, but
    // there is no unapplied payment to record as refunded.
    const review = {...paid, status: "reviewRequired", updatedAt: at(1)};
    assert.equal(checkoutIssue("membership", "mp_1", review, now)
      ?.canRecordRefund, true);
    assert.equal(checkoutIssue("membership", "mp_1",
      {...review, chargeId: "mp_1"}, now)?.canRecordRefund, false);
  });

test("checking a membership payment applies the period and closes the issue",
  async () => {
    const store = new FakeFirestore({
      "guestPayments/mp_1": {purpose: "membership", status: "captured",
        chargeId: null, planName: "Lantern Regulars", currency: "NPR",
        amountPaise: 90_000, refundedAmountPaise: 0,
        providerPaymentId: "khalti_1", createdAt: at(now - 3_600_000),
        capturedAt: at(now - 1_800_000), updatedAt: at(now - 60_000)},
    });
    const db = Object.assign(store, {getAll: (...refs: FakeDocRef[]) =>
      Promise.all(refs.map(async (ref) => {
        const snap = await ref.get();
        return Object.assign(snap, {get: (field: string) =>
          (snap.data() as Record<string, unknown> | undefined)?.[field]});
      }))});
    const checked: string[] = [];
    const answer = await adminManagePaymentIssuesHandler({
      auth: {uid: "operator", token: {adminOwner: true}},
      data: {action: "confirmBooking", view: "open",
        issueId: "membership:mp_1", note: null},
    } as unknown as CallableRequest<unknown>, {
      db: () => db as unknown as FirebaseFirestore.Firestore,
      now: () => now,
      reconcile: async (_db, source, paymentId) => {
        checked.push(`${source}:${paymentId}`);
        return "applied";
      },
      recordRefund: async () => assert.fail("nothing to refund")});
    assert.deepEqual(checked, ["membership:mp_1"]);
    assert.deepEqual(answer.outcome, {issueId: "membership:mp_1",
      result: "applied", statusAfter: "applied"});
  });

test("native and bill issues", () => {
  assert.equal(nativeIssue("pay_9", {signUpFailed: true, amount: 30_000,
    status: "completed", eventId: "ev"}, now)?.kind, "payment");
  assert.equal(nativeIssue("pay_9", {status: "refundFailed"}, now)?.kind,
    "refund");
  assert.equal(nativeIssue("pay_9", {status: "completed"}, now), null);
  const bill = {status: "sent", dueAtMillis: now - 1, billId: "lantern_2026-10",
    organizerId: "lantern", organizerName: "Lantern Lane Social",
    month: "2026-10", totalMinor: 640_000, invoiceNumber: "2026-27/031"};
  const issue = billIssue(bill as never, now);
  assert.equal(issue?.subtitle, "2026-10 · ₹6,400 · 2026-27/031");
  assert.equal(billIssue({...bill, dueAtMillis: now + 1} as never, now), null);
  assert.match(resolutionId("publicEvent:pp_1"), /^[A-Za-z0-9_-]+$/u);
});

test("an app refund that is stuck ends with a person", () => {
  const refund = {state: "pending", requestedAtMillis: now - 60_000,
    targetAmountMinor: 30_000, confirmedAmountMinor: 0, lastErrorCode: null};
  const paid = {status: "completed", amount: 40_000, userDeleted: true};
  const issue = (change: object) => nativeIssue("pay_9", {...paid,
    cancellationRefund: {...refund, ...change}}, now);
  assert.equal(issue({}), null);
  assert.equal(issue({state: "complete", requestedAtMillis: 1}), null);
  const late = issue({requestedAtMillis: now - 86_400_000});
  assert.equal(late?.title, "Refund asked, not sent");
  assert.equal(late?.amountMinor, 30_000);
  // The provider said no, for example because the payment is too old.
  const refused = issue({state: "reviewRequired",
    lastErrorCode: "providerAuthorityMismatch"});
  assert.equal(refused?.title, "Refund failed");
  assert.notEqual(refused?.status, late?.status);
  assert.equal(refused?.lastErrorCode, "providerAuthorityMismatch");
});

test("a payment that keeps an account from being deleted is an issue", () => {
  const blocked = {deletionBlockedAtMillis: now - 5};
  const inApp = nativeIssue("pay_9", {...blocked, status: "completed"}, now);
  assert.equal(inApp?.kind, "review");
  assert.equal(inApp?.waitingSinceMillis, now - 5);
  assert.equal(nativeIssue("pay_9", {...blocked, status: "completed",
    userDeleted: true}, now), null);
  const website = checkoutIssue("publicEvent", "pp_1", {...blocked,
    status: "admitted", amountPaise: 100, refundedAmountPaise: 0,
    providerPaymentId: "pay_1"}, now);
  assert.equal(website?.title, inApp?.title);
  assert.equal(website?.canRecordRefund, false);
  assert.equal(checkoutIssue("publicEvent", "pp_1", {...blocked,
    status: "admitted", cancellation: {}}, now), null);
});

test("withholding over the cap is an issue until it is returned", () => {
  const bill = {billId: "lantern_2026-10", organizerId: "lantern",
    organizerName: "Lantern Lane Social", month: "2026-10",
    periodEndMillis: now - 5, commission: {withheldMinor: 1_200_000,
      overCapWithheldMinor: 200_000}};
  const issue = overCapWithholdingIssue(bill as never);
  assert.equal(issue?.issueId,
    "organizerBills:lantern_2026-10:overCapWithheld");
  assert.equal(issue?.amountMinor, 200_000);
  assert.equal(issue?.status, "creditOwed");
  assert.equal(issue?.subtitle,
    "2026-10 · return ₹2,000 to the organizer");
  assert.equal(overCapWithholdingIssue({...bill, commission: {
    withheldMinor: 400_000, overCapWithheldMinor: 0}} as never), null);
});

test("refund issues can send through the provider or be recorded as made " +
  "elsewhere", async () => {
  const day = 86_400_000;
  const waiting = {purpose: "publicEvent", amountPaise: 50_000,
    currency: "INR", refundedAmountPaise: 0, providerPaymentId: "pay_1",
    createdAt: at(now - 3 * day), capturedAt: at(now - 2 * day),
    updatedAt: at(now - 60_000)};
  const store = new FakeFirestore({
    "guestPayments/pp_due": {...waiting, status: "refundPending"},
    "guestPayments/pp_failed": {...waiting, status: "reviewRequired",
      lastErrorCode: "refundFailed"},
  });
  // Money reads resolutions with getAll and snapshot.get, which the fake
  // leaves to transactions.
  const db = Object.assign(store, {getAll: (...refs: FakeDocRef[]) =>
    Promise.all(refs.map(async (ref) => {
      const snap = await ref.get();
      return Object.assign(snap, {get: (field: string) =>
        (snap.data() as Record<string, unknown> | undefined)?.[field]});
    }))});
  const sent: string[] = [];
  const recorded: string[] = [];
  const call = (data: Record<string, unknown>) =>
    adminManagePaymentIssuesHandler({auth: {uid: "operator",
      token: {adminOwner: true}}, data: {action: "list", view: "open",
      issueId: null, note: null, ...data}} as
      unknown as CallableRequest<unknown>, {
      db: () => db as unknown as FirebaseFirestore.Firestore,
      now: () => now,
      reconcile: async (_db, _source, paymentId) => {
        sent.push(paymentId);
        return "refunded";
      },
      recordRefund: async (_db, _source, paymentId, byUid) => {
        recorded.push(`${paymentId}:${byUid}`);
        return "refunded";
      }});
  const listed = await call({});
  const due = listed.issues.find((issue) => issue.targetId === "pp_due");
  const failed = listed.issues.find((issue) => issue.targetId === "pp_failed");
  assert.deepEqual([due?.canSendRefund, due?.canRecordRefund], [true, true]);
  assert.deepEqual([failed?.canSendRefund, failed?.canRecordRefund],
    [false, true]);
  assert.equal(failed?.title, "₹500 payment needs a look");
  assert.equal(failed?.currency, "INR");

  await assert.rejects(call({action: "sendRefund",
    issueId: "publicEvent:pp_failed"}), /refund that is due/u);
  await assert.rejects(call({action: "recordRefund",
    issueId: "publicEvent:pp_failed", note: " "}), /how the organizer/u);
  assert.deepEqual([sent, recorded], [[], []]);

  const afterSend = await call({action: "sendRefund",
    issueId: "publicEvent:pp_due"});
  assert.deepEqual(afterSend.outcome, {issueId: "publicEvent:pp_due",
    result: "refunded", statusAfter: "refunded"});
  const afterRecord = await call({action: "recordRefund",
    issueId: "publicEvent:pp_failed", note: "Bank transfer, ref 4471"});
  assert.equal(afterRecord.outcome?.result, "refunded");
  assert.deepEqual([sent, recorded], [["pp_due"], ["pp_failed:operator"]]);
  assert.equal(afterRecord.issues.length, 0);
  const resolved = await call({view: "resolved"});
  assert.deepEqual(resolved.issues.map((issue) =>
    issue.resolution?.action).sort(), ["recordedRefund", "sentRefund"]);
});
