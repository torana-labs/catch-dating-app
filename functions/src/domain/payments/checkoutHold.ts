import type {PaymentProviderId} from "../../payments/providerPort";
import type {PaymentRoutingSnapshot} from "../../payments/paymentRouting";
import {routedProvider} from "../../payments/checkout/nextAction";
import {STRIPE_MIN_SESSION_MILLIS, STRIPE_SESSION_MARGIN_MILLIS} from
  "../../payments/stripe/stripeCheckoutProvider";

/** How long a checkout holds its seats before the hold expires. */
export const CHECKOUT_HOLD_MILLIS = 15 * 60 * 1000;

/** Stripe keeps a Checkout Session open for at least 30 minutes, and the
 * adapter adds a margin past that. The page closes at the hold's end, the
 * later of the two, whenever checkout starts within one margin of the hold,
 * so a guest cannot pay on a Stripe page after their seat was released. */
const STRIPE_CHECKOUT_HOLD_MILLIS = Math.max(CHECKOUT_HOLD_MILLIS,
  STRIPE_MIN_SESSION_MILLIS + 2 * STRIPE_SESSION_MARGIN_MILLIS);

/**
 * How long a checkout on this provider holds its seat or slot. The hold must
 * last as long as the provider's page, so a guest never pays after their
 * seat was released.
 * @param {PaymentProviderId | null | undefined} provider The payment's
 *   provider; absent means the default hold.
 * @return {number} The hold, in milliseconds.
 */
export function checkoutHoldMillisFor(
  provider: PaymentProviderId | null | undefined): number {
  return provider === "stripe" ? STRIPE_CHECKOUT_HOLD_MILLIS :
    CHECKOUT_HOLD_MILLIS;
}

/** Whether a stored hold lasts as long as some provider's checkout hold. */
export function isCheckoutHoldMillis(value: number): boolean {
  return value === CHECKOUT_HOLD_MILLIS ||
    value === STRIPE_CHECKOUT_HOLD_MILLIS;
}

/** The hold for a payment on its saved route. */
export function checkoutHoldMillisForRouting(
  routing: PaymentRoutingSnapshot): number {
  return checkoutHoldMillisFor(routedProvider(routing));
}
