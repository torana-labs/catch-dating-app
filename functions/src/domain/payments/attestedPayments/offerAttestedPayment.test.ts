import assert from "node:assert/strict";
import test from "node:test";
import {
  type OfferForAttested, offerAttestedMethod, offerTransferRail,
  pendingOfferAttestedPayment,
} from "./offerAttestedPayment";

const snapshot = {eventPaymentRevision: 3, eventPaymentHash: "c".repeat(64),
  expectedAmountMinor: 50_000, currency: "INR"};

function offer(paymentSnapshot: Partial<OfferForAttested["paymentSnapshot"]>,
  overrides: Partial<OfferForAttested> = {}): OfferForAttested {
  return {offerId: "offer-lakeside-1", generation: 2,
    organizerId: "org-riverside", eventId: "event-sunrise-5k",
    contactId: "contact-asha", applicationId: "application-asha",
    paymentSnapshot: {...snapshot, collectionMode: "reusablePage",
      ...paymentSnapshot}, ...overrides};
}

test("an offer's transfer names the organizer's rail, else the country's " +
  "only one", () => {
  assert.equal(offerTransferRail("IN", "upi"), "upi");
  assert.equal(offerTransferRail("AU", "payId"), "payId");
  // A default rail the country does not offer falls back to its only rail.
  assert.equal(offerTransferRail("IN", "nepalQr"), "upi");
  assert.equal(offerTransferRail("NP", null), "nepalQr");
  assert.equal(offerTransferRail("NP", "swift"), "nepalQr");
  // No catalog rails, an unknown country, or none at all.
  assert.equal(offerTransferRail("US", null), null);
  assert.equal(offerTransferRail("US", "upi"), null);
  assert.equal(offerTransferRail("ZZ", "upi"), null);
  assert.equal(offerTransferRail(null, "upi"), null);
});

test("payment links and transfers are attested; checkout and free offers " +
  "are not", () => {
  assert.equal(offerAttestedMethod(offer({}).paymentSnapshot), "paymentLink");
  assert.equal(offerAttestedMethod(offer({collectionMode: "personalRequest"})
    .paymentSnapshot), "paymentLink");
  assert.equal(offerAttestedMethod(offer({
    collectionMode: "manualInstructions"}).paymentSnapshot),
  "localTransfer");
  // A stored collection method wins over the mode.
  assert.equal(offerAttestedMethod(offer({collectionMode: "catchCheckout",
    collectionMethod: "localTransfer"}).paymentSnapshot), "localTransfer");
  for (const paymentSnapshot of [{collectionMode: "catchCheckout"},
    {collectionMode: null}, {currency: null}, {expectedAmountMinor: 0},
    {expectedAmountMinor: null}]) {
    assert.equal(offerAttestedMethod(offer(paymentSnapshot).paymentSnapshot),
      null);
  }
});

test("a payment-link offer's evidence becomes a payment-link reference",
  () => {
    const input = pendingOfferAttestedPayment({offer: offer({}),
      evidenceReference: "PL-2231", countryIsoCode: "IN", rail: "upi",
      recordedByUid: "host-meera"});
    assert.deepEqual(input, {offerId: "offer-lakeside-1", generation: 2,
      organizerId: "org-riverside", eventId: "event-sunrise-5k",
      contactId: "contact-asha", responseId: null, countryIsoCode: "IN",
      method: "paymentLink", rail: null,
      reference: {kind: "paymentLink", value: "PL-2231"},
      amountMinor: 50_000, currency: "INR", termsRevision: 3,
      termsHash: "c".repeat(64), recordedByUid: "host-meera", note: null});
  });

test("a transfer offer's evidence names its rail and the form response",
  () => {
    const input = pendingOfferAttestedPayment({offer: offer(
      {collectionMode: "manualInstructions"}, {sourceKind: "formResponse",
        applicationId: "response-asha"}),
    evidenceReference: "412345678901", countryIsoCode: "IN", rail: "upi",
    recordedByUid: "host-meera"});
    assert.equal(input?.method, "localTransfer");
    assert.equal(input?.rail, "upi");
    assert.deepEqual(input?.reference,
      {kind: "transfer", value: "412345678901"});
    assert.equal(input?.responseId, "response-asha");
  });

test("checkout and currency-less offers build no record", () => {
  for (const paymentSnapshot of [{collectionMode: "catchCheckout"},
    {collectionMethod: "providerCheckout"}, {collectionMode: null},
    {currency: null}]) {
    assert.equal(pendingOfferAttestedPayment({offer: offer(paymentSnapshot),
      evidenceReference: "PL-2231", countryIsoCode: "IN", rail: null,
      recordedByUid: "host-meera"}), null);
  }
});
