import assert from "node:assert/strict";
import {test} from "node:test";
import {paymentsCatalog} from "../../../platform/generated/paymentsCatalog";
import {readTransferDetails} from "./transferDetails";

const ownQr = paymentsCatalog.transferRails.nepalQr.payee.example;

function read(localTransfer: unknown, extra: Partial<
  Parameters<typeof readTransferDetails>[0]> = {}) {
  const db = {collection: (name: string) => ({doc: (id: string) => ({
    get: async () => ({data: () =>
      name === "organizerEventSetupDefaults" && id === "org-1" ?
        {preferences: {collectionMethods: {
          paymentLink: {enabled: false, url: null}, localTransfer,
          cash: {enabled: false}}}} : undefined})})})} as unknown as
    FirebaseFirestore.Firestore;
  return readTransferDetails({db, organizerId: "org-1",
    organizerName: "Lantern Lane", eventName: "Trivia night",
    amountMinor: 85000, currency: "INR", instructions: null, ...extra});
}

test("a UPI ID comes with a QR for the offer's exact amount", async () => {
  const details = await read({enabled: true, rail: "upi",
    payee: "lanternlane@okbank"}, {instructions: " Add your name. "});
  assert.deepEqual(details?.payee,
    {label: "UPI ID", value: "lanternlane@okbank"});
  assert.equal(details?.method, "UPI");
  assert.equal(details?.instructions, "Add your name.");
  assert.match(details?.qrText ?? "", /^upi:\/\/pay\?pa=lanternlane%40okbank/u);
  assert.match(details?.qrText ?? "", /am=850\.00&cu=INR/u);
});

test("the organizer's own QR is shown again and never as text", async () => {
  const details = await read({enabled: true, rail: "nepalQr", payee: ownQr},
    {currency: "NPR"});
  assert.equal(details?.payee, null);
  assert.equal(details?.qrText, ownQr);
});

test("a method off, unknown or for other money leaves the instructions",
  async () => {
    for (const transfer of [
      {enabled: false, rail: "upi", payee: "lanternlane@okbank"},
      {enabled: true, rail: "retired", payee: "lanternlane@okbank"},
      {enabled: true, rail: "upi", payee: "not an address"},
      {enabled: true, rail: "nepalQr", payee: ownQr},
      null,
    ]) {
      const details = await read(transfer, {instructions: "Pay by bank."});
      assert.equal(details?.method, null);
      assert.equal(details?.qrText, null);
      assert.equal(details?.instructions, "Pay by bank.");
      assert.equal(await read(transfer), null);
    }
  });
