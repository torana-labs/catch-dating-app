import assert from "node:assert/strict";
import test from "node:test";
import {builtRouteOptions, derivedRouteRule, PAYMENT_ROUTE_RULES,
  RAZORPAY_MARKET, selectionServesRouteMarket} from "./paymentRoutes";

test("routes take their market and minimum from the catalogs", () => {
  // The values the table used to state by hand.
  assert.deepEqual(RAZORPAY_MARKET, {currency: "INR", merchantCountry: "IN"});
  assert.equal(PAYMENT_ROUTE_RULES.razorpayRoute.minimumAmountMinor, 100);
  assert.deepEqual(PAYMENT_ROUTE_RULES.nepalDirect.domestic,
    {currency: "NPR", merchantCountry: "NP"});
  // A route serving two providers holds the stricter minimum.
  assert.equal(PAYMENT_ROUTE_RULES.nepalDirect.minimumAmountMinor, 1000);
  assert.deepEqual(PAYMENT_ROUTE_RULES.nepalDirect.providerChoice,
    ["khalti", "esewa"]);
  assert.equal(PAYMENT_ROUTE_RULES.razorpayOAuth.providerChoice, undefined);
});

test("a route whose providers span countries serves each of them", () => {
  // Stripe serves Australia and the United States, each in its own currency.
  assert.equal(PAYMENT_ROUTE_RULES.stripeConnectDirect.domestic, undefined);
  assert.deepEqual(PAYMENT_ROUTE_RULES.stripeConnectDirect.markets, [
    {currency: "AUD", merchantCountry: "AU"},
    {currency: "USD", merchantCountry: "US"}]);
  assert.equal(PAYMENT_ROUTE_RULES.stripeConnectDirect.minimumAmountMinor, 50);
  assert.deepEqual(PAYMENT_ROUTE_RULES.nepalDirect.markets,
    [{currency: "NPR", merchantCountry: "NP"}]);
  assert.deepEqual(derivedRouteRule({moneyFlow: "hostCollected", built: false,
    providers: ["esewa"]}).domestic, {currency: "NPR", merchantCountry: "NP"});
});

test("the app default offers only single-market routes; a market policy " +
  "offers each route serving its country", () => {
  const routes = (country: string | null) =>
    builtRouteOptions(country).map((option) =>
      `${option.route}:${option.currency}:${option.merchantCountry}`);
  assert.deepEqual(routes(null), ["razorpayOAuth:INR:IN",
    "razorpayRoute:INR:IN", "nepalDirect:NPR:NP"]);
  assert.deepEqual(routes("US"), ["stripeConnectDirect:USD:US",
    "stripeConnectDestination:USD:US"]);
  assert.deepEqual(routes("AU"), ["stripeConnectDirect:AUD:AU",
    "stripeConnectDestination:AUD:AU"]);
  assert.equal(selectionServesRouteMarket({route: "stripeConnectDirect",
    currency: "AUD", merchantCountry: "AU"}), true);
  // A route's market pairs a country with its own currency.
  assert.equal(selectionServesRouteMarket({route: "stripeConnectDirect",
    currency: "USD", merchantCountry: "AU"}), false);
});
