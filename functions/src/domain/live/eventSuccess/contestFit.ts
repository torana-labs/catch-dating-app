import {EVENT_MAX_DURATION_MINUTES} from "../../../platform/businessRules";
import type {ContestProgression} from "../../formats/eventRunSettings";
import {type ContestPlan, type ContestPlanProblem, planContests} from
  "./contestPlan";

// Whether an event's matches or stage turns fit its time, asked before anyone
// has signed up. It plans a full event with the planner the live event uses,
// so the answer is what the host will get on the day.

/** The most pairs, teams or people one event can draw. */
export const MAX_CONTEST_ENTRIES = 128;
const MINUTE = 60_000;
const FEWEST_MATCH_MINUTES = 3;
const MOST_POOL_ENTRIES = 12;

export interface ContestFitInput {
  progression: ContestProgression;
  entryCount: number;
  /** Courts, or one stage. */
  places: number;
  startsAt: number;
  endsAt: number;
}

/** One change that makes the event fit. */
export type ContestFitFix =
  {kind: "minutes" | "poolSize"; progression: ContestProgression} |
  {kind: "places"; places: number} |
  {kind: "duration"; minutes: number};

/** Matches start with the event. Stage turns finish with it. */
export function contestsStart(progression: ContestProgression, count: number,
  startsAt: number, endsAt: number): number {
  if (progression.kind !== "turns") return startsAt;
  const {turnMinutes, changeoverMinutes} = progression;
  const minutes = count * (turnMinutes + changeoverMinutes) - changeoverMinutes;
  return Math.max(startsAt, endsAt - minutes * MINUTE);
}

/** The whole schedule if the event fills up, with what is wrong with it. */
export function planFullEvent(input: ContestFitInput): ContestPlan {
  const {progression, entryCount, places, startsAt, endsAt} = input;
  const from = contestsStart(progression, entryCount, startsAt, endsAt);
  return planContests({progression, endsAt, startsAt: from, now: from,
    entries: Array.from({length: entryCount}, (_, index) =>
      ({id: `entry-${index + 1}`})),
    resourceUnitIds: Array.from({length: places}, (_, index) =>
      `place-${index + 1}`),
    saved: [], knockoutSeeds: null});
}

/** Single changes that solve these problems, each tried on the planner. */
export function contestFitFixes(input: ContestFitInput,
  problems: readonly ContestPlanProblem[]): ContestFitFix[] {
  const fits = (change: Partial<ContestFitInput>) =>
    planFullEvent({...input, ...change}).problems.length === 0;
  const {progression} = input;
  const codes = new Set(problems.map(({code}) => code));
  if (codes.has("poolTooSmall") && "poolSize" in progression) {
    const sizes = Array.from({length: MOST_POOL_ENTRIES - 2}, (_, index) =>
      index + 3).sort((a, b) => Math.abs(a - progression.poolSize) -
        Math.abs(b - progression.poolSize));
    for (const poolSize of sizes) {
      if ("advancePerPool" in progression &&
          progression.advancePerPool >= poolSize) continue;
      const next = {...progression, poolSize};
      if (fits({progression: next})) {
        return [{kind: "poolSize", progression: next}];
      }
    }
    return [];
  }
  if (!codes.has("runsOver")) return [];
  const fixes: ContestFitFix[] = [];
  const turns = progression.kind === "turns";
  const minutes = turns ? progression.turnMinutes : progression.matchMinutes;
  // A match cut below half its length is a different event, not a fix.
  const least = Math.max(turns ? 1 : FEWEST_MATCH_MINUTES,
    Math.ceil(minutes / 2));
  for (let shorter = minutes - 1; shorter >= least; shorter--) {
    const next = turns ? {...progression, turnMinutes: shorter} :
      {...progression, matchMinutes: shorter};
    if (fits({progression: next})) {
      fixes.push({kind: "minutes", progression: next});
      break;
    }
  }
  if (!turns) {
    for (let places = input.places + 1; places <= input.places * 2; places++) {
      if (fits({places})) {
        fixes.push({kind: "places", places});
        break;
      }
    }
  }
  // The next quarter of an hour that is long enough.
  const needed = Math.ceil((planFullEvent(input).endsAt - input.startsAt) /
    MINUTE / 15) * 15;
  if (needed <= EVENT_MAX_DURATION_MINUTES &&
      fits({endsAt: input.startsAt + needed * MINUTE})) {
    fixes.push({kind: "duration", minutes: needed});
  }
  return fixes;
}
