import assert from "node:assert/strict";
import test from "node:test";
import {safetySource} from "./safetySource";

test("a block or report is kept wherever it came from", () => {
  assert.equal(safetySource(" chat "), "chat");
  for (const unknown of ["a newer screen", "organizer", "", null, undefined]) {
    assert.equal(safetySource(unknown), "profile");
  }
});
