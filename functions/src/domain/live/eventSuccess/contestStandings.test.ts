import assert from "node:assert/strict";
import test from "node:test";
import {
  advancingEntries, combinedMark, DecidedMatch, poolTable, rankByScore,
} from "./contestStandings";

const played = (a: string, b: string, x: number, y: number): DecidedMatch => ({
  entryIds: [a, b], scores: [x, y],
  winnerEntryId: x === y ? null : x > y ? a : b,
});
const order = (rows: ReturnType<typeof poolTable>) =>
  rows.map((row) => row.entryId);

test("two level entries are split by their own match, not the margin", () => {
  const table = poolTable(["a", "b", "c", "d"], [
    played("a", "b", 9, 11), played("a", "c", 11, 0), played("a", "d", 11, 0),
    played("b", "c", 5, 11), played("b", "d", 11, 9), played("c", "d", 11, 9),
  ]);
  // Three entries won two each and beat each other once: margin decides.
  assert.deepEqual(order(table), ["a", "b", "c", "d"]);
  const pair = poolTable(["a", "b", "c"], [
    played("a", "b", 9, 11), played("a", "c", 11, 0), played("b", "c", 0, 0),
  ]);
  assert.deepEqual(order(pair), ["b", "a", "c"]);
});

test("entries nothing separates keep the draw's order and say so", () => {
  const table = poolTable(["a", "b", "c"], [
    played("a", "b", 11, 5), played("b", "c", 11, 5), played("c", "a", 11, 5),
  ]);
  assert.deepEqual(order(table), ["a", "b", "c"]);
  assert.ok(table.every((row) => row.separatedByDraw));
});

test("a walkover counts as a win and adds no score", () => {
  const [first] = poolTable(["a", "b"], [
    {entryIds: ["a", "b"], scores: null, winnerEntryId: "a"},
  ]);
  assert.deepEqual([first.entryId, first.points, first.scored], ["a", 2, 0]);
});

test("pool winners go first, and pools of different sizes compare fairly", () => {
  const small = poolTable(["a", "b", "c"], [
    played("a", "b", 11, 1), played("a", "c", 11, 1), played("b", "c", 11, 9),
  ]);
  const large = poolTable(["w", "x", "y", "z"], [
    played("w", "x", 11, 9), played("w", "y", 11, 9), played("w", "z", 11, 9),
    played("x", "y", 11, 9), played("x", "z", 11, 9), played("y", "z", 11, 9),
  ]);
  assert.deepEqual(advancingEntries([large, small], 2), ["a", "w", "x", "b"]);
  // The next entry in the pool takes a withdrawn one's place.
  assert.deepEqual(
    advancingEntries([large, small], 1, new Set(["a"])), ["w", "b"]);
});

test("judges' marks average, and equal scores share a place", () => {
  assert.equal(combinedMark([]), null);
  assert.equal(combinedMark([7, 8, 8]), 7.67);
  assert.deepEqual(rankByScore([
    {entryId: "a", score: 7}, {entryId: "b", score: 9}, {entryId: "c", score: 9},
    {entryId: "d", score: 3},
  ]), [
    {entryId: "b", place: 1}, {entryId: "c", place: 1},
    {entryId: "a", place: 3}, {entryId: "d", place: 4},
  ]);
});
