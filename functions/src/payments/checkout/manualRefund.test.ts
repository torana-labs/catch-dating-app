import assert from "node:assert/strict";
import test from "node:test";
import type {CallableRequest} from "firebase-functions/v2/https";
import {managePublicEventCheckoutHandler as handle} from
  "../../events/publicRegistration/callables";
import {processorFixture} from
  "../../events/publicRegistration/processorTestFixture";
import {uid, phone, eventId, now} from
  "../../events/publicRegistration/testFixture";
import {CHECKOUT_HOLD_MILLIS} from "../../domain/payments/checkoutHold";
import {PUBLIC_PAYMENT_COLLECTION} from
  "../../domain/payments/publicEventPayments";

const request = (data: unknown) => ({data,
  auth: {uid, token: {phone_number: phone}}}) as CallableRequest<unknown>;

// A provider with no refund API; eSewa's adapter is not built yet.
async function owedOnManualProvider() {
  const h = await processorFixture({refund: "manual"});
  const quoted = await handle(request({action: "quote", eventId}), h.deps);
  const first = await handle(request({action: "prepare", eventId,
    requestId: "public_checkout_1", displayName: "Ada Guest",
    reviewedQuote: quoted.quote, inviteToken: null}), h.deps);
  const paymentId = first.payment!.paymentId;
  const status = request({action: "status", paymentId, callback: null});
  // The capture arrives after the hold, so the guest is owed a refund.
  h.advance(now + 20 + CHECKOUT_HOLD_MILLIS);
  h.observe();
  return {...h, paymentId, status,
    path: `${PUBLIC_PAYMENT_COLLECTION}/${paymentId}`};
}

test("a refund owed on a provider with no refund API is never sent to it " +
  "and waits for the organizer", async () => {
  const h = await owedOnManualProvider();
  await handle(h.status, h.deps);
  // Checking again changes nothing: the refund is the organizer's to make.
  await handle(h.status, h.deps);
  const stored = h.store.get(h.path)!;
  assert.equal(stored.status, "refundPending");
  assert.deepEqual(stored.refunds, []);
  assert.equal(stored.refundedAmountPaise, 0);
  assert.equal(stored.leaseUntil, null);
  assert.equal(h.calls.refunds.length, 0);
});

test("the organizer's owner confirming the refund marks it refunded",
  async () => {
    const h = await owedOnManualProvider();
    await handle(h.status, h.deps);
    const execution = await h.execution({paymentId: h.paymentId});
    // No pending entry stands in the way of recording it.
    const after = await execution.recordOutsideRefund("owner_riverside");
    assert.equal(after.status, "refunded");
    assert.equal(after.refundedAmountPaise, after.amountPaise);
    assert.deepEqual(after.refunds.map((entry) => [entry.amountMinor,
      entry.state, entry.providerRefundId, entry.recordedByUid]), [
      [after.amountPaise, "processed", null, "owner_riverside"]]);
    assert.equal(after.refunds[0].idempotencyKey,
      `public_refund_${h.paymentId}:outside`);
    assert.equal(h.calls.refunds.length, 0);
    // A later check leaves the refunded payment alone and still asks the
    // provider for nothing.
    await handle(h.status, h.deps);
    assert.equal(h.store.get(h.path)!.status, "refunded");
    assert.equal(h.calls.refunds.length, 0);
    await assert.rejects(execution.recordOutsideRefund("owner_riverside"),
      /not waiting for a refund/u);
  });
