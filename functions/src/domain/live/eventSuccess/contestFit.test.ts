import assert from "node:assert/strict";
import {test} from "node:test";
import {type ContestFitInput, contestFitFixes, contestsStart, planFullEvent} from
  "./contestFit";

const MINUTE = 60_000;
const START = Date.UTC(2027, 0, 9, 4);
const pools: ContestFitInput = {
  progression: {kind: "poolsThenKnockout", poolSize: 4, advancePerPool: 2,
    thirdPlace: true, matchMinutes: 15, changeoverMinutes: 3},
  entryCount: 16, places: 4, startsAt: START, endsAt: START + 240 * MINUTE};
const turns: ContestFitInput = {
  progression: {kind: "turns", turnMinutes: 5, changeoverMinutes: 2},
  entryCount: 15, places: 1, startsAt: START, endsAt: START + 1440 * MINUTE};

/** Applies one offered fix and plans again. */
function after(input: ContestFitInput,
  fix: ReturnType<typeof contestFitFixes>[number]) {
  return planFullEvent({...input,
    ...("progression" in fix ? {progression: fix.progression} : {}),
    ...("places" in fix ? {places: fix.places} : {}),
    ...("minutes" in fix ? {endsAt: START + fix.minutes * MINUTE} : {})});
}

test("sixteen pairs on four courts fit in four hours", () => {
  assert.deepEqual(planFullEvent(pools).problems, []);
});

test("stage turns finish with the event, and never start before it", () => {
  assert.equal(contestsStart(turns.progression, 15, START, turns.endsAt),
    turns.endsAt - 103 * MINUTE);
  assert.equal(contestsStart(turns.progression, 15, START, START + MINUTE),
    START);
});

test("every offered fix works on its own", () => {
  for (const input of [
    {...pools, places: 2, endsAt: START + 180 * MINUTE},
    {...pools, places: 3, endsAt: START + 120 * MINUTE},
    {...turns, endsAt: START + 90 * MINUTE},
  ]) {
    const {problems} = planFullEvent(input);
    assert.ok(problems.length > 0);
    const fixes = contestFitFixes(input, problems);
    assert.ok(fixes.length > 0);
    for (const fix of fixes) {
      assert.deepEqual(after(input, fix).problems, [], JSON.stringify(fix));
    }
  }
});

test("a schedule that fits needs no fix, and a stage never gets a second one", () => {
  assert.deepEqual(contestFitFixes(pools, []), []);
  const short = {...turns, endsAt: START + 90 * MINUTE};
  assert.ok(contestFitFixes(short, planFullEvent(short).problems)
    .every(({kind}) => kind !== "places"));
});
