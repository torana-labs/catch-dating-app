import type {CommercialTerms} from "../../generated/contracts/commercialTerms";
import {homeCurrency} from "../config/money";

/**
 * The owner's 30 Oct 2026 decision on Catch's commercial terms
 * (catch-knowledge decisions/2026-10-30-membership-money-flow-and-commercial-terms.md).
 * The Admin console offers it as a starting draft while platform terms are
 * unsaved; nothing reads it at payment time. An operator still reviews the
 * preview and saves it with a reason, so the server records who applied it.
 *
 * Catch is not merchant of record, so nothing is deducted at source for any
 * purpose; the commission is billed to the host afterwards. The owner decided
 * on 31 Dec 2026 that GST sits inside the fee and the cap: Catch holds no
 * GSTIN yet, and nothing is added on top once it does.
 *
 * The decision is in the home currency Catch bills hosts in (the market
 * catalog's default country's): the cap and the tools-only fee are amounts
 * in it.
 */
export const ownerDecisionCommercialTerms: Readonly<CommercialTerms> = {
  currency: homeCurrency,
  commission: {
    rateBasisPoints: 500,
    // 10,000 in the home currency: the owner's cap per host per cycle.
    capMinor: 1_000_000,
    cycleDays: 30,
    cycleAnchor: "trialEnd",
    base: "netOfRefunds",
    taxTreatment: "inclusive",
  },
  trial: {days: 30, anchor: "firstEvent"},
  toolsOnly: {feeMinor: 500_000},
  gatewayFeeBearer: "host",
  purposes: {
    eventAdmission: {countsTowardCommission: true, atSourceFeeBasisPoints: 0},
    formFee: {countsTowardCommission: true, atSourceFeeBasisPoints: 0},
    hostMembership: {countsTowardCommission: true, atSourceFeeBasisPoints: 0},
  },
};

export const ownerDecisionCommercialTermsReason =
  "Owner decision 2026-10-30: membership money flow and commercial terms";
