import assert from "node:assert/strict";
import test from "node:test";
import {currencyForCountry, currencyMinorUnitExponent} from "./marketConfig";

test("currency decimal places come from the market catalog", () => {
  assert.equal(currencyMinorUnitExponent("INR"), 2);
  assert.equal(currencyMinorUnitExponent("NPR"), 2);
  assert.equal(currencyMinorUnitExponent("JPY"), 0);
  // A currency the catalog does not list has no decimal places to use.
  assert.equal(currencyMinorUnitExponent("XYZ"), null);
});

test("a country's currency comes from its markets", () => {
  assert.equal(currencyForCountry("NP"), "NPR");
  assert.equal(currencyForCountry("AU"), "AUD");
  assert.equal(currencyForCountry("ZZ"), null);
});
