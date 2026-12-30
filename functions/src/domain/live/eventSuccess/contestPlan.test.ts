import assert from "node:assert/strict";
import test from "node:test";
import {
  ContestPlan, ContestPlanInput, planContests,
  PlannedContest, SavedContest,
} from "./contestPlan";
import type {ContestProgression} from "../../formats/eventRunSettings";

const MINUTE = 60_000;
const ids = (count: number) =>
  Array.from({length: count}, (_, index) => `e${index}`);

/** Matches last fifteen minutes here, with three between them. */
type Untimed<T> = T extends {matchMinutes: number} ?
  Omit<T, "matchMinutes" | "changeoverMinutes"> : T;
type Shape = Untimed<ContestProgression>;

function input(
  shape: Shape, count: number, courts = 2,
  overrides: Partial<ContestPlanInput> = {}
): ContestPlanInput {
  return {
    progression: shape.kind === "turns" ? shape :
      {...shape, matchMinutes: 15, changeoverMinutes: 3},
    entries: ids(count).map((id) => ({id})),
    resourceUnitIds: Array.from({length: courts}, (_, i) => `court-${i + 1}`),
    startsAt: 0, endsAt: 72 * 60 * MINUTE, now: 0,
    saved: [], knockoutSeeds: null,
    ...overrides,
  };
}

/** Repeatable numbers, so a failing event can be run again by its seed. */
function random(seed: number): (below: number) => number {
  let state = seed + 1;
  return (below) => {
    state = Math.imul(state ^ (state >>> 15), 0x2c1b3c6d) + 0x9e3779b9 | 0;
    const mixed = Math.imul(state ^ (state >>> 13), 0x297a2d39);
    return ((mixed ^ (mixed >>> 16)) >>> 0) % below;
  };
}

function assertNobodyIsInTwoPlaces(plan: ContestPlan, label: string): void {
  const timed = plan.contests.filter((contest) => contest.startsAt !== null);
  const lanes = new Map<string, PlannedContest[]>();
  for (const contest of timed) {
    for (const lane of [
      contest.resourceUnitId!,
      ...contest.sides.flatMap((side) => side.entryId ?? []),
    ]) lanes.set(lane, [...lanes.get(lane) ?? [], contest]);
  }
  for (const [lane, contests] of lanes) {
    contests.sort((a, b) => a.startsAt! - b.startsAt!);
    contests.slice(1).forEach((next, index) => assert.ok(
      next.startsAt! >= contests[index].endsAt!,
      `${label}: ${lane} is double-booked`
    ));
  }
}

/** Plays a whole event, saving results the way the server will. */
function playThrough(
  progression: Shape, count: number, courts: number, seed: number
): {plan: ContestPlan; left: Set<string>} {
  const roll = random(seed);
  const label = `${progression.kind}, ${count} entries, ${courts} courts, ` +
    `seed ${seed}`;
  const saved = new Map<string, SavedContest>();
  const left = new Set<string>();
  let knockoutSeeds: string[] | null = null;
  let now = 0;
  for (let step = 0; step < 5000; step += 1) {
    const plan = planContests(input(progression, count, courts, {
      entries: ids(count).map((id) => ({id, withdrawn: left.has(id)})),
      now, saved: [...saved.values()], knockoutSeeds,
    }));
    assert.deepEqual(plan.problems, [], label);
    assertNobodyIsInTwoPlaces(plan, label);
    const save = (contest: PlannedContest, change: Partial<SavedContest>) =>
      saved.set(contest.id, {
        ...contest, entryIds: contest.sides.flatMap((side) =>
          side.entryId ?? []), ...change,
      } as SavedContest);
    for (const contest of plan.contests) {
      const before = saved.get(contest.id);
      if (before !== undefined && before.status !== "called") {
        assert.equal(contest.winnerEntryId, before.winnerEntryId, label);
        assert.equal(contest.startsAt, before.startsAt, label);
      }
      if (contest.status === "walkover") save(contest, {});
    }
    const next = plan.contests
      .filter((contest) => ["scheduled", "called"].includes(contest.status))
      .sort((a, b) => a.startsAt! - b.startsAt!)[0];
    if (next === undefined) {
      assert.ok(plan.contests.every((contest) =>
        ["final", "walkover", "cancelled"].includes(contest.status)), label);
      return {plan, left};
    }
    if (next.stage === "knockout") knockoutSeeds ??= plan.knockoutSeeds;
    now = Math.max(now, next.startsAt!);
    // Some leave halfway through; most matches end early or late.
    if (roll(12) === 0) {
      left.add(`e${roll(count)}`);
      continue;
    }
    if (next.status === "scheduled" && roll(2) === 0) {
      save(next, {status: "called"});
      continue;
    }
    const scores = next.sides.map(() => roll(4));
    if (next.stage === "knockout" && scores[0] === scores[1]) scores[0] += 1;
    const winner = next.stage === "turn" || scores[0] === scores[1] ? null :
      next.sides[scores[0] > scores[1] ? 0 : 1].entryId;
    const endsAt = next.startsAt! + (5 + roll(20)) * MINUTE;
    save(next, {status: "final", scores, winnerEntryId: winner, endsAt});
  }
  throw new Error(`${label}: never finished`);
}

test("knockouts of every size end with one winner, whoever drops out", () => {
  for (let count = 2; count <= 33; count += 1) {
    for (const courts of [1, 3, 8]) {
      const {plan, left} = playThrough(
        {kind: "knockout", thirdPlace: count % 2 === 0}, count, courts,
        count * 100 + courts);
      const winners = plan.placings.filter((entry) => entry.place === 1);
      // Only when both finalists have left is there nobody to win.
      if (winners.length !== 1) assert.ok(left.size >= 2);
      assert.ok(winners.length <= 1);
      const placed = plan.placings.map((entry) => entry.entryId);
      assert.equal(new Set(placed).size, placed.length);
    }
  }
});

test("pools then a knockout end with one winner over many shapes", () => {
  let decided = 0;
  let events = 0;
  for (const count of [6, 7, 8, 11, 16, 17, 24, 32]) {
    for (const [poolSize, advancePerPool] of [[4, 1], [4, 2], [5, 2]]) {
      for (const courts of [1, 4]) {
        const progression = {
          kind: "poolsThenKnockout" as const, poolSize, advancePerPool,
          thirdPlace: courts === 4,
        };
        const smallest = Math.floor(count / Math.ceil(count / poolSize));
        if (smallest <= advancePerPool) continue;
        events += 1;
        const {plan} = playThrough(progression, count, courts, count + courts);
        const winners = plan.placings.filter((entry) => entry.place === 1);
        assert.ok(winners.length <= 1);
        decided += winners.length;
      }
    }
  }
  assert.ok(decided >= events - 2, `${decided} of ${events}`);
});

test("everyone in a pool meets once, and pools never mix", () => {
  const plan = planContests(input({kind: "pools", poolSize: 4}, 10, 3));
  assert.deepEqual(plan.pools.map((pool) => pool.length), [3, 3, 4]);
  const met = plan.contests.map((contest) =>
    contest.sides.map((side) => side.entryId).sort().join());
  assert.equal(new Set(met).size, 6 + 3 + 3);
  assert.equal(plan.contests.length, 12);
  assertNobodyIsInTwoPlaces(plan, "pools");
});

test("the knockout is on the timetable before anyone knows who is in it", () => {
  const plan = planContests(input(
    {kind: "poolsThenKnockout", poolSize: 4, advancePerPool: 2,
      thirdPlace: true}, 8, 4));
  const knockout = plan.contests.filter(({stage}) => stage === "knockout");
  assert.equal(knockout.length, 4);
  assert.ok(knockout.every((contest) =>
    contest.status === "waiting" && contest.startsAt !== null));
  const poolsEnd = Math.max(...plan.contests
    .filter(({stage}) => stage === "pool").map((contest) => contest.endsAt!));
  assert.ok(knockout.every((contest) => contest.startsAt! >= poolsEnd));
  // The final comes last, by itself, on the main court.
  const final = knockout.find((contest) => contest.id === "knockout-1-0")!;
  assert.equal(final.resourceUnitId, "court-1");
  assert.ok(knockout.every((contest) =>
    contest === final || contest.endsAt! <= final.startsAt!));
});

test("a team that leaves frees its turn, and later teams move up", () => {
  const turns = {kind: "turns" as const, turnMinutes: 5, changeoverMinutes: 1};
  const plan = planContests(input(turns, 3, 1, {
    entries: [{id: "e0"}, {id: "e1", withdrawn: true}, {id: "e2"}],
  }));
  assert.deepEqual(plan.contests.map(({status, startsAt}) =>
    [status, startsAt]),
  [["scheduled", 0], ["cancelled", null], ["scheduled", 6 * MINUTE]]);
  const {plan: done} = playThrough(turns, 15, 1, 4);
  assert.ok(done.placings.length > 0);
});

test("a plan that can't work says why", () => {
  const problem = (change: Partial<ContestPlanInput>, count = 8) =>
    planContests(input({kind: "knockout", thirdPlace: false}, count, 2, change))
      .problems.map(({message}) => message);
  assert.deepEqual(problem({}, 1), ["Matches need at least two entries."]);
  assert.deepEqual(problem({resourceUnitIds: []}), ["Add at least one court."]);
  assert.deepEqual(problem({endsAt: 60 * MINUTE}),
    ["This needs 9 more minutes than the event has."]);
  assert.deepEqual(planContests(input({
    kind: "poolsThenKnockout", poolSize: 4, advancePerPool: 2,
    thirdPlace: false,
  }, 5)).problems.map(({message}) => message),
  ["With 5 entries, one pool would hold only 2. Change the pool size or how " +
    "many go through."]);
});

test("a corrected result can't quietly change a match that has begun", () => {
  const knockout = {kind: "knockout" as const, thirdPlace: false};
  const begun = (winnerEntryId: string): SavedContest[] => [
    {id: "knockout-0-0", status: "final", entryIds: ["e0", "e3"],
      resourceUnitId: "court-1", startsAt: 0, endsAt: 10, scores: [1, 0],
      winnerEntryId},
    {id: "knockout-0-1", status: "final", entryIds: ["e1", "e2"],
      resourceUnitId: "court-2", startsAt: 0, endsAt: 10, scores: [1, 0],
      winnerEntryId: "e1"},
    {id: "knockout-1-0", status: "called", entryIds: ["e0", "e1"],
      resourceUnitId: "court-1", startsAt: 20, endsAt: 30, scores: null,
      winnerEntryId: null},
  ];
  const codes = (winner: string) => planContests(
    input(knockout, 4, 2, {saved: begun(winner), now: 25})
  ).problems.map(({code}) => code);
  assert.deepEqual(codes("e0"), []);
  assert.deepEqual(codes("e3"), ["resultMismatch"]);
});

test("the largest events plan quickly", () => {
  const started = performance.now();
  planContests(input({
    kind: "poolsThenKnockout", poolSize: 4, advancePerPool: 2,
    thirdPlace: true,
  }, 200, 8));
  const took = performance.now() - started;
  assert.ok(took < 2000, `took ${Math.round(took)} ms`);
});
