import {verifyRazorpayWebhookSignature} from "../razorpay";
import {InvalidPaymentWebhook} from "../invalidPaymentWebhook";
import type {ProviderWebhookEvent, ProviderWebhookInput} from
  "../providerPort";

/** The events a connected Razorpay account's webhook subscribes to. */
export const formWebhookEvents = [
  "payment.authorized", "payment.captured", "payment.failed",
  "refund.created", "refund.failed", "refund.processed",
] as const;

/** Razorpay's half of the port's `parseWebhook`. */
export function parseRazorpayWebhook(input: ProviderWebhookInput):
  ProviderWebhookEvent {
  const {rawBody, signature, secret, accountId} = input;
  if (rawBody.length > 64 * 1024 ||
      !verifyRazorpayWebhookSignature(rawBody, signature, secret)) invalid();
  let body: unknown;
  try {
    body = JSON.parse(rawBody.toString("utf8"));
  } catch {
    invalid();
  }
  if (!record(body) || body.entity !== "event" ||
      body.account_id !== accountId || typeof body.event !== "string" ||
      !/^[a-z_.]{1,80}$/u.test(body.event)) invalid();
  const supported = (formWebhookEvents as readonly string[])
    .includes(body.event);
  if (!supported) {
    return {event: body.event, supported, orderId: null, paymentId: null};
  }
  if (!record(body.payload)) invalid();
  const refund = body.event.startsWith("refund.");
  const wrapper = body.payload[refund ? "refund" : "payment"];
  if (!record(wrapper) || !record(wrapper.entity)) invalid();
  const entity = wrapper.entity;
  const paymentId = refund ? entity.payment_id : entity.id;
  const orderId = refund ? null : entity.order_id;
  if (entity.entity !== (refund ? "refund" : "payment") ||
      typeof paymentId !== "string" || !/^pay_[A-Za-z0-9]+$/u.test(paymentId) ||
      !refund && orderId !== null && (typeof orderId !== "string" ||
        !/^order_[A-Za-z0-9]+$/u.test(orderId))) invalid();
  return {event: body.event, supported: refund || orderId !== null, paymentId,
    orderId: typeof orderId === "string" ? orderId : null};
}

function record(value: unknown): value is Record<string, unknown> {
  return !!value && typeof value === "object" && !Array.isArray(value);
}

function invalid(): never {
  throw new InvalidPaymentWebhook("Invalid Razorpay webhook.");
}
