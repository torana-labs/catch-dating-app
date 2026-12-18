import assert from "node:assert/strict";
import test from "node:test";
import {formatSupport, providersForCountry, recommendProviders} from
  "./paymentsCatalog";

test("a country's providers come from the providers' own countries", () => {
  assert.deepEqual(providersForCountry("IN"), ["razorpay"]);
  assert.deepEqual(providersForCountry("NP"), ["khalti", "esewa"]);
  assert.deepEqual(providersForCountry("US"), ["stripe"]);
  assert.deepEqual(providersForCountry("ZZ"), []);
});

test("a format's support follows the provider's abilities", () => {
  assert.deepEqual(formatSupport("membership", "razorpay"),
    {level: "full", limits: []});
  // Khalti has no automatic renewal: members pay each period.
  assert.deepEqual(formatSupport("membership", "khalti"),
    {level: "limited", limits: [{ability: "recurring", value: "prepaid"}]});
  // eSewa refunds are made by the organizer in eSewa, then confirmed.
  assert.deepEqual(formatSupport("ticket", "esewa"),
    {level: "limited", limits: [{ability: "refund", value: "manual"}]});
  assert.equal(formatSupport("ticket", "khalti").level, "full");
});

test("the best-fitting provider for an organizer type comes first", () => {
  // A club wants memberships and tickets: Khalti refunds by API, so it
  // fits better than eSewa, though neither renews automatically.
  const nepal = recommendProviders("NP", "club");
  assert.deepEqual(nepal.map((fit) => fit.provider), ["khalti", "esewa"]);
  assert.deepEqual(nepal[0], {provider: "khalti", full: ["ticket"],
    limited: ["membership"], unsupported: []});
  assert.deepEqual(recommendProviders("IN", "venue")[0].full,
    ["ticket", "classPack", "membership"]);
});
