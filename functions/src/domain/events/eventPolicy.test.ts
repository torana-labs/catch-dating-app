import assert from "node:assert/strict";
import test from "node:test";
import type {EventDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {
  cohortIds,
  EventPolicyBundleDocument,
  assertFillPricing,
  assertPolicyAllowsSignup,
  currentListPrice,
  signupPolicyDecision,
  quotePriceInPaise,
  attendeeRefundInPaise,
  normalizePolicy,
  initialPolicyFromTerms,
} from "./eventPolicy";

test("a private event gets its first policy from capacity and price", () => {
  // Future private schema permits this partial record; current type is rich.
  const event = {
    publicationState: "private",
    setupRevision: 1,
    capacityLimit: 24,
    priceInPaise: 0,
  } as unknown as EventDocument;
  const resolved = initialPolicyFromTerms(event);
  assert.equal(resolved.admission.capacityLimit, 24);
  assert.equal(resolved.pricing.basePriceInPaise, 0);
});

test("normalizePolicy derives cancellation applicability from price", () => {
  assert.equal(normalizePolicy({
    ...policy("strict"),
    pricing: {
      ...policy("strict").pricing,
      basePriceInPaise: 0,
    },
  }).cancellation.policyId, "notApplicable");

  assert.equal(normalizePolicy({
    ...policy("notApplicable"),
    pricing: {
      ...policy("notApplicable").pricing,
      basePriceInPaise: 25000,
    },
  }).cancellation.policyId, "standard");
});

test("a guest gets everything back until the cutoff, then nothing", () => {
  const startTimeMillis = Date.parse("2026-05-10T12:00:00.000Z");
  const cutoffHours = {flexible: 6, standard: 24, strict: 72} as const;
  for (const [id, hours] of Object.entries(cutoffHours)) {
    const refundAt = (nowMillis: number) => attendeeRefundInPaise({
      policy: policy(id as keyof typeof cutoffHours),
      paidAmountInPaise: 40000,
      startTimeMillis,
      nowMillis,
    });
    const cutoff = startTimeMillis - hours * 60 * 60 * 1000;
    assert.equal(refundAt(cutoff), 40000, `${id} at its cutoff`);
    assert.equal(refundAt(cutoff + 1), 0, `${id} just after`);
  }
});

test("quotePriceInPaise includes same-cohort waitlist demand", () => {
  assert.equal(
    quotePriceInPaise({
      policy: {
        ...policy("standard"),
        pricing: {
          basePriceInPaise: 25000,
          cohortAdjustmentsInPaise: {},
          demandPricingRules: [{
            pricedCohortId: cohortIds.menInterestedInWomen,
            balancingCohortId: cohortIds.womenInterestedInMen,
            stepAdjustmentInPaise: 10000,
            maxAdjustmentInPaise: 30000,
            freeSkew: 1,
            demandStep: 1,
          }],
        },
      },
      cohortId: cohortIds.menInterestedInWomen,
      roster: {
        bookedCountsByCohort: {
          [cohortIds.menInterestedInWomen]: 2,
          [cohortIds.womenInterestedInMen]: 2,
        },
        waitlistedCountsByCohort: {
          [cohortIds.menInterestedInWomen]: 3,
        },
        totalBooked: 4,
      },
    }),
    55000
  );
});

const earlyBird = {stepInPaise: 10000, maxIncreaseInPaise: 25000,
  placesPerStep: 10};
const withPricing = (
  pricing: Partial<EventPolicyBundleDocument["pricing"]>
): EventPolicyBundleDocument => ({...policy("standard"), pricing: {
  ...policy("standard").pricing, basePriceInPaise: 50000, ...pricing}});

test("early-bird pricing is kept only where it can apply", () => {
  const stored = (pricing: Partial<EventPolicyBundleDocument["pricing"]>) =>
    normalizePolicy(withPricing(pricing)).pricing;
  assert.deepEqual(stored({fillPricing: earlyBird}).fillPricing, earlyBird);
  // Off, it leaves no trace, so older events read and hash as they did.
  assert.equal("fillPricing" in stored({}), false);
  assert.equal("fillPricing" in stored({fillPricing: null}), false);
  assert.equal("fillPricing" in stored({fillPricing: earlyBird,
    basePriceInPaise: 0}), false);
  assert.equal("fillPricing" in stored({fillPricing: {...earlyBird,
    placesPerStep: 0}}), false);
});

test("the current price counts held pairs and falls as places free up", () => {
  const event = (counts: object) => ({capacityLimit: 40, priceInPaise: 50000,
    eventPolicy: withPricing({fillPricing: earlyBird}), ...counts,
  }) as unknown as EventDocument;
  assert.deepEqual(currentListPrice(event({bookedCount: 9})),
    {priceInPaise: 50000, risesAsPlacesFill: true});
  assert.deepEqual(currentListPrice(event({bookedCount: 9,
    crossPathsPairHeldCount: 1})),
  {priceInPaise: 60000, risesAsPlacesFill: true});
  // At the maximum the price has nowhere left to go.
  assert.deepEqual(currentListPrice(event({bookedCount: 30})),
    {priceInPaise: 75000, risesAsPlacesFill: false});
  // Nor does it when the next step is past the last place.
  assert.deepEqual(currentListPrice({...event({bookedCount: 3}),
    capacityLimit: 10} as EventDocument),
  {priceInPaise: 50000, risesAsPlacesFill: false});
  assert.deepEqual(currentListPrice(event({bookedCount: 10})).priceInPaise -
    currentListPrice(event({bookedCount: 9})).priceInPaise, 10000);
});

test("a host's early-bird numbers must make sense together", () => {
  const refusal = (pricing: Partial<EventPolicyBundleDocument["pricing"]>) =>
    () => assertFillPricing(withPricing(pricing));
  assert.doesNotThrow(refusal({fillPricing: earlyBird}));
  assert.doesNotThrow(refusal({fillPricing: null}));
  assert.throws(refusal({fillPricing: earlyBird, demandPricingRules: [{
    pricedCohortId: cohortIds.menInterestedInWomen,
    balancingCohortId: cohortIds.womenInterestedInMen,
    stepAdjustmentInPaise: 1, maxAdjustmentInPaise: 1, freeSkew: 0,
    demandStep: 1}]}), /not both/u);
  assert.throws(refusal({fillPricing: {...earlyBird,
    maxIncreaseInPaise: 9999}}), /at least one step/u);
  assert.throws(refusal({fillPricing: earlyBird,
    basePriceInPaise: 99_990_000}), /highest allowed/u);
});

test("manual approval policy blocks direct signup until host approval", () => {
  const requestPolicy: EventPolicyBundleDocument = {
    ...policy("standard"),
    admission: {
      ...policy("standard").admission,
      format: "manualApproval",
      manualApprovalRequired: true,
      waitlistPolicy: {mode: "manualReview", offerWindowMinutes: 0},
    },
  };
  const roster = {
    bookedCountsByCohort: {},
    waitlistedCountsByCohort: {},
    totalBooked: 0,
  };

  assert.throws(
    () => assertPolicyAllowsSignup({
      policy: requestPolicy,
      cohortId: cohortIds.menInterestedInWomen,
      gender: "man",
      roster,
    }),
    /Request to join/
  );
  assert.doesNotThrow(() => assertPolicyAllowsSignup({
    policy: requestPolicy,
    cohortId: cohortIds.menInterestedInWomen,
    gender: "man",
    roster,
    hasHostApproval: true,
  }));
});

test("reserved pair capacity stays separate from general admission", () => {
  const pairPolicy: EventPolicyBundleDocument = {
    ...policy("standard"),
    admission: {
      ...policy("standard").admission,
      capacityLimit: 10,
      crossPathsPairInventory: {
        enabled: true,
        reservedPairCapacity: 2,
        holdDurationMinutes: 15,
      },
    },
  };
  const roster = {
    bookedCountsByCohort: {},
    waitlistedCountsByCohort: {},
    totalBooked: 8,
    crossPathsPairHeldCount: 0,
    crossPathsPairConfirmedCount: 0,
  };
  assert.throws(
    () => assertPolicyAllowsSignup({
      policy: pairPolicy,
      cohortId: cohortIds.menInterestedInWomen,
      gender: "man",
      roster,
    }),
    /General admission is full/
  );
  assert.doesNotThrow(() => assertPolicyAllowsSignup({
    policy: pairPolicy,
    cohortId: cohortIds.menInterestedInWomen,
    gender: "man",
    roster,
    admissionMode: "crossPathsPair",
  }));
  assert.throws(
    () => assertPolicyAllowsSignup({
      policy: pairPolicy,
      cohortId: cohortIds.menInterestedInWomen,
      gender: "man",
      roster: {
        ...roster,
        crossPathsPairHeldCount: 2,
        totalBooked: 10,
      },
      admissionMode: "crossPathsPair",
    }),
    /event is now full|pair spot is not available/
  );
});

function policy(
  policyId: EventPolicyBundleDocument["cancellation"]["policyId"]
): EventPolicyBundleDocument {
  return {
    version: 1,
    admission: {
      format: "open",
      capacityLimit: 20,
      waitlistPolicy: {mode: "rankedOffer", offerWindowMinutes: 20},
      inviteRequired: false,
      membershipRequired: false,
      manualApprovalRequired: false,
      privateAccessPolicy: {
        mode: "none",
        inviteCodeHint: null,
        privateLinkEnabled: false,
      },
      cohortCapacityLimits: {},
      balancedRatioPolicy: null,
    },
    pricing: {
      basePriceInPaise: 40000,
      cohortAdjustmentsInPaise: {},
      demandPricingRules: [],
    },
    cancellation: {policyId},
    settlement: {hostPayoutTiming: "afterEventCompletion"},
  };
}


test("membership does not waive per-event review or capacity", () => {
  const gated = policy("standard");
  gated.admission.membershipRequired = true;
  gated.admission.manualApprovalRequired = true;
  const roster = {
    totalBooked: 0,
    bookedCountsByCohort: {},
    waitlistedCountsByCohort: {},
  };
  assert.throws(
    () =>
      assertPolicyAllowsSignup({
        policy: gated,
        cohortId: "menInterestedInWomen",
        gender: "man",
        roster,
        hasActiveCommunityMembership: true,
      }),
    /Request to join/
  );
  assert.throws(
    () =>
      assertPolicyAllowsSignup({
        policy: gated,
        cohortId: "menInterestedInWomen",
        gender: "man",
        roster: {...roster, totalBooked: 20},
        hasActiveCommunityMembership: true,
        hasHostApproval: true,
      }),
    /now full/
  );
  gated.admission.membershipRequired = false;
  gated.admission.format = "membersOnly";
  assert.throws(
    () =>
      assertPolicyAllowsSignup({
        policy: gated,
        cohortId: "menInterestedInWomen",
        gender: "man",
        roster,
        hasHostApproval: true,
      }),
    /Approved community membership/
  );
});

test("typed decisions preserve membership and review precedence", () => {
  const gated = policy("standard");
  gated.admission.membershipRequired = true;
  gated.admission.manualApprovalRequired = true;
  const params = {policy: gated, cohortId: "menInterestedInWomen",
    gender: "man" as const,
    roster: {totalBooked: 20, bookedCountsByCohort: {},
      waitlistedCountsByCohort: {}}};
  assert.deepEqual(signupPolicyDecision({...params, hasHostApproval: true}),
    {allowed: false, reason: "membershipRequired"});
  assert.deepEqual(signupPolicyDecision({...params,
    hasActiveCommunityMembership: true}),
  {allowed: false, reason: "reviewRequired"});
  assert.deepEqual(signupPolicyDecision({...params, hasHostApproval: true,
    hasActiveCommunityMembership: true}), {allowed: false, reason: "full"});
  assert.deepEqual(signupPolicyDecision({...params, hasHostApproval: true,
    hasActiveCommunityMembership: true,
    roster: {...params.roster, totalBooked: 0}}), {allowed: true});
});

test("grants cannot waive invite, cohort or balance restrictions", () => {
  const gated = policy("standard");
  gated.admission.membershipRequired = true;
  gated.admission.inviteRequired = true;
  const params = {policy: gated, cohortId: "menInterestedInWomen",
    gender: "man" as const,
    hasActiveCommunityMembership: true,
    roster: {totalBooked: 2, bookedCountsByCohort: {menInterestedInWomen: 2},
      bookedCountsByGender: {man: 2},
      waitlistedCountsByCohort: {}}};
  assert.deepEqual(signupPolicyDecision(params),
    {allowed: false, reason: "inviteRequired"});
  gated.admission.cohortCapacityLimits = {menInterestedInWomen: 2};
  assert.deepEqual(signupPolicyDecision({...params, hasValidInvite: true}),
    {allowed: false, reason: "cohortCapacityUnavailable"});
  gated.admission.cohortCapacityLimits = {};
  gated.admission.format = "balancedRatio";
  gated.admission.balancedRatioPolicy = {leftCohortId: "menInterestedInWomen",
    rightCohortId: "womenInterestedInMen", maxSkew: 1,
    openingBufferPerCohort: 1, outOfRatioCohortPolicy: "manualReview"};
  assert.deepEqual(signupPolicyDecision({...params, hasValidInvite: true}),
    {allowed: false, reason: "balanceUnavailable"});
});


test("member review exemption retains other admission gates", () => {
  const gated = policy("standard");
  gated.admission.manualApprovalRequired = true;
  gated.admission.approvedMembersSkipReview = true;
  const input = {policy: gated, cohortId: "menInterestedInWomen",
    gender: "man" as const,
    roster: {totalBooked: 0, bookedCountsByCohort: {},
      waitlistedCountsByCohort: {}}};
  assert.deepEqual(signupPolicyDecision(input),
    {allowed: false, reason: "reviewRequired"});
  const member = {...input, hasActiveCommunityMembership: true};
  assert.deepEqual(signupPolicyDecision(member), {allowed: true});
  assert.deepEqual(signupPolicyDecision({...member,
    roster: {...input.roster, totalBooked: 20}}),
  {allowed: false, reason: "full"});
  gated.admission.inviteRequired = true;
  assert.deepEqual(signupPolicyDecision(member),
    {allowed: false, reason: "inviteRequired"});
  gated.admission.inviteRequired = false;
  gated.admission.cohortCapacityLimits = {menInterestedInWomen: 0};
  assert.deepEqual(signupPolicyDecision(member),
    {allowed: false, reason: "cohortCapacityUnavailable"});
});
