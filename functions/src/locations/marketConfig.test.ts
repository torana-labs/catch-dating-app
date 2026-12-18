import assert from "node:assert/strict";
import test from "node:test";
import {currencyMinorUnitExponent} from "./marketConfig";

test("currency decimal places come from the market catalog", () => {
  assert.equal(currencyMinorUnitExponent("INR"), 2);
  assert.equal(currencyMinorUnitExponent("NPR"), 2);
  assert.equal(currencyMinorUnitExponent("JPY"), 0);
  // A currency the catalog does not list has no decimal places to use.
  assert.equal(currencyMinorUnitExponent("XYZ"), null);
});
