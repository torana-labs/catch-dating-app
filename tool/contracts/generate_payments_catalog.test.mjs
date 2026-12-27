import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import test from "node:test";
import {outputs, schemaErrors} from "./generate_payments_catalog.mjs";
import {repoRoot} from "../lib/market_catalog.mjs";
import {
  paymentsCatalogErrors,
  readPaymentsCatalog,
} from "../lib/payments_catalog.mjs";

const catalog = readPaymentsCatalog();
const clone = () => structuredClone(catalog);

test("the committed catalog passes its schema and cross-record rules", () => {
  assert.deepEqual(schemaErrors(catalog), []);
  assert.deepEqual(paymentsCatalogErrors(catalog), []);
});

test("every generated copy is current", () => {
  for (const output of outputs(catalog)) {
    assert.equal(fs.readFileSync(path.join(repoRoot, output.path), "utf8"),
      output.content, output.path);
  }
});

test("a provider serves only markets.json countries", () => {
  const value = clone();
  value.providers.khalti.countries = ["NP", "ZZ"];
  assert.deepEqual(paymentsCatalogErrors(value),
    ["khalti: country ZZ is not in markets.json."]);
});

test("formats need real abilities and organizer types match the contract",
  () => {
    const value = clone();
    value.formats.ticket.needs = {refund: ["api", "teleport"]};
    value.formats.classPack.built = true;
    delete value.organizerTypes.brand;
    value.organizerTypes.guild = ["ticket", "raffle"];
    assert.deepEqual(paymentsCatalogErrors(value).sort(), [
      "classPack: a built format needs a payment purpose.",
      "organizerTypes.guild: unknown format raffle.",
      "organizerTypes: brand has no recommendation.",
      "organizerTypes: guild is not an organizer type.",
      "ticket: no provider has refund teleport.",
    ]);
  });

test("the schema rejects an unknown provider or ability value", () => {
  const value = clone();
  value.providers.paypal = value.providers.stripe;
  value.providers.stripe = {...value.providers.stripe,
    abilities: {...value.providers.stripe.abilities, refund: "never"}};
  assert.ok(schemaErrors(value).length >= 2);
});

test("transfer rails run in real countries and build QRs safely", () => {
  const value = clone();
  value.transferRails.payId.countries = ["AU", "ZZ"];
  value.transferRails.upi.qr.uriTemplate = "upi://pay?am={amount}&x={secret}";
  value.transferRails.upi.payee.example = "no-at-sign";
  value.transferRails.nepalQr.payee = null;
  value.transferRails.nepalQr.qr = {kind: "generated",
    uriTemplate: "pay://{payee}"};
  assert.deepEqual(paymentsCatalogErrors(value).sort(), [
    "nepalQr: a generated QR needs a payee.",
    "payId: country ZZ is not in markets.json.",
    "upi: a generated QR must name {payee}.",
    "upi: the payee example does not match its pattern.",
    "upi: unknown QR placeholder {secret}.",
  ]);
});
