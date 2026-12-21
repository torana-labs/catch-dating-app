import type {GetOrganizerFormPaymentCallableResponse} from
  "../../shared/generated/getOrganizerFormPaymentCallableResponse";
import {PAYMENT_ROUTE_RULES} from "../../platform/paymentRoutes";
import type {PaymentRoutingSnapshot} from "../paymentRouting";
import {PROVIDER_CAPABILITIES, type PaymentProviderId} from "../providerPort";
import {khaltiPaymentPageUrl} from "../khalti/khaltiClient";

export type PaymentNextAction =
  NonNullable<GetOrganizerFormPaymentCallableResponse["nextAction"]>;

/**
 * The client's next step to pay, beside the payment's checkout block.
 * Razorpay's checkout block carries its details; a hosted page (redirect,
 * formPost) is named by {@link hostedCheckoutNextAction}. A payment that
 * cannot be paid now has no next step.
 * @param {unknown} checkout The projected Razorpay checkout, or null.
 * @param {PaymentNextAction | null} hosted The provider page to pay on.
 * @return {object} The nextAction field to spread into the payment.
 */
export function checkoutNextAction(checkout: unknown,
  hosted: PaymentNextAction | null = null): {nextAction?: PaymentNextAction} {
  if (checkout) return {nextAction: {type: "razorpayCheckout"}};
  return hosted ? {nextAction: hosted} : {};
}

/** The provider that runs a payment on its saved route. */
export function routedProvider(routing: PaymentRoutingSnapshot):
  PaymentProviderId {
  return routing.provider ?? PAYMENT_ROUTE_RULES[routing.selection.route]
    .providers[0];
}

/**
 * Whether the guest pays on the provider's own page and comes back, rather
 * than in a checkout that opens over Catch's page.
 * @param {PaymentRoutingSnapshot} routing The payment's saved route.
 * @return {boolean} True for redirect and form-post providers.
 */
export function paysOnHostedPage(routing: PaymentRoutingSnapshot): boolean {
  return PROVIDER_CAPABILITIES[routedProvider(routing)].guestAction !== "sdk";
}

/** Each hosted-page provider's page for one of its checkouts. */
const HOSTED_PAGES: Partial<Record<PaymentProviderId,
  (mode: "test" | "live", checkoutId: string) => PaymentNextAction>> = {
    khalti: (mode, pidx) => ({type: "redirect",
      url: khaltiPaymentPageUrl(mode, pidx)}),
  };

/**
 * The provider page a payable hosted checkout sends the guest to.
 * @param {PaymentRoutingSnapshot} routing The payment's saved route.
 * @param {string} checkoutId The provider checkout the payment created.
 * @return {PaymentNextAction | null} The page, or null for an SDK checkout.
 */
export function hostedCheckoutNextAction(routing: PaymentRoutingSnapshot,
  checkoutId: string): PaymentNextAction | null {
  if (!paysOnHostedPage(routing)) return null;
  const page = HOSTED_PAGES[routedProvider(routing)];
  return page ? page(routing.selection.mode, checkoutId) : null;
}
