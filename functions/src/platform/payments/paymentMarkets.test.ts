import assert from "node:assert/strict";
import test from "node:test";
import {canonicalMarkets} from "../locations/marketConfig";
import {catchCollectedProviderForCurrency, countriesForCurrency,
  LEGACY_CATCH_COLLECTED_PROVIDER, organizerProvidersForCurrency,
  providerDomesticMarket, providerMarkets,
  providersForCurrency, splitProviderForCurrency, usesLegacyCatchStripe} from
  "./paymentMarkets";
import {PAYMENT_ROUTE_RULES, RAZORPAY_MARKET} from "./paymentRoutes";

// Every currency a market uses, Great Britain's (no market), and odd cases.
const currencies = [...new Set([
  ...canonicalMarkets.map((market) => market.currencyCode),
  "INR", "NPR", "USD", "AUD", "GBP", "inr", "usd"])];

// The gates as they were written before the catalog answered them.
const before = {
  stripeCheckoutRefuses: (currency: string) => currency === "INR",
  payoutProvider: (currency: string | undefined) =>
    !currency || currency.toUpperCase() === "INR" ? "razorpay" : "stripe",
  legacyFormFeeMarket: {currency: "INR", merchantCountry: "IN"},
};

test("the market gates answer as the hard-coded checks did", () => {
  for (const currency of currencies) {
    const upper = currency.toUpperCase();
    // createStripeCheckoutSession uppercases before it asks.
    assert.equal(!usesLegacyCatchStripe(upper),
      before.stripeCheckoutRefuses(upper), `Stripe refusal for ${currency}`);
    // organizerAttentionPolicy: an event naming no currency is home-priced.
    assert.equal(catchCollectedProviderForCurrency(currency),
      before.payoutProvider(currency), `payout provider for ${currency}`);
  }
  assert.equal(catchCollectedProviderForCurrency("INR"),
    before.payoutProvider(undefined));
  // organizerForms: the legacy fee route's market.
  assert.deepEqual(PAYMENT_ROUTE_RULES.razorpayOAuth.domestic,
    before.legacyFormFeeMarket);
  assert.deepEqual(RAZORPAY_MARKET, before.legacyFormFeeMarket);
});

test("each market's providers come from the payments catalog", () => {
  const byCountry = (country: string) => {
    const currency = canonicalMarkets.find((market) =>
      market.countryIsoCode === country)?.currencyCode ?? "GBP";
    return {providers: providersForCurrency(currency),
      split: splitProviderForCurrency(currency),
      legacyStripe: usesLegacyCatchStripe(currency)};
  };
  assert.deepEqual(byCountry("IN"),
    {providers: ["razorpay"], split: "razorpay", legacyStripe: false});
  assert.deepEqual(byCountry("NP"),
    {providers: ["khalti", "esewa"], split: null, legacyStripe: true});
  assert.deepEqual(byCountry("US"),
    {providers: ["stripe"], split: "stripe", legacyStripe: true});
  assert.deepEqual(byCountry("AU"),
    {providers: ["stripe"], split: "stripe", legacyStripe: true});
  // Great Britain has no market, so no provider serves its currency.
  assert.deepEqual(byCountry("GB"),
    {providers: [], split: null, legacyStripe: true});
  assert.equal(LEGACY_CATCH_COLLECTED_PROVIDER, "stripe");
});

test("a currency maps to the countries whose markets use it", () => {
  assert.deepEqual(countriesForCurrency("inr"), ["IN"]);
  assert.deepEqual(countriesForCurrency("NPR"), ["NP"]);
  assert.deepEqual(countriesForCurrency("GBP"), []);
  for (const market of canonicalMarkets) {
    assert.ok(countriesForCurrency(market.currencyCode)
      .includes(market.countryIsoCode), market.marketId);
  }
});

test("a provider's markets pair its countries with their currencies", () => {
  assert.deepEqual(providerMarkets("stripe"), [
    {currency: "AUD", merchantCountry: "AU"},
    {currency: "USD", merchantCountry: "US"}]);
  assert.equal(providerDomesticMarket("stripe"), null);
  assert.deepEqual(providerDomesticMarket("khalti"),
    {currency: "NPR", merchantCountry: "NP"});
  assert.deepEqual(providerDomesticMarket("razorpay"),
    {currency: "INR", merchantCountry: "IN"});
});

test("an organizer collects through its market's providers", () => {
  assert.deepEqual(organizerProvidersForCurrency("INR"), ["razorpay"]);
  assert.deepEqual(organizerProvidersForCurrency("npr"), ["khalti", "esewa"]);
  assert.deepEqual(organizerProvidersForCurrency("USD"), ["stripe"]);
  assert.deepEqual(organizerProvidersForCurrency("AUD"), ["stripe"]);
  // A currency no market uses falls to legacy Catch Stripe, as before.
  assert.deepEqual(organizerProvidersForCurrency("GBP"),
    [LEGACY_CATCH_COLLECTED_PROVIDER]);
  for (const market of canonicalMarkets) {
    assert.ok(organizerProvidersForCurrency(market.currencyCode).length > 0,
      market.marketId);
  }
});
