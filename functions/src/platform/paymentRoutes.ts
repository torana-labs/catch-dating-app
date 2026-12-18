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
 * - `minimumAmountMinor`: the smallest charge the route's provider accepts,
 *   in its domestic currency's minor units.
 */
export interface PaymentRouteRule {
  moneyFlow: "hostCollected" | "platformSplit";
  /** Whether Catch has a provider adapter for this route. Policies may name
   * an unbuilt route, but no checkout runs on it. */
  built: boolean;
  domestic?: {currency: string; merchantCountry: string};
  checkoutKeyPrefix?: string;
  providerChoice?: readonly NepalPaymentProvider[];
  minimumAmountMinor?: number;
}

const india = {currency: "INR", merchantCountry: "IN"} as const;

export const PAYMENT_ROUTE_RULES: Readonly<
  Record<PaymentRoute, PaymentRouteRule>> = {
    // Razorpay's minimum order is one rupee.
    razorpayOAuth: {moneyFlow: "hostCollected", built: true, domestic: india,
      checkoutKeyPrefix: "rzp_", minimumAmountMinor: 100},
    razorpayRoute: {moneyFlow: "platformSplit", built: true, domestic: india,
      checkoutKeyPrefix: "rzp_", minimumAmountMinor: 100},
    // Khalti's documented minimum is ten rupees; eSewa's is lower, and a
    // route serves both, so the stricter one holds.
    nepalDirect: {moneyFlow: "hostCollected", built: false,
      domestic: {currency: "NPR", merchantCountry: "NP"},
      providerChoice: ["khalti", "esewa"], minimumAmountMinor: 1000},
    stripeConnectDirect: {moneyFlow: "hostCollected", built: false},
    stripeConnectDestination: {moneyFlow: "platformSplit", built: false},
  };

/** The market every Razorpay route serves. Razorpay-only code (Catch's
 * subscriptions, partner accounts, legacy refunds) reads it from here. */
export const RAZORPAY_MARKET = india;

/**
 * The currencies Catch checkout can charge in today: the markets of the
 * routes that have a provider adapter. Marking a route built is the one
 * switch that opens its market's currency to paid events, offers and forms.
 */
export const CATCH_CHECKOUT_CURRENCIES: ReadonlySet<string> = new Set(
  Object.values(PAYMENT_ROUTE_RULES).flatMap((rule) =>
    rule.built && rule.domestic ? [rule.domestic.currency] : []));

/** Whether Catch checkout can charge in this currency today. */
export function isCatchCheckoutCurrency(currency: unknown):
  currency is string {
  return typeof currency === "string" &&
    CATCH_CHECKOUT_CURRENCIES.has(currency);
}

/** Whether a selection names a built route in the market that route serves. */
export function selectionServesRouteMarket(selection: {route: PaymentRoute;
  currency: string; merchantCountry: string}): boolean {
  const rule = PAYMENT_ROUTE_RULES[selection.route];
  return rule.built && !!rule.domestic &&
    selection.currency === rule.domestic.currency &&
    selection.merchantCountry === rule.domestic.merchantCountry;
}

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
