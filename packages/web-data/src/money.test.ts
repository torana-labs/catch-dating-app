import {describe, expect, it} from "vitest";
import {currencySymbol, fieldCurrency, formatCompactHomeAmount, formatHomeAmount, formatHomeMicros, formatMinorAmount, homeCurrency,
  isFreePrice, majorAmount, parseMajorAmount} from "./money";

describe("money from the market catalog", () => {
  it("formats each currency with its own symbol, decimals and grouping", () => {
    expect(formatMinorAmount(16_000_000, "INR")).toBe("₹1,60,000");
    expect(formatMinorAmount(49_950, "INR")).toBe("₹499.50");
    expect(formatMinorAmount(49_950, "NPR")).toBe("Rs 499.50");
    expect(formatMinorAmount(150_000_00, "USD")).toBe("$150,000");
    // Yen has no minor unit: 500 is ¥500, not ¥5.
    expect(formatMinorAmount(500, "JPY")).toBe("¥500");
    expect(formatMinorAmount(-3_850_000, "INR")).toBe("−₹38,500");
    expect(formatMinorAmount(150_050, "INR", {whole: true})).toBe("₹1,501");
  });

  it("names a currency the catalog lacks by its code", () => {
    expect(currencySymbol("XTS")).toBe("XTS ");
    expect(formatMinorAmount(1_050, "CHF")).toBe("CHF 10.50");
  });

  it("reads bills in the catalog's default country's currency", () => {
    expect(homeCurrency).toBe("INR");
    expect(formatHomeAmount(1_000_000)).toBe("₹10,000");
    expect(formatCompactHomeAmount(39_000_000)).toBe("₹3.9L");
    expect(formatCompactHomeAmount(-15_000_000)).toBe("−₹1.5L");
    expect(formatHomeMicros(115_000)).toBe("₹0.115");
    expect(formatHomeMicros(1_000_000)).toBe("₹1.00");
  });

  it("decides free from the price, whatever the label says, and from the label only when that is all there is", () => {
    expect(isFreePrice({isFree: true, priceLabel: "No charge"})).toBe(true);
    // A hidden price is never given away, even by its label.
    expect(isFreePrice({isFree: false, priceLabel: "Free"})).toBe(false);
    for (const priceLabel of ["Free", " free ", "₹0", "Rs. 0", "0 INR", "INR 0.00"]) expect(isFreePrice({priceLabel})).toBe(true);
    for (const priceLabel of ["Free RSVP", "₹10", "₹1,000", "From ₹0", ""]) expect(isFreePrice({priceLabel})).toBe(false);
  });

  it("reads a typed amount and writes one back", () => {
    expect(parseMajorAmount("1,499.50", "INR")).toBe(149_950);
    expect(parseMajorAmount("500", "JPY")).toBe(500);
    expect(parseMajorAmount("4.999", "INR")).toBeNull();
    expect(parseMajorAmount("free", "INR")).toBeNull();
    expect(majorAmount(49_950, "INR")).toBe("499.5");
  });

  it("tells a money field its sign, decimals and grouping", () => {
    expect(fieldCurrency("INR")).toEqual({symbol: "₹", decimals: 2, lakhs: true});
    expect(fieldCurrency("USD")).toMatchObject({decimals: 2, lakhs: false});
  });
});
