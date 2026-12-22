import {describe, expect, it} from "vitest";
import {
  countriesForCurrency,
  providersForCurrency,
  splitProviderForCurrency,
  usesLegacyCatchStripe,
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

  it("finds the split provider the server finds", () => {
    expect(splitProviderForCurrency("INR")).toBe("razorpay");
    expect(splitProviderForCurrency("NPR")).toBeNull();
    expect(splitProviderForCurrency("AUD")).toBe("stripe");
    expect(splitProviderForCurrency("USD")).toBe("stripe");
    expect(splitProviderForCurrency("GBP")).toBeNull();
  });

  it("uses legacy Catch Stripe everywhere but India, as before", () => {
    const before = {INR: false, NPR: true, AUD: true, USD: true, GBP: true};
    for (const [currency, legacy] of Object.entries(before)) {
      expect(usesLegacyCatchStripe(currency), currency).toBe(legacy);
    }
  });
});
