import assert from "node:assert/strict";
import test from "node:test";
import {type CheckoutProvider, holdsSettlement, isCurrencyCode,
  PROVIDER_CAPABILITIES} from "./providerPort";
import {CATCH_CHECKOUT_CURRENCIES, isCatchCheckoutCurrency, PAYMENT_ROUTE_RULES,
  RAZORPAY_MARKET, selectionServesRouteMarket} from "../../platform/payments/paymentRoutes";
import {currencyFor, HOME_CURRENCY} from "../../platform/locations/marketConfig";

test("every provider a route can use declares its capabilities", () => {
  const providers = Object.keys(PROVIDER_CAPABILITIES).sort();
  assert.deepEqual(providers, ["esewa", "khalti", "razorpay", "stripe"]);
  for (const rule of Object.values(PAYMENT_ROUTE_RULES)) {
    for (const provider of rule.providerChoice ?? []) {
      assert.ok(PROVIDER_CAPABILITIES[provider], provider);
    }
  }
});

test("providers without webhooks or refund APIs say so", () => {
  // Reconciliation must poll lookup-only providers, and a manual refund
  // provider needs the organizer to confirm the refund themselves.
  assert.equal(PROVIDER_CAPABILITIES.khalti.confirmation, "lookupOnly");
  assert.equal(PROVIDER_CAPABILITIES.esewa.confirmation, "lookupOnly");
  assert.equal(PROVIDER_CAPABILITIES.esewa.refund, "manual");
  assert.equal(PROVIDER_CAPABILITIES.esewa.partialRefund, false);
  // Only Razorpay authorizes first; the processor captures only for it.
  assert.deepEqual(Object.entries(PROVIDER_CAPABILITIES)
    .filter(([, caps]) => caps.capture === "manual")
    .map(([provider]) => provider), ["razorpay"]);
});

test("currency codes are upper-case ISO 4217 letters", () => {
  for (const code of ["INR", "NPR", "USD", "AUD"]) {
    assert.equal(isCurrencyCode(code), true);
  }
  for (const code of ["inr", "IN", "INRR", "", null, 356]) {
    assert.equal(isCurrencyCode(code), false);
  }
});

test("held settlement is an ability, not a provider name", () => {
  const plain = {capabilities: PROVIDER_CAPABILITIES.razorpay} as
    unknown as CheckoutProvider;
  assert.equal(holdsSettlement(plain), false);
  const split = {...plain, inspectSettlement: async () => null,
    releaseSettlement: async () => null} as unknown as CheckoutProvider;
  assert.equal(holdsSettlement(split), true);
});

test("Catch checkout takes only the currencies of built routes", () => {
  assert.deepEqual([...CATCH_CHECKOUT_CURRENCIES],
    [RAZORPAY_MARKET.currency, "NPR", "AUD", "USD"]);
  assert.equal(isCatchCheckoutCurrency("INR"), true);
  // Nepal opened when its Khalti adapter was built, Australia and the United
  // States when Stripe's was.
  assert.equal(PAYMENT_ROUTE_RULES.nepalDirect.built, true);
  assert.equal(isCatchCheckoutCurrency("NPR"), true);
  assert.equal(PAYMENT_ROUTE_RULES.stripeConnectDirect.built, true);
  assert.equal(isCatchCheckoutCurrency("USD"), true);
  assert.equal(isCatchCheckoutCurrency("EUR"), false);
  assert.equal(isCatchCheckoutCurrency(null), false);
  assert.equal(selectionServesRouteMarket({route: "razorpayOAuth",
    currency: "INR", merchantCountry: "IN"}), true);
  assert.equal(selectionServesRouteMarket({route: "razorpayOAuth",
    currency: "NPR", merchantCountry: "IN"}), false);
  assert.equal(selectionServesRouteMarket({route: "nepalDirect",
    currency: "NPR", merchantCountry: "NP"}), true);
  assert.equal(selectionServesRouteMarket({route: "stripeConnectDirect",
    currency: "USD", merchantCountry: "US"}), true);
});

test("a record's currency falls back to its market, then home", () => {
  assert.equal(currencyFor({currency: "USD", marketId: "in-mh-mumbai"}),
    "USD");
  assert.equal(currencyFor({marketId: "np-p3-kathmandu"}), "NPR");
  assert.equal(currencyFor({marketId: "nowhere"}), HOME_CURRENCY);
  assert.equal(currencyFor({}), HOME_CURRENCY);
});
