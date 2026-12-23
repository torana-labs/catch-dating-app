import {describe, expect, it} from "vitest";
import {currencySymbol, formatCompactHomeAmount, formatHomeAmount, formatMinorAmount, homeCurrency} from "./money";

describe("money from the market catalog", () => {
  it("formats each currency with its own symbol, decimals and grouping", () => {
    expect(formatMinorAmount(16_000_000, "INR")).toBe("₹1,60,000");
    expect(formatMinorAmount(150_050, "INR")).toBe("₹1,500.50");
    expect(formatMinorAmount(49_950, "NPR")).toBe("Rs 499.50");
    expect(formatMinorAmount(-3_850_000, "INR")).toBe("−₹38,500");
    expect(formatMinorAmount(150_050, "INR", {whole: true})).toBe("₹1,501");
  });

  it("names an unlisted currency by its code", () => {
    expect(currencySymbol("XTS")).toBe("XTS ");
  });

  it("reads bills in the catalog's default country's currency", () => {
    expect(homeCurrency).toBe("INR");
    expect(formatHomeAmount(1_000_000)).toBe("₹10,000");
    expect(formatCompactHomeAmount(39_000_000)).toBe("₹3.9L");
    expect(formatCompactHomeAmount(-15_000_000)).toBe("−₹1.5L");
  });
});
