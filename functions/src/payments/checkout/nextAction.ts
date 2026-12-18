import type {GetOrganizerFormPaymentCallableResponse} from
  "../../shared/generated/getOrganizerFormPaymentCallableResponse";

export type PaymentNextAction =
  NonNullable<GetOrganizerFormPaymentCallableResponse["nextAction"]>;

/**
 * The client's next step to pay, beside the payment's checkout block.
 * Razorpay is the only provider with an adapter, and its checkout block
 * carries the details; hosted pages (redirect, formPost) come with the
 * Khalti, eSewa and Stripe adapters. A payment that cannot be paid now has
 * no next step.
 * @param {unknown} checkout The projected Razorpay checkout, or null.
 * @return {object} The nextAction field to spread into the payment.
 */
export function checkoutNextAction(checkout: unknown):
  {nextAction?: PaymentNextAction} {
  return checkout ? {nextAction: {type: "razorpayCheckout"}} : {};
}
