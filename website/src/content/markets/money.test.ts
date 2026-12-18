import {describe, expect, it} from "vitest";
import {formatMinorAmount} from "./money";

describe("formatMinorAmount", () => {
  it("formats from the market catalog: symbol, decimals and grouping", () => {
    expect(formatMinorAmount(12_000_000, "INR")).toBe("₹1,20,000");
    expect(formatMinorAmount(49_950, "INR")).toBe("₹499.50");
    expect(formatMinorAmount(49_950, "NPR")).toBe("Rs 499.50");
    expect(formatMinorAmount(150_000_00, "USD")).toBe("$150,000");
    // Yen has no minor unit: 500 is ¥500, not ¥5.
    expect(formatMinorAmount(500, "JPY")).toBe("¥500");
  });

  it("falls back to the code for a currency the catalog lacks", () => {
    expect(formatMinorAmount(1_050, "CHF")).toBe("CHF 10.50");
  });
});
