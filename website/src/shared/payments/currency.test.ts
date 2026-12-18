import {describe, expect, it} from "vitest";
import {paymentCurrencyCode} from "./currency";

describe("paymentCurrencyCode", () => {
  it("accepts any ISO 4217 code the server sends, never a symbol", () => {
    expect(paymentCurrencyCode("NPR")).toBe(true);
    expect(paymentCurrencyCode("INR")).toBe(true);
    expect(paymentCurrencyCode("inr")).toBe(false);
    expect(paymentCurrencyCode("₹")).toBe(false);
    expect(paymentCurrencyCode(null)).toBe(false);
  });
});
