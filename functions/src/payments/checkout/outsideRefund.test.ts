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

async function paid() {
  const h = await processorFixture();
  const quoted = await handle(request({action: "quote", eventId}), h.deps);
  const first = await handle(request({action: "prepare", eventId,
    requestId: "public_checkout_1", displayName: "Ada Guest",
    reviewedQuote: quoted.quote, inviteToken: null}), h.deps);
  const paymentId = first.payment!.paymentId;
  const status = request({action: "status", paymentId, callback: null});
  return {...h, paymentId, status,
    path: `${PUBLIC_PAYMENT_COLLECTION}/${paymentId}`};
}

test("a refund made outside the provider is recorded once, never while " +
  "the provider's may still land", async () => {
  const h = await paid();
  // The capture arrives after the hold, so the guest is owed a refund, and
  // the provider's answer to the refund is lost.
  h.advance(now + 20 + CHECKOUT_HOLD_MILLIS);
  h.observe();
  h.loseRefund();
  await assert.rejects(handle(h.status, h.deps), /Lost refund/u);
  const execution = await h.execution({paymentId: h.paymentId});
  await assert.rejects(execution.recordOutsideRefund("operator"),
    /may still be on its way/u);

  // The provider then reports the refund failed, and the organizer pays the
  // guest back by bank transfer.
  const stored = h.store.get(h.path)!;
  h.store.rows.set(h.path, {...stored, status: "reviewRequired",
    lastErrorCode: "refundFailed",
    refunds: (stored.refunds as Array<Record<string, unknown>>).map(
      (entry) => ({...entry, state: "failed", settledAtMillis: now}))});
  const after = await execution.recordOutsideRefund("operator");
  assert.equal(after.status, "refunded");
  assert.equal(after.refundedAmountPaise, after.amountPaise);
  assert.equal(after.lastErrorCode, null);
  assert.deepEqual(after.refunds.map((entry) =>
    [entry.state, entry.providerRefundId, entry.recordedByUid]), [
    ["failed", null, null], ["processed", null, "operator"]]);
  assert.equal(after.refunds[1].idempotencyKey,
    `public_refund_${h.paymentId}:outside`);
  // No second request reached the provider.
  assert.equal(h.calls.refunds.length, 1);
  await assert.rejects(execution.recordOutsideRefund("operator"),
    /not waiting for a refund/u);
});

test("an admitted guest's payment is not recorded as refunded", async () => {
  const h = await paid();
  h.observe();
  assert.equal((await handle(h.status, h.deps)).payment?.status, "admitted");
  const execution = await h.execution({paymentId: h.paymentId});
  await assert.rejects(execution.recordOutsideRefund("operator"),
    /not waiting for a refund/u);
});
