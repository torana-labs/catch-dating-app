import {describe, expect, it} from "vitest";
import {
  countriesForCurrency,
  opensOrganizerCheckout,
  organizerCheckoutProvidersForCurrency,
  providersForCurrency,
} from "./paymentMarkets";

// The same answers as functions/src/platform/paymentMarkets.test.ts.
describe("payment markets", () => {
  it("maps each currency to its markets and providers", () => {
    expect(countriesForCurrency("inr")).toEqual(["IN"]);
    expect(countriesForCurrency("NPR")).toEqual(["NP"]);
    expect(countriesForCurrency("GBP")).toEqual([]);
    expect(providersForCurrency("INR")).toEqual(["razorpay"]);
    expect(providersForCurrency("NPR")).toEqual(["khalti", "esewa"]);
    expect(providersForCurrency("USD")).toEqual(["stripe"]);
  });

  it("opens organizer checkout only where a market provider serves it", () => {
    expect(organizerCheckoutProvidersForCurrency("INR")).toEqual(["razorpay"]);
    expect(organizerCheckoutProvidersForCurrency("npr"))
      .toEqual(["khalti", "esewa"]);
    expect(organizerCheckoutProvidersForCurrency("AUD")).toEqual(["stripe"]);
    // No legacy Catch Stripe fallback for a currency no market uses.
    expect(organizerCheckoutProvidersForCurrency("GBP")).toEqual([]);
    const opens = {INR: true, NPR: true, AUD: true, USD: true, GBP: false,
      EUR: false, XYZ: false};
    for (const [currency, open] of Object.entries(opens)) {
      expect(opensOrganizerCheckout(currency), currency).toBe(open);
    }
  });
});
