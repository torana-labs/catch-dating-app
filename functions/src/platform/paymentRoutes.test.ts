import assert from "node:assert/strict";
import test from "node:test";
import {derivedRouteRule, PAYMENT_ROUTE_RULES, RAZORPAY_MARKET} from
  "./paymentRoutes";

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

test("a route whose providers span countries has no domestic limit", () => {
  // Stripe serves Australia and the United States.
  assert.equal(PAYMENT_ROUTE_RULES.stripeConnectDirect.domestic, undefined);
  assert.equal(PAYMENT_ROUTE_RULES.stripeConnectDirect.minimumAmountMinor,
    undefined);
  assert.deepEqual(derivedRouteRule({moneyFlow: "hostCollected", built: false,
    providers: ["esewa"]}).domestic, {currency: "NPR", merchantCountry: "NP"});
});
