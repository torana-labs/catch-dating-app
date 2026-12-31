import assert from "node:assert/strict";
import test from "node:test";
import {hostResponseDueAt, median, workingMinutesBetween} from "./replyTime";

const at = (local: string) => Date.parse(`${local}+05:30`);

test("a lead is due nine working hours on, Monday to Saturday, 9:00 to 18:00 India time", () => {
  for (const [accepted, due] of [
    ["2026-10-19T08:00:00", "2026-10-19T18:00:00"],
    ["2026-10-19T09:00:00", "2026-10-19T18:00:00"],
    ["2026-10-19T12:30:00", "2026-10-20T12:30:00"],
    ["2026-10-19T18:00:00", "2026-10-20T18:00:00"],
    ["2026-10-19T23:00:00", "2026-10-20T18:00:00"],
    ["2026-10-23T17:00:00", "2026-10-24T17:00:00"],
    ["2026-10-24T17:00:00", "2026-10-26T17:00:00"],
    ["2026-10-24T18:00:00", "2026-10-26T18:00:00"],
    ["2026-10-25T09:00:00", "2026-10-26T18:00:00"],
    ["2026-10-25T23:59:59", "2026-10-26T18:00:00"],
    // Milliseconds, the year end, a leap day and a public holiday, which is
    // an ordinary working day.
    ["2026-12-31T17:59:59.999", "2027-01-01T17:59:59.999"],
    ["2028-02-28T17:00:00", "2028-02-29T17:00:00"],
    ["2027-01-25T12:00:00", "2027-01-26T12:00:00"],
  ]) assert.equal(hostResponseDueAt(at(accepted)), at(due), accepted);
  const invalid = [NaN, Infinity, -1, 0.5, 8.64e15, Number.MAX_SAFE_INTEGER];
  for (const value of invalid) assert.equal(hostResponseDueAt(value), null);
});

test("reply time counts only working hours", () => {
  const minutes = (from: string, to: string) => workingMinutesBetween(at(from), at(to));
  assert.equal(minutes("2026-10-19T10:00:00", "2026-10-19T11:30:00"), 90);
  assert.equal(minutes("2026-10-19T17:00:00", "2026-10-20T10:00:00"), 120);
  // Saturday evening to Monday morning: Sunday and both nights are closed.
  assert.equal(minutes("2026-10-24T20:00:00", "2026-10-26T09:15:00"), 15);
  assert.equal(minutes("2026-10-25T10:00:00", "2026-10-25T12:00:00"), 0);
  assert.equal(minutes("2026-10-19T11:00:00", "2026-10-19T10:00:00"), 0);
});

test("the usual time is the middle one", () => {
  assert.equal(median([]), null);
  assert.equal(median([500, 10, 30]), 30);
  assert.equal(median([10, 20, 30, 500]), 25);
});
