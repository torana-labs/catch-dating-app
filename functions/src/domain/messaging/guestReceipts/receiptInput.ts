import {operationContentHash as hash} from "../../../platform/operations/durableActions";

/**
 * What a guest receipt is built from, whatever took the money. It names the
 * collection method and who confirmed the money, never a provider's own
 * fields: checkout payments confirmed by the provider today, and payment
 * links, local transfers and cash a host attests to later (#2986). Adapters
 * build it from a payment record; guestPaymentInput.ts reads guestPayments.
 */
export type Purpose = "publicEvent" | "form" | "offer" | "booking" |
  "membership";
export type Method = "providerCheckout" | "paymentLink" | "localTransfer" |
  "cash";
export type Confirmation = "provider" | "hostAttested";
/**
 * providerPayment: the payment provider's own payment id. paymentRecord: the
 * platform's payment id, when there is no other reference.
 */
export type ReferenceKind = "providerPayment" | "paymentRecord";

export interface ReceiptInput {
  purpose: Purpose;
  method: Method;
  confirmation: Confirmation;
  /** Money was taken and confirmed. */
  paid: boolean;
  amountMinor: number;
  /** Refunded so far, in all. */
  refundedMinor: number;
  currency: string;
  reference: {kind: ReferenceKind; value: string};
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

export type PlannedReceipt =
  | {kind: "payment"; amountMinor: number}
  | {kind: "refund"; amountMinor: number; refundedTotalMinor: number};

/**
 * The receipts one write to a payment calls for: a payment receipt when it
 * becomes paid, and a refund receipt when its refunded total grows. Both come
 * from this write alone, so a retried event plans the same receipts.
 * @param {ReceiptInput|null} previous The payment before the write.
 * @param {ReceiptInput|null} next The payment after it.
 * @return {PlannedReceipt[]} Receipts, often none.
 */
export function plannedReceipts(previous: ReceiptInput | null,
  next: ReceiptInput | null): PlannedReceipt[] {
  if (!next) return [];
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
