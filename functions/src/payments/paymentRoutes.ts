import type {PaymentRoutingSnapshot} from
  "../shared/generated/paymentRoutingSnapshot";

export type PaymentRoute = PaymentRoutingSnapshot["selection"]["route"];
export type NepalPaymentProvider = NonNullable<
  PaymentRoutingSnapshot["provider"]>;

/**
 * What each payment route means. Checkout validation, commercial terms and
 * analytics all read this one table, so adding a route is one entry here.
 *
 * - `moneyFlow`: hostCollected routes charge on the organizer's own merchant
 *   account; platformSplit routes charge on Catch's account and transfer the
 *   organizer's share.
 * - `domestic`: a domestic rail settles in exactly one currency and merchant
 *   country. Absent means the route has no such limit.
 * - `checkoutKeyPrefix`: the publishable key prefix the route's client SDK
 *   needs, without the mode (`rzp_` becomes `rzp_test_` / `rzp_live_`).
 *   Absent means the route needs no client key (a redirect checkout).
 * - `providerChoice`: the guest picks a gateway at checkout, saved on the
 *   snapshot as `provider`.
 */
export interface PaymentRouteRule {
  moneyFlow: "hostCollected" | "platformSplit";
  domestic?: {currency: string; merchantCountry: string};
  checkoutKeyPrefix?: string;
  providerChoice?: readonly NepalPaymentProvider[];
}

const india = {currency: "INR", merchantCountry: "IN"} as const;

export const PAYMENT_ROUTE_RULES: Readonly<
  Record<PaymentRoute, PaymentRouteRule>> = {
    razorpayOAuth: {moneyFlow: "hostCollected", domestic: india,
      checkoutKeyPrefix: "rzp_"},
    razorpayRoute: {moneyFlow: "platformSplit", domestic: india,
      checkoutKeyPrefix: "rzp_"},
    nepalDirect: {moneyFlow: "hostCollected",
      domestic: {currency: "NPR", merchantCountry: "NP"},
      providerChoice: ["khalti", "esewa"]},
    stripeConnectDirect: {moneyFlow: "hostCollected"},
    stripeConnectDestination: {moneyFlow: "platformSplit"},
  };

export function isPaymentRoute(value: unknown): value is PaymentRoute {
  return typeof value === "string" &&
    Object.prototype.hasOwnProperty.call(PAYMENT_ROUTE_RULES, value);
}

/**
 * An ISO 4217 currency code (`isCurrencyCode` checks the shape). Which
 * currency a new payment may use is the selected route's market, never a
 * fixed list here.
 */
export type PaymentCurrency = string;
