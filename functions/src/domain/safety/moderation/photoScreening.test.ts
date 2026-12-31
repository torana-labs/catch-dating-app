import assert from "node:assert/strict";
import test from "node:test";
import {severityOf} from "./photoScreening";

test("a certain finding is refused, a likely one is looked at", () => {
  assert.equal(severityOf(["UNLIKELY", "VERY_LIKELY", "LIKELY"]), "block");
  assert.equal(severityOf(["VERY_UNLIKELY", "LIKELY"]), "flag");
  assert.equal(severityOf(["POSSIBLE", "UNKNOWN"]), "allow");
});
