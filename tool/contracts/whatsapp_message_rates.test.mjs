import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import test from "node:test";
import {fileURLToPath} from "node:url";
import {assertWhatsappMessageRateCatalog} from "./generate_schema_contracts.mjs";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const catalog = () => JSON.parse(fs.readFileSync(path.join(root,
  "contracts/catalogs/whatsapp_message_rates.json"), "utf8"));

test("the stored WhatsApp price list is one that can charge", () => {
  assert.doesNotThrow(() => assertWhatsappMessageRateCatalog(catalog()));
});

test("a price list that could charge a wrong amount never builds", () => {
  const next = (change) => {
    const value = catalog();
    change(value);
    return () => assertWhatsappMessageRateCatalog(value);
  };
  const day = "2027-01-01";
  // A newer list goes first; the same date twice, or last, is ambiguous.
  const later = {...catalog().versions[0], version: day, effectiveFrom: day};
  assert.doesNotThrow(next((value) => value.versions.unshift(later)));
  assert.throws(next((value) => value.versions.push(later)), /newest first/u);
  assert.throws(next((value) => value.versions.unshift(value.versions[0])), /newest first/u);
  // Rupees where millionths belong, a missing price and a missing market.
  assert.throws(next((value) => {
    value.versions[0].markets.IN.utility = 0.115;
  }), /IN needs a price/u);
  assert.throws(next((value) => {
    delete value.versions[0].markets.AE.marketing;
  }), /AE needs a price/u);
  assert.throws(next((value) => {
    delete value.versions[0].markets.IN;
  }), /no price for IN/u);
  assert.throws(next((value) => {
    value.currency = "USD";
  }), /identity/u);
});
