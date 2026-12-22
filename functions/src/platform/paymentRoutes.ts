import {currencyForCountry} from "../locations/marketConfig";
import type {PaymentRoutingSnapshot} from
  "../shared/generated/paymentRoutingSnapshot";
import {paymentsCatalog} from "../shared/generated/paymentsCatalog";
import {providerDomesticMarket, type ProviderMarket} from "./paymentMarkets";
import type {PaymentProvider} from "./paymentsCatalog";

export type PaymentRoute = PaymentRoutingSnapshot["selection"]["route"];
export type NepalPaymentProvider = NonNullable<
  PaymentRoutingSnapshot["provider"]>;

/**
 * What each payment route means. Checkout validation, commercial terms and
 * analytics all read this one table, so adding a route is one entry here.
 *
 * A route states only what is its own: how money flows, whether Catch has
 * built it, which providers it uses and its client key prefix. Where it may
 * charge comes from contracts/catalogs/payments.json (the countries its
 * providers serve) and the market catalog (the country's currency).
 *
 * - `moneyFlow`: hostCollected routes charge on the organizer's own merchant
 *   account; platformSplit routes charge on Catch's account and transfer the
 *   organizer's share.
 * - `markets`: the countries every one of the route's providers serves, each
 *   with its currency. A payment on the route settles in one of them, in
 *   that country's currency, to a merchant there.
 * - `domestic`: the one market of a route that serves a single country.
 *   Absent for a route serving several (Stripe: Australia and the United
 *   States), whose market is the selection's own.
 * - `checkoutKeyPrefix`: the publishable key prefix the route's client SDK
 *   needs, without the mode (`rzp_` becomes `rzp_test_` / `rzp_live_`).
 *   Absent means the route needs no client key (a redirect checkout).
 * - `providerChoice`: the guest picks a gateway at checkout, saved on the
 *   snapshot as `provider`. Set when a route has more than one provider.
 * - `minimumAmountMinor`: the smallest charge every one of the route's
 *   providers accepts, in the domestic currency's minor units.
 */
/** A country a route charges in, with that country's currency. */
export interface PaymentRouteMarket {currency: string; merchantCountry: string}

export interface PaymentRouteRule {
  moneyFlow: "hostCollected" | "platformSplit";
  /** Whether Catch has a provider adapter for this route. Policies may name
   * an unbuilt route, but no checkout runs on it. */
  built: boolean;
  providers: readonly PaymentProvider[];
  markets: readonly PaymentRouteMarket[];
  domestic?: PaymentRouteMarket;
  checkoutKeyPrefix?: string;
  providerChoice?: readonly NepalPaymentProvider[];
  minimumAmountMinor?: number;
}

type StatedRoute = Pick<PaymentRouteRule,
  "moneyFlow" | "built" | "providers" | "checkoutKeyPrefix">;

const STATED_ROUTES: Readonly<Record<PaymentRoute, StatedRoute>> = {
  razorpayOAuth: {moneyFlow: "hostCollected", built: true,
    providers: ["razorpay"], checkoutKeyPrefix: "rzp_"},
  razorpayRoute: {moneyFlow: "platformSplit", built: true,
    providers: ["razorpay"], checkoutKeyPrefix: "rzp_"},
  nepalDirect: {moneyFlow: "hostCollected", built: true,
    providers: ["khalti", "esewa"]},
  stripeConnectDirect: {moneyFlow: "hostCollected", built: true,
    providers: ["stripe"]},
  stripeConnectDestination: {moneyFlow: "platformSplit", built: true,
    providers: ["stripe"]},
};

/**
 * Derives a route's market, minimum and guest choice from its providers.
 * @param {StatedRoute} stated What the route states for itself.
 * @return {PaymentRouteRule} The full rule.
 */
export function derivedRouteRule(stated: StatedRoute): PaymentRouteRule {
  const providers = stated.providers.map((id) => paymentsCatalog.providers[id]);
  // A route charges only where every one of its providers works.
  const [first, ...rest] = providers.map((provider) =>
    provider.countries as readonly string[]);
  const markets = (first ?? []).filter((country) =>
    rest.every((countries) => countries.includes(country)))
    .flatMap((merchantCountry) => {
      const currency = currencyForCountry(merchantCountry);
      return currency ? [{currency, merchantCountry}] : [];
    });
  const rule: PaymentRouteRule = {...stated, markets};
  if (markets.length === 1) rule.domestic = markets[0];
  if (markets.length > 0) {
    rule.minimumAmountMinor = Math.max(...providers.map((provider) =>
      provider.abilities.minimumAmountMinor));
  }
  if (stated.providers.length > 1) {
    rule.providerChoice = stated.providers as readonly NepalPaymentProvider[];
  }
  return rule;
}

export const PAYMENT_ROUTE_RULES: Readonly<
  Record<PaymentRoute, PaymentRouteRule>> = Object.fromEntries(
    Object.entries(STATED_ROUTES).map(([route, stated]) =>
      [route, derivedRouteRule(stated)])) as Record<PaymentRoute,
    PaymentRouteRule>;

/** The one market the Razorpay provider serves, from the catalogs. Only the
 * Razorpay adapter (Catch's subscriptions, partner accounts, legacy refunds)
 * reads it; a market gate elsewhere asks ./paymentMarkets instead. */
export const RAZORPAY_MARKET: Readonly<ProviderMarket> =
  providerDomesticMarket("razorpay") as ProviderMarket;

/**
 * The currencies Catch checkout can charge in today: the markets of the
 * routes that have a provider adapter. Marking a route built is the one
 * switch that opens its market's currency to paid events, offers and forms.
 */
export const CATCH_CHECKOUT_CURRENCIES: ReadonlySet<string> = new Set(
  Object.values(PAYMENT_ROUTE_RULES).flatMap((rule) =>
    rule.built ? rule.markets.map((market) => market.currency) : []));

/** A built route an operator may select, with its market and providers. */
export interface PaymentRouteOption {
  route: PaymentRoute;
  moneyFlow: PaymentRouteRule["moneyFlow"];
  providerLabels: string[];
  currency: string;
  merchantCountry: string;
}

/**
 * The built routes a routing policy may select: those serving one country
 * for a market policy, in that country's currency. The app default spans
 * countries, so it offers only routes with a single domestic market; a route
 * serving several countries is chosen per market.
 * @param {string | null} countryIsoCode The market policy's country.
 * @return {PaymentRouteOption[]} The routes, in the order rules list them.
 */
export function builtRouteOptions(countryIsoCode: string | null):
  PaymentRouteOption[] {
  return (Object.entries(PAYMENT_ROUTE_RULES) as [PaymentRoute,
    PaymentRouteRule][]).flatMap(([route, rule]) => {
    if (!rule.built) return [];
    const markets = countryIsoCode === null ?
      rule.domestic ? [rule.domestic] : [] :
      rule.markets.filter((market) =>
        market.merchantCountry === countryIsoCode);
    return markets.map((market) => ({route, moneyFlow: rule.moneyFlow,
      providerLabels: rule.providers.map((id) =>
        paymentsCatalog.providers[id].label),
      currency: market.currency, merchantCountry: market.merchantCountry}));
  });
}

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
  return rule.built && routeServesMarket(rule, selection);
}

/** Whether a route charges in this currency to merchants in this country. */
export function routeServesMarket(rule: PaymentRouteRule,
  market: PaymentRouteMarket): boolean {
  return rule.markets.some((served) => served.currency === market.currency &&
    served.merchantCountry === market.merchantCountry);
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
