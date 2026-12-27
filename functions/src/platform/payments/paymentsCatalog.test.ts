import assert from "node:assert/strict";
import test from "node:test";
import {contractFile} from "../testing/contractFixtures";
import {isTransferPayee, providersForCountry, referenceLooksRight,
  type TransferRail, transferQrPayload, transferRailsForCountry} from
  "./paymentsCatalog";
import {paymentsCatalog} from "../generated/paymentsCatalog";

test("a country's providers come from the providers' own countries", () => {
  assert.deepEqual(providersForCountry("IN"), ["razorpay"]);
  assert.deepEqual(providersForCountry("NP"), ["khalti", "esewa"]);
  assert.deepEqual(providersForCountry("US"), ["stripe"]);
  assert.deepEqual(providersForCountry("ZZ"), []);
});

test("a country's transfer methods come from the methods' own countries",
  () => {
    assert.deepEqual(transferRailsForCountry("IN"), ["upi"]);
    assert.deepEqual(transferRailsForCountry("NP"), ["nepalQr"]);
    assert.deepEqual(transferRailsForCountry("US"), []);
  });

test("a UPI QR is built from the organizer's UPI ID, never by hand", () => {
  // The Host app builds the same text and is tested against the same cases.
  const {cases} = contractFile<{cases: Array<{rail: TransferRail;
    payee: string; payeeName: string; amountMinor: number; currency: string;
    note: string; payload: string | null}>}>(
      "parity/transfer_qr_vectors.json");
  assert.ok(cases.length > 0);
  for (const {rail, payload, ...input} of cases) {
    assert.equal(transferQrPayload(rail, input), payload);
  }
});

test("references get a soft check where the rail has a pattern", () => {
  assert.equal(referenceLooksRight("upi", " 412345678901 "), true);
  assert.equal(referenceLooksRight("upi", "T2312181234"), false);
  assert.equal(referenceLooksRight("payId", "anything"), null);
  assert.equal(isTransferPayee("payId", "payments@riverside.example"), true);
  assert.equal(isTransferPayee("nepalQr", "anything"), false);
});

test("an organizer's own QR is shown again as it is", () => {
  const payee = paymentsCatalog.transferRails.nepalQr.payee.example;
  const input = {payee, payeeName: "Lantern Lane", amountMinor: 50000,
    currency: "NPR", note: "Trivia night"};
  assert.equal(transferQrPayload("nepalQr", input), payee);
  assert.equal(transferQrPayload("nepalQr",
    {...input, payee: "https://pay.riverside.example"}), null);
});
