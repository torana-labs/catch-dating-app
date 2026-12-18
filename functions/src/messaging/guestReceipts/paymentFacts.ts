import {operationContentHash as hash} from "../../operations/durableActions";

/**
 * What a receipt needs from a guestPayments document, whatever its purpose.
 * The four purposes keep different field names; this reads each one's own.
 * It reads the refunded total from refundedAmountPaise (booking: a refunded
 * status means the whole amount), the field every purpose has today.
 */
export type Purpose = "publicEvent" | "form" | "offer" | "booking";

export interface PaymentFacts {
  purpose: Purpose;
  /** Money was taken: captured (publicEvent, offer, form) or completed. */
  paid: boolean;
  amountMinor: number;
  refundedMinor: number;
  currency: string;
  organizerId: string | null;
  eventId: string | null;
  recipientUid: string | null;
  /** The payment's own name for what was bought, when it has one. */
  itemName: string | null;
  /** Contact details the payment itself carries. */
  displayName: string | null;
  email: string | null;
  phoneE164: string | null;
}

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
 * The receipt facts of one payment document, or null for one that never
 * gets a receipt: unreadable, synthetic, demo, or a test-mode form payment.
 * @param {unknown} value A guestPayments document.
 * @return {PaymentFacts|null} Facts.
 */
export function paymentFacts(value: unknown): PaymentFacts | null {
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
  switch (data.purpose) {
  case "booking": {
    const amount = minor(data.amountMinor) ?? minor(data.amount);
    if (amount === null) return null;
    const refunded = data.status === "refunded";
    return {purpose: "booking", paid: data.status === "completed" || refunded,
      amountMinor: amount, refundedMinor: refunded ? amount : 0, currency,
      organizerId: null, eventId: id(data.eventId),
      recipientUid: id(data.userId), itemName: null, displayName: null,
      email: null, phoneE164: null};
  }
  case "publicEvent":
  case "offer": {
    const amount = minor(data.amountPaise);
    if (amount === null) return null;
    return {purpose: data.purpose, paid: captured, amountMinor: amount,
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
    return {purpose: "form", paid: captured, amountMinor: amount,
      refundedMinor: minor(data.refundedAmountPaise) ?? 0, currency,
      organizerId: id(data.organizerId), eventId: null,
      recipientUid: id(data.respondentUid), itemName: text(data.description),
      displayName: text(identity.displayName, 160),
      email: email(identity.email), phoneE164: e164(identity.phoneE164)};
  }
  default:
    return null;
  }
}

export type PlannedReceipt =
  | {kind: "payment"; amountMinor: number}
  | {kind: "refund"; amountMinor: number; refundedTotalMinor: number};

/**
 * The receipts one write to a payment calls for: a payment receipt when it
 * becomes paid, and a refund receipt when its refunded total grows. Both come
 * from this write alone, so a retried event plans the same receipts.
 * @param {unknown} before The document before the write.
 * @param {unknown} after The document after it.
 * @return {PlannedReceipt[]} Receipts, often none.
 */
export function plannedReceipts(before: unknown, after: unknown):
  PlannedReceipt[] {
  const next = paymentFacts(after);
  if (!next) return [];
  const previous = paymentFacts(before);
  const planned: PlannedReceipt[] = [];
  if (next.paid && !previous?.paid) {
    planned.push({kind: "payment", amountMinor: next.amountMinor});
  }
  const refundedBefore = previous?.refundedMinor ?? 0;
  if (next.paid && next.refundedMinor > refundedBefore) {
    planned.push({kind: "refund",
      amountMinor: next.refundedMinor - refundedBefore,
      refundedTotalMinor: next.refundedMinor});
  }
  return planned;
}

/**
 * One receipt id per payment receipt, and per refunded total.
 * @param {string} paymentId Payment.
 * @param {PlannedReceipt} receipt Receipt.
 * @return {string} The guestReceipts id.
 */
export function guestReceiptId(paymentId: string, receipt: PlannedReceipt):
  string {
  return "gr_" + hash(["guestReceipt/v1", paymentId, receipt.kind,
    receipt.kind === "refund" ? receipt.refundedTotalMinor : 0]);
}
