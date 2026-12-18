import assert from "node:assert/strict";
import test from "node:test";
import {collectionMethodsForCountry, formatSupport, isTransferPayee,
  providersForCountry, recommendProviders, referenceLooksRight,
  transferQrPayload, transferRailsForCountry} from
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

test("a country's collection methods come from its providers and rails",
  () => {
    assert.deepEqual(collectionMethodsForCountry("IN"), {
      providerCheckout: ["razorpay"], paymentLink: true,
      localTransfer: ["upi"], cash: true});
    assert.deepEqual(collectionMethodsForCountry("NP").localTransfer,
      ["nepalQr"]);
    // No rail is listed for the United States: links and cash still work.
    assert.deepEqual(transferRailsForCountry("US"), []);
  });

test("a UPI QR is built from the organizer's UPI ID, never by hand", () => {
  assert.equal(transferQrPayload("upi", {payee: "riverside@okbank",
    payeeName: "Riverside Run Club", amountMinor: 49900, currency: "INR",
    note: "Sunday 10K"}),
  "upi://pay?pa=riverside%40okbank&pn=Riverside%20Run%20Club&am=499.00" +
    "&cu=INR&tn=Sunday%2010K");
  assert.equal(transferQrPayload("upi", {payee: "not a upi id",
    payeeName: "x", amountMinor: 100, currency: "INR", note: ""}), null);
  // Nepal organizers upload their own QR; Catch builds none.
  assert.equal(transferQrPayload("nepalQr", {payee: "x", payeeName: "x",
    amountMinor: 100, currency: "NPR", note: ""}), null);
});

test("references get a soft check where the rail has a pattern", () => {
  assert.equal(referenceLooksRight("upi", " 412345678901 "), true);
  assert.equal(referenceLooksRight("upi", "T2312181234"), false);
  assert.equal(referenceLooksRight("payId", "anything"), null);
  assert.equal(isTransferPayee("payId", "payments@riverside.example"), true);
  assert.equal(isTransferPayee("nepalQr", "anything"), false);
});
