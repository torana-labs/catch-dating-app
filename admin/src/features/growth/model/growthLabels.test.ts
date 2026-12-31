import {describe, expect, it} from "vitest";
import {compactHomeAmount, homeAmount} from "./growthLabels";

describe("Growth amounts", () => {
  it("shortens large sums and keeps small ones whole", () => {
    expect(homeAmount(1_950_000)).toBe("₹19,500");
    expect(compactHomeAmount(39_000_000)).toBe("₹3.9L");
    expect(compactHomeAmount(3_800_000)).toBe("₹38k");
    expect(compactHomeAmount(90_000)).toBe("₹900");
  });
});
