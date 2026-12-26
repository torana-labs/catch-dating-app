import {describe, expect, it} from "vitest";
import {
  confirmationsSatisfied,
  draftFromPolicy,
  replacementFromDraft,
  requiredConfirmations,
  routeChoices,
  routingDiff,
  type RoutingPolicy,
} from "./paymentRoutingForm";

const oauth = (mode: "test" | "live") => ({route: "razorpayOAuth" as const, mode,
  currency: "INR", merchantCountry: "IN"});
const routeOptions: NonNullable<RoutingPolicy["routeOptions"]> = [
  {route: "razorpayOAuth", moneyFlow: "hostCollected", providerLabels: ["Razorpay"],
    currency: "INR", merchantCountry: "IN"},
  {route: "razorpayRoute", moneyFlow: "platformSplit", providerLabels: ["Razorpay"],
    currency: "INR", merchantCountry: "IN"},
];
const policy: RoutingPolicy = {policyId: "app", organizerId: null, revision: 4,
  formFee: oauth("live"), eventAdmission: oauth("live"), hostMembership: null,
  updatedAtMillis: 1, routeOptions};

describe("payment routing form", () => {
  it("sets the membership route to test without touching tickets or forms", () => {
    const draft = {...draftFromPolicy(policy),
      hostMembership: {route: "razorpayOAuth" as const, mode: "test" as const}};
    expect(replacementFromDraft(policy, draft)).toEqual({action: "replace",
      organizerId: null, expectedRevision: 4, formFee: oauth("live"),
      eventAdmission: oauth("live"), hostMembership: oauth("test")});
    expect(routingDiff(policy, draft).filter((row) => row.changed)).toEqual([{
      purpose: "hostMembership", field: "Host memberships", before: "Off",
      after: "Host collects (organizer's Razorpay) · test", changed: true}]);
    expect(requiredConfirmations(policy, draft)).toEqual([]);
  });

  it("keeps an unchanged null and an unsupported route exactly as stored", () => {
    const stripe = {route: "stripeConnectDirect" as const, mode: "test" as const,
      currency: "USD", merchantCountry: "US"};
    const stored = {...policy, eventAdmission: stripe};
    const payload = replacementFromDraft(stored, draftFromPolicy(stored));
    expect(payload.eventAdmission).toEqual(stripe);
    expect(payload.hostMembership).toBeNull();
  });

  it("asks for typed confirmation before live, a split or off", () => {
    const testPolicy = {...policy, formFee: oauth("test"), eventAdmission: oauth("test")};
    const draft = {...draftFromPolicy(testPolicy),
      eventAdmission: {route: "razorpayOAuth" as const, mode: "live" as const},
      hostMembership: {route: "razorpayRoute" as const, mode: "test" as const},
      formFee: {route: "off" as const, mode: "test" as const}};
    const confirmations = requiredConfirmations(testPolicy, draft);
    expect(confirmations.map((entry) => entry.phrase)).toEqual([
      "event tickets live", "form fees off", "host memberships split"]);
    expect(confirmationsSatisfied(confirmations, {})).toBe(false);
    expect(confirmationsSatisfied(confirmations, {
      "eventAdmission.live": " Event Tickets Live ",
      "formFee.off": "form fees off",
      "hostMembership.split": "host memberships split",
    })).toBe(true);
    expect(replacementFromDraft(testPolicy, draft).formFee).toEqual({route: "disabled"});
  });

  it("warns that the first policy replaces per-connection form fees", () => {
    const empty: RoutingPolicy = {policyId: "app", organizerId: null, revision: 0,
      formFee: null, eventAdmission: null, hostMembership: null, updatedAtMillis: null,
      routeOptions};
    const draft = {...draftFromPolicy(empty),
      hostMembership: {route: "razorpayOAuth" as const, mode: "test" as const}};
    expect(routingDiff(empty, draft).find((row) => row.purpose === "formFee"))
      .toMatchObject({changed: true, after: "Off"});
    expect(requiredConfirmations(empty, draft).map((entry) => entry.phrase))
      .toEqual(["form fees off"]);
    const keep = {...draft, formFee: {route: "razorpayOAuth" as const, mode: "live" as const}};
    expect(requiredConfirmations(empty, keep).map((entry) => entry.phrase))
      .toEqual(["form fees live"]);
    expect(replacementFromDraft(empty, keep)).toMatchObject({expectedRevision: 0,
      formFee: oauth("live"), eventAdmission: null, hostMembership: oauth("test")});
  });

  it("saves a market's route in that market's currency and country", () => {
    const nepal: RoutingPolicy = {policyId: "market_NP", organizerId: null,
      countryIsoCode: "NP", revision: 0, formFee: null, eventAdmission: null,
      hostMembership: null, updatedAtMillis: null, routeOptions: [{
        route: "nepalDirect", moneyFlow: "hostCollected",
        providerLabels: ["Khalti", "eSewa"], currency: "NPR", merchantCountry: "NP"}]};
    expect(routeChoices(nepal)).toEqual([{value: "off", label: "Off"},
      {value: "nepalDirect", label: "Host collects (organizer's Khalti or eSewa)"}]);
    const draft = {...draftFromPolicy(nepal),
      eventAdmission: {route: "nepalDirect" as const, mode: "live" as const}};
    const direct = {route: "nepalDirect", mode: "live", currency: "NPR",
      merchantCountry: "NP"};
    expect(replacementFromDraft(nepal, draft)).toEqual({action: "replace",
      organizerId: null, countryIsoCode: "NP", expectedRevision: 0,
      formFee: null, eventAdmission: direct, hostMembership: null});
    // The first market policy replaces the default there, so every purpose
    // left off is confirmed as off.
    expect(routingDiff(nepal, draft).find((row) => row.purpose === "formFee"))
      .toMatchObject({before: "Same as the default for every market", after: "Off"});
    expect(requiredConfirmations(nepal, draft).map((entry) => entry.phrase))
      .toEqual(["event tickets live", "form fees off", "host memberships off"]);
  });

  it("keeps a route the server no longer offers and never invents a market", () => {
    const older = {...policy, routeOptions: undefined};
    expect(routeChoices(older)).toEqual([{value: "off", label: "Off"}]);
    expect(draftFromPolicy(older).formFee.route).toBe("unsupported");
    expect(replacementFromDraft(older, draftFromPolicy(older)))
      .toMatchObject({formFee: oauth("live"), eventAdmission: oauth("live")});
  });
});
