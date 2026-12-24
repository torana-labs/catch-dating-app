import assert from "node:assert/strict";
import {createHmac} from "node:crypto";
import test from "node:test";
import {InvalidPaymentWebhook} from "../invalidPaymentWebhook";
import {parseRazorpayWebhook} from "./razorpayWebhookEvents";

const secret = "w".repeat(43);
const accountId = "acc_merchant";
const paymentEvent = {entity: "event", account_id: accountId,
  event: "payment.captured", payload: {payment: {entity: {
    entity: "payment", id: "pay_one", order_id: "order_one",
  }}}};
function signed(body: unknown) {
  const rawBody = Buffer.from(JSON.stringify(body));
  return {rawBody, secret, accountId,
    signature: createHmac("sha256", secret).update(rawBody).digest("hex")};
}

test("webhook signature binds exact bytes and expected merchant", () => {
  const input = signed(paymentEvent);
  assert.deepEqual(parseRazorpayWebhook(input), {event: "payment.captured",
    supported: true, orderId: "order_one", paymentId: "pay_one"});
  for (const bad of [
    {...input, accountId: "acc_other"},
    {...input, accountId: ""},
    {...input, rawBody: Buffer.concat([input.rawBody, Buffer.from(" ")])},
    {...input, signature: undefined},
    signed({...paymentEvent, padding: "x".repeat(65537)}),
  ]) {
    assert.throws(() => parseRazorpayWebhook(bad), InvalidPaymentWebhook);
  }
});

test("refund receipts resolve payment identity; non-order events are ignored",
  () => {
    assert.deepEqual(parseRazorpayWebhook(signed({...paymentEvent,
      event: "refund.processed", payload: {refund: {entity: {
        entity: "refund", id: "rfnd_one", payment_id: "pay_one"}}}})),
    {event: "refund.processed", supported: true, orderId: null,
      paymentId: "pay_one"});
    assert.equal(parseRazorpayWebhook(signed({...paymentEvent, payload: {
      payment: {entity: {...paymentEvent.payload.payment.entity,
        order_id: null}}}})).supported, false);
    assert.throws(() => parseRazorpayWebhook(
      signed({...paymentEvent, payload: {}})), InvalidPaymentWebhook);
  });
