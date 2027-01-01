import type {PaymentDocument} from "../../platform/generated/firestoreAdminTypes";
import {assertLegacyRefundAuthority} from "./legacyRefunds/intent";

/** Cash retained so far, not gross revenue or the pending refund liability. */
export function retainedNativePaymentAmount(payment: PaymentDocument):
  number | null {
  if (payment.status !== "completed" || payment.signUpFailed) return 0;
  const amount = payment.amountMinor ?? payment.amount;
  if (!Number.isSafeInteger(amount) || amount < 0) return null;
  if (!payment.cancellationRefund) return amount;
  try {
    assertLegacyRefundAuthority(payment, payment.cancellationRefund);
    return amount - payment.cancellationRefund.confirmedAmountMinor;
  } catch {
    return null;
  }
}

/**
 * What a website ticket or paid offer left the organizer: what was paid less
 * what went back or is on its way back. Null for one that took no money. A
 * booking canceled too late for a refund keeps its amount.
 * @param {FirebaseFirestore.DocumentData} payment Its guestPayments document.
 * @return {number|null} Minor units.
 */
export function retainedCheckoutAmount(
  payment: FirebaseFirestore.DocumentData): number | null {
  const amount = payment.amountPaise;
  const taken = !!payment.capturedAt ||
    ["captured", "admitted"].includes(payment.status);
  if (!taken || !Number.isSafeInteger(amount) || amount < 0) return null;
  const refunded = Number(payment.refundedAmountPaise) || 0;
  // A capture whose place was gone is owed back without a cancellation.
  const due = payment.cancellation ?
    Number(payment.cancellation.refundAmountPaise) || 0 :
    payment.status === "refundPending" ? amount : 0;
  return Math.max(0, amount - Math.max(refunded, due));
}
