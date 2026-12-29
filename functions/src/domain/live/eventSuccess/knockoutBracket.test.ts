import assert from "node:assert/strict";
import test from "node:test";
import {avoidPoolRematches, knockoutBracket} from "./knockoutBracket";

test("every size has one final, one match per beaten entry and no gaps", () => {
  for (let count = 0; count <= 70; count += 1) {
    const matches = knockoutBracket(count, {thirdPlace: false});
    assert.equal(matches.length, Math.max(0, count - 1), `${count} entries`);
    const seeds = matches.flatMap((match) =>
      match.sides.flatMap((side) => "seed" in side ? side.seed : []));
    if (count > 1) {
      assert.deepEqual(seeds.sort((a, b) => a - b),
        Array.from({length: count}, (_, seed) => seed));
      assert.deepEqual(matches.filter((match) => match.loserPlace === 2)
        .map((match) => match.id), [matches[matches.length - 1].id]);
    }
    const known = new Set<string>();
    for (const match of matches) {
      for (const side of match.sides) {
        if ("fromContestId" in side) assert.ok(known.delete(side.fromContestId));
      }
      known.add(match.id);
    }
  }
});

test("the strongest rest first and can only meet at the end", () => {
  const first = knockoutBracket(6, {thirdPlace: false})
    .filter((match) => match.roundIndex === 0).map((match) => match.sides);
  assert.deepEqual(first, [
    [{seed: 3}, {seed: 4}], [{seed: 2}, {seed: 5}],
  ]);
});

test("third place is played only when two semi-finals have losers", () => {
  const third = (count: number) => knockoutBracket(count, {thirdPlace: true})
    .filter((match) => match.isThirdPlace);
  assert.equal(third(3).length, 0);
  assert.deepEqual(third(4)[0].sides, [
    {fromContestId: "knockout-0-0", takes: "loser"},
    {fromContestId: "knockout-0-1", takes: "loser"},
  ]);
  assert.equal(third(5).length, 1);
});

test("entries from one pool are kept apart in the first round", () => {
  const poolOf = new Map([["a1", 0], ["a2", 0], ["b1", 1], ["b2", 1]]);
  const placeOf = new Map([["a1", 0], ["b1", 0], ["a2", 1], ["b2", 1]]);
  // As seeded, a1 would face a2 and b1 would face b2.
  assert.deepEqual(
    avoidPoolRematches(["a1", "b1", "b2", "a2"], poolOf, placeOf),
    ["a1", "b1", "a2", "b2"]);
});
