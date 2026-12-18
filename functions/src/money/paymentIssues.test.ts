import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {
  billIssue,
  checkoutIssue,
  nativeIssue,
  overCapWithholdingIssue,
  resolutionId,
} from "./paymentIssues";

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

test("native and bill issues", () => {
  assert.equal(nativeIssue("pay_9", {signUpFailed: true, amount: 30_000,
    status: "completed", eventId: "ev"})?.kind, "payment");
  assert.equal(nativeIssue("pay_9", {status: "refundFailed"})?.kind,
    "refund");
  assert.equal(nativeIssue("pay_9", {status: "completed"}), null);
  const bill = {status: "sent", dueAtMillis: now - 1, billId: "lantern_2026-10",
    organizerId: "lantern", organizerName: "Lantern Lane Social",
    month: "2026-10", totalMinor: 640_000, invoiceNumber: "2026-27/031"};
  const issue = billIssue(bill as never, now);
  assert.equal(issue?.subtitle, "2026-10 · ₹6,400 · 2026-27/031");
  assert.equal(billIssue({...bill, dueAtMillis: now + 1} as never, now), null);
  assert.match(resolutionId("publicEvent:pp_1"), /^[A-Za-z0-9_-]+$/u);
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
