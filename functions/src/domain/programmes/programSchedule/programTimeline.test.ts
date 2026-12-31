import assert from "node:assert/strict";
import test from "node:test";
import {
  groupFunctionsByDay,
  orderFunctions,
  requireMillis,
  type ProgramFunctionLike,
} from "./programTimeline";

function fn(
  functionId: string,
  partial?: Partial<ProgramFunctionLike>,
): ProgramFunctionLike {
  return {
    functionId,
    name: functionId,
    startsAt: 1_000_000,
    endsAt: 2_000_000,
    venueName: "Venue",
    status: "scheduled",
    revision: 1,
    ...partial,
  };
}

test("orderFunctions sorts by startsAt and keeps ties stable", () => {
  const input = [
    fn("a", {startsAt: 10}),
    fn("b", {startsAt: 5}),
    fn("c", {startsAt: 10}),
    fn("d", {startsAt: 1}),
  ];
  assert.deepEqual(orderFunctions(input).map((f) => f.functionId),
    ["d", "b", "a", "c"]);
  // The input array is left untouched.
  assert.deepEqual(input.map((f) => f.functionId), ["a", "b", "c", "d"]);
});

const KOLKATA = "Asia/Kolkata";

test("groupFunctionsByDay buckets by the program timezone", () => {
  const functions = [
    // 2026-05-02 09:30 IST.
    fn("brunch", {startsAt: Date.UTC(2026, 4, 2, 4, 0)}),
    // 2026-05-01 15:30 IST.
    fn("mehendi", {startsAt: Date.UTC(2026, 4, 1, 10, 0)}),
    // 2026-05-02 00:30 IST — same Kolkata day as brunch.
    fn("sangeet", {startsAt: Date.UTC(2026, 4, 1, 19, 0)}),
  ];
  assert.deepEqual(groupFunctionsByDay(functions, KOLKATA), [
    {
      dayKey: "2026-05-01",
      label: "Friday, May 1, 2026",
      functions: [functions[1]],
    },
    {
      dayKey: "2026-05-02",
      label: "Saturday, May 2, 2026",
      functions: [functions[2], functions[0]],
    },
  ]);
});

test("groupFunctionsByDay shifts boundaries with the timezone", () => {
  const functions = [
    fn("a", {startsAt: Date.UTC(2026, 4, 1, 19, 0)}),
    fn("b", {startsAt: Date.UTC(2026, 4, 2, 4, 0)}),
  ];
  const groups = groupFunctionsByDay(functions, "America/Los_Angeles");
  // Both instants land on 2026-05-01 in Pacific Daylight Time.
  assert.equal(groups.length, 1);
  assert.equal(groups[0].dayKey, "2026-05-01");
  assert.deepEqual(groups[0].functions.map((f) => f.functionId),
    ["a", "b"]);
});

test("invalid millisecond inputs fail fast", () => {
  for (const bad of [-1, NaN, Infinity, 0.5]) {
    assert.throws(() => requireMillis(bad, "now"), RangeError);
  }
});
