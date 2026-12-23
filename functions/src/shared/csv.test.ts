import assert from "node:assert/strict";
import test from "node:test";
import {csvField} from "./csv";

test("CSV fields defuse spreadsheet formulas and quote separators", () => {
  assert.equal(csvField("=HYPERLINK(1)"), "'=HYPERLINK(1)");
  assert.equal(csvField("+1,2"), "\"'+1,2\"");
  assert.equal(csvField("-12.50"), "-12.50");
  assert.equal(csvField("say \"hi\""), "\"say \"\"hi\"\"\"");
});
