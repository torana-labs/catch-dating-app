import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {entryMembers, planEntryGroups} from "./entryGroups";

const team = (name: string, size: number) => Array.from({length: size},
  (_, index) => ({uid: `${name}${index}`, arrivalGroup: name}));
const alone = (count: number) => Array.from({length: count},
  (_, index) => ({uid: `solo${index}`, arrivalGroup: null}));

test("people who come alone fill part-teams before making a new one", () => {
  const sizes = (...guests: Parameters<typeof planEntryGroups>[0][]) =>
    planEntryGroups(guests.flat(), 4).unitSizes;
  assert.deepEqual(sizes(team("a", 3), alone(1)), [4]);
  assert.deepEqual(sizes(team("a", 3), team("b", 3), alone(2)), [4, 4]);
  assert.deepEqual(sizes(team("a", 3), team("b", 3), alone(3)), [3, 3, 3]);
  // Two pairs stay two teams, even though they would fit in one.
  assert.deepEqual(sizes(team("a", 2), team("b", 2), alone(4)), [4, 4]);
  assert.deepEqual(sizes(team("a", 2), team("b", 2)), [2, 2]);
  assert.deepEqual(sizes(team("a", 4), alone(1)), [4, 1]);
  assert.deepEqual(sizes(alone(9)), [3, 3, 3]);
  assert.deepEqual(sizes([]), []);
});

test("no mix of teams and people is ever split, merged or left out", () => {
  let seed = 7;
  const random = (limit: number) => {
    seed = seed * 48271 % 2147483647;
    return seed % limit;
  };
  for (let run = 0; run < 500; run++) {
    const max = 2 + random(5);
    const teams = Array.from({length: random(9)}, (_, index) =>
      team(`t${index}`, 1 + random(max)));
    const guests = [...teams.flat(), ...alone(random(25))];
    const {unitSizes, anchorUidsByGroupIndex} = planEntryGroups(guests, max);
    assert.equal(unitSizes.reduce((sum, size) => sum + size, 0),
      guests.length);
    assert.ok(unitSizes.every((size) => size >= 1 && size <= max));
    assert.deepEqual(unitSizes, [...unitSizes].sort((a, b) => b - a));
    const pinned = Object.entries(anchorUidsByGroupIndex);
    assert.equal(pinned.length, teams.length);
    for (const [index, uids] of pinned) {
      assert.ok(uids.length <= unitSizes[Number(index)]);
      assert.equal(new Set(uids.map((uid) => uid.replace(/\d$/u, ""))).size, 1);
    }
  }
});

test("someone who books again after losing their place comes alone", () => {
  const row = (uid: string, day: number, patch: object = {}) => ({uid,
    status: "registered" as const, arrivalGroup: "Juniper",
    registeredAt: Timestamp.fromMillis(day), ...patch});
  const names = (rows: ReturnType<typeof row>[]) =>
    entryMembers(rows, 2).get("juniper")?.map(({uid}) => uid);
  assert.deepEqual(names([row("late", 3), row("asha", 1), row("dev", 2)]),
    ["asha", "dev"]);
  assert.deepEqual(names([row("asha", 1, {status: "cancelled"}),
    row("dev", 2), row("late", 3, {arrivalGroup: " juniper "})]),
  ["dev", "late"]);
  // A booking for two takes two places.
  assert.deepEqual(names([row("asha", 1, {partySize: 2}), row("dev", 2)]),
    ["asha"]);
});

test("places held for people without an account stay free", () => {
  const plan = planEntryGroups([{uid: "asha", arrivalGroup: "Juniper",
    heldPlaces: 1}, {uid: "dev", heldPlaces: 1}, ...alone(2)], 2);
  // Juniper and Dev's booking are full; the other two make a pair.
  assert.deepEqual(plan.unitSizes, [2, 1, 1]);
  assert.deepEqual(Object.values(plan.anchorUidsByGroupIndex),
    [["asha"], ["dev"]]);
});
