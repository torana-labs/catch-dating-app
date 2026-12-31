import {expect, it} from "vitest";
import {homeCurrency} from "../config/money";
import {ownerDecisionCommercialTerms} from "./commercialTermsDecision";

it("the owner's terms are in the catalog's home currency, which is INR", () => {
  expect(ownerDecisionCommercialTerms.currency).toBe(homeCurrency);
  expect(ownerDecisionCommercialTerms.currency).toBe("INR");
  // A 10,000 cap and a 5,000 tools-only fee, in minor units.
  expect(ownerDecisionCommercialTerms.commission.capMinor).toBe(1_000_000);
  expect(ownerDecisionCommercialTerms.toolsOnly.feeMinor).toBe(500_000);
  // GST sits inside both; nothing is added on top.
  expect(ownerDecisionCommercialTerms.commission.taxTreatment).toBe("inclusive");
});
