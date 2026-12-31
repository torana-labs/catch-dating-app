import assert from "node:assert/strict";
import test from "node:test";
import {scheduleContests} from "./contestSchedule";

const contest = (id: string, entryIds: string[], after: string[] = []) =>
  ({id, entryIds, after});
const base = {
  fixed: [], resourceUnitIds: ["c1", "c2"], from: 0, contestMs: 10,
  changeoverMs: 2,
};

test("contests share the courts and nobody plays two at once", () => {
  const placed = scheduleContests({...base, contests: [
    contest("ab", ["a", "b"]), contest("ac", ["a", "c"]),
    contest("cd", ["c", "d"]),
  ]});
  assert.deepEqual(placed.map(({id, startsAt}) => [id, startsAt]),
    [["ab", 0], ["cd", 0], ["ac", 12]]);
});

test("a contest waits for the ones that feed it", () => {
  const placed = scheduleContests({...base, contests: [
    contest("final", [], ["s1", "s2"]), contest("s1", ["a", "b"]),
    contest("s2", ["c", "d"]),
  ]});
  assert.deepEqual(placed.at(-1),
    {id: "final", resourceUnitId: "c1", startsAt: 12, endsAt: 22});
});

test("one that has begun keeps its court, and later ones move around it", () => {
  const placed = scheduleContests({...base, from: 30, contests: [
    contest("cd", ["c", "d"]), contest("ac", ["a", "c"]),
  ], fixed: [{
    id: "ab", entryIds: ["a", "b"], resourceUnitId: "c1", startsAt: 25,
    endsAt: 35,
  }]});
  assert.deepEqual(placed.map(({id, resourceUnitId, startsAt}) =>
    [id, resourceUnitId, startsAt]), [["cd", "c2", 30], ["ac", "c1", 42]]);
});

test("a promised time and a chosen court hold, and others fill the wait", () => {
  const placed = scheduleContests({...base, contests: [
    {...contest("ab", ["a", "b"]), notBefore: 40, onlyOn: "c2"},
    contest("cd", ["c", "d"]),
  ]});
  assert.deepEqual(placed.map(({id, resourceUnitId, startsAt}) =>
    [id, resourceUnitId, startsAt]), [["cd", "c1", 0], ["ab", "c2", 40]]);
});
