import type {ReceiptInput} from "./receiptInput";

/**
 * The receipt input of a guestPayments document, whatever its purpose. The
 * purposes keep different field names; this reads each one's own, and is the
 * only receipt code that does. Every guestPayments document it reads is a
 * checkout payment the provider confirmed; host-attested payments have their
 * own adapter. The refunded total comes from refundedAmountPaise (booking: a
 * refunded status means the whole amount). A prepaid membership period
 * (purpose membership) is paid once captured, and names its plan.
 */

type Data = Record<string, unknown>;

const text = (value: unknown, max = 200): string | null =>
  typeof value === "string" && value.trim() ?
    value.trim().slice(0, max) : null;
const id = (value: unknown): string | null =>
  typeof value === "string" && value.length > 0 && value.length <= 180 ?
    value : null;
const minor = (value: unknown): number | null =>
  typeof value === "number" && Number.isSafeInteger(value) && value >= 0 ?
    value : null;
const e164 = (value: unknown): string | null =>
  typeof value === "string" && /^\+[1-9][0-9]{6,14}$/u.test(value) ?
    value : null;
const email = (value: unknown): string | null =>
  typeof value === "string" && value.length <= 254 &&
    /^[^\s<>@]+@[^\s<>@]+\.[^\s<>@]+$/u.test(value) ? value : null;

/**
 * The receipt input of one payment document, or null for one that never
 * gets a receipt: unreadable, synthetic, demo, or a test-mode form payment.
 * @param {string} paymentId The document id.
 * @param {unknown} value A guestPayments document.
 * @return {ReceiptInput|null} Input.
 */
export function guestPaymentReceiptInput(paymentId: string, value: unknown):
  ReceiptInput | null {
  if (!value || typeof value !== "object") return null;
  const data = value as Data;
  if (data.synthetic === true || data.demoOps !== undefined ||
      data.mode === "test") {
    return null;
  }
  const currency = typeof data.currency === "string" &&
    /^[A-Z]{3}$/u.test(data.currency) ? data.currency : null;
  if (!currency) return null;
  const captured = data.capturedAt !== null && data.capturedAt !== undefined;
  const providerPaymentId = id(data.providerPaymentId);
  const checkout = {
    method: "providerCheckout" as const,
    confirmation: "provider" as const,
    reference: providerPaymentId ?
      {kind: "providerPayment" as const, value: providerPaymentId} :
      {kind: "paymentRecord" as const, value: paymentId},
  };
  switch (data.purpose) {
  case "booking": {
    const amount = minor(data.amountMinor) ?? minor(data.amount);
    if (amount === null) return null;
    const refunded = data.status === "refunded";
    return {...checkout, purpose: "booking",
      paid: data.status === "completed" || refunded, amountMinor: amount,
      refundedMinor: refunded ? amount : 0, currency,
      organizerId: null, eventId: id(data.eventId),
      recipientUid: id(data.userId), itemName: null, displayName: null,
      email: null, phoneE164: null};
  }
  case "publicEvent":
  case "offer": {
    const amount = minor(data.amountPaise);
    if (amount === null) return null;
    return {...checkout, purpose: data.purpose, paid: captured,
      amountMinor: amount,
      refundedMinor: minor(data.refundedAmountPaise) ?? 0, currency,
      organizerId: id(data.organizerId), eventId: id(data.eventId),
      recipientUid: id(data.recipientUid),
      itemName: data.purpose === "publicEvent" ? text(data.eventName) : null,
      displayName: text(data.displayName, 160), email: null,
      phoneE164: e164(data.phoneE164)};
  }
  case "form": {
    const amount = minor(data.amountPaise);
    if (amount === null) return null;
    const identity = (data.identity ?? {}) as Data;
    return {...checkout, purpose: "form", paid: captured, amountMinor: amount,
      refundedMinor: minor(data.refundedAmountPaise) ?? 0, currency,
      organizerId: id(data.organizerId), eventId: null,
      recipientUid: id(data.respondentUid), itemName: text(data.description),
      displayName: text(identity.displayName, 160),
      email: email(identity.email), phoneE164: e164(identity.phoneE164)};
  }
  case "membership": {
    const amount = minor(data.amountPaise);
    if (amount === null) return null;
    return {...checkout, purpose: "membership", paid: captured,
      amountMinor: amount,
      refundedMinor: minor(data.refundedAmountPaise) ?? 0, currency,
      organizerId: id(data.organizerId), eventId: null,
      recipientUid: id(data.uid), itemName: text(data.planName),
      displayName: null, email: null, phoneE164: null};
  }
  default:
    return null;
  }
}
