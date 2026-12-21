import {strict as assert} from "node:assert";
import {test} from "node:test";
import {pendingRefund, type CheckoutLedgerState} from "./checkoutProcessor";

const payment = {amountPaise: 25000, providerRefundId: null} as
  unknown as CheckoutLedgerState;

test("a first refund is a full, pending refund under its frozen key", () => {
  assert.deepEqual(pendingRefund(payment, "form_refund_fp_1", 7), [{
    amountMinor: 25000, idempotencyKey: "form_refund_fp_1",
    providerRefundId: null, state: "pending", reason: "unfulfilled",
    startedAtMillis: 7, settledAtMillis: null}]);
  const cancelled = {...payment, cancellation: {refundAmountPaise: 25000}};
  assert.equal(pendingRefund(cancelled, "form_refund_fp_1", 7)[0].reason,
    "cancellation");
});

test("a retry keeps the recorded refund instead of adding another", () => {
  const refunds = pendingRefund(payment, "form_refund_fp_1", 7);
  assert.equal(pendingRefund({...payment, refunds}, "form_refund_fp_1", 9),
    refunds);
});

test("a record from before refunds[] carries its provider refund over", () => {
  const legacy = {...payment, providerRefundId: "rfnd_older1"};
  assert.equal(pendingRefund(legacy, "form_refund_fp_1", 7)[0]
    .providerRefundId, "rfnd_older1");
});
