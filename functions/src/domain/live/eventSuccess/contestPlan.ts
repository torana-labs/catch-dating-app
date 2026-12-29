import type {ContestProgression} from "../../formats/eventRunSettings";
import {
  advancingEntries, DecidedMatch, PoolRow, poolTable, rankByScore,
} from "./contestStandings";
import {scheduleContests} from "./contestSchedule";
import {
  avoidPoolRematches, knockoutBracket, KnockoutMatch,
} from "./knockoutBracket";
import {buildEventSuccessSequenceSchedule} from "./sequenceScheduler";

// Pools, knockouts and stage turns as one plan. It has no side effects: the
// same settings, entries and results always give the same contests, so it runs
// again whenever a result comes in, someone drops out or the day runs late.


export interface ContestEntry {
  id: string;
  /** Left the event. Whoever they still had to face goes through. */
  withdrawn?: boolean;
}

/**
 * What has already happened to a contest. A final one never changes here. A
 * walkover is worked out again each time, because someone may turn up after
 * all; its winner only counts when both sides have left since.
 */
export interface SavedContest {
  id: string;
  status: "called" | "reported" | "final" | "walkover";
  entryIds: readonly string[];
  resourceUnitId: string | null;
  startsAt: number | null;
  endsAt: number | null;
  scores: readonly number[] | null;
  winnerEntryId: string | null;
}

/** What was promised about a contest that has not begun. */
export interface ContestWish {
  id: string;
  /** The time people were given. It never starts before this. */
  notBefore: number | null;
  /** The court the organizer chose for it. */
  resourceUnitId: string | null;
}

export interface PlannedContest {
  id: string;
  stage: "pool" | "knockout" | "turn";
  poolIndex: number | null;
  roundIndex: number;
  order: number;
  sides: ReadonlyArray<{
    /** Null until it is known, or when nobody is left to fill it. */
    entryId: string | null;
    fromContestId: string | null;
    takes: "winner" | "loser" | null;
  }>;
  status: SavedContest["status"] | "waiting" | "scheduled" | "cancelled";
  scores: readonly number[] | null;
  winnerEntryId: string | null;
  resourceUnitId: string | null;
  startsAt: number | null;
  endsAt: number | null;
}

export interface ContestPlanProblem {
  code: "tooFewEntries" | "poolTooSmall" | "nowhereToPlay" | "runsOver" |
    "resultMismatch";
  message: string;
}

export interface ContestPlan {
  contests: PlannedContest[];
  pools: PoolRow[][];
  /** Who is in the knockout, strongest first. Empty until the pools end. */
  knockoutSeeds: string[];
  /** Final places, as they become certain. Equal places are shared. */
  placings: Array<{entryId: string; place: number}>;
  /** When the last contest ends. */
  endsAt: number;
  problems: ContestPlanProblem[];
}

export interface ContestPlanInput {
  progression: ContestProgression;
  /**
   * Strongest first, or in stage order for turns. The order is the draw, so it
   * stays the same once the event has begun, withdrawn entries included.
   */
  entries: readonly ContestEntry[];
  /** Courts, or one stage. */
  resourceUnitIds: readonly string[];
  startsAt: number;
  endsAt: number;
  now: number;
  saved: readonly SavedContest[];
  wishes?: readonly ContestWish[];
  /** The seeds the knockout began with. Null before it begins. */
  knockoutSeeds: readonly string[] | null;
}

interface Draft extends PlannedContest {
  after: string[];
  loserEntryId: string | null;
}

const MINUTE = 60_000;

/** Every contest with its sides, place and time, and who is ahead. */
export function planContests(input: ContestPlanInput): ContestPlan {
  const {progression, entries, resourceUnitIds, startsAt, now} = input;
  const problems = setupProblems(input);
  if (problems.length > 0) {
    return {contests: [], pools: [], knockoutSeeds: [], placings: [],
      endsAt: startsAt, problems};
  }
  const saved = new Map(input.saved.map((contest) => [contest.id, contest]));
  const withdrawn = new Set(entries.filter((entry) => entry.withdrawn)
    .map((entry) => entry.id));
  const settle = (draft: Draft) =>
    settleContest(draft, saved.get(draft.id), withdrawn, problems, now);

  const poolDraws = progression.kind === "pools" ||
    progression.kind === "poolsThenKnockout" ?
    drawPools(entries.map((entry) => entry.id), progression.poolSize) : [];
  const drafts: Draft[] = progression.kind === "turns" ?
    entries.map((entry, order) => settle(turn(entry.id, order))) :
    poolContests(poolDraws, resourceUnitIds).map(settle);
  const pools = poolDraws.map((entryIds, poolIndex) => poolTable(entryIds,
    drafts.filter((contest) => contest.poolIndex === poolIndex)
      .flatMap(decidedMatch)));

  let knockoutSeeds: string[] = [];
  let bracket: KnockoutMatch[] = [];
  if (progression.kind === "knockout" ||
      progression.kind === "poolsThenKnockout") {
    const poolsDone = drafts.every(isDecided);
    const advance = progression.kind === "poolsThenKnockout" ?
      progression.advancePerPool : 0;
    if (input.knockoutSeeds !== null) {
      knockoutSeeds = [...input.knockoutSeeds];
    } else if (progression.kind === "knockout") {
      knockoutSeeds = entries.map((entry) => entry.id);
    } else if (poolsDone) {
      knockoutSeeds = seedKnockout(pools, advance, withdrawn);
    }
    const known = knockoutSeeds.length > 0 || poolsDone;
    bracket = knockoutBracket(known ? knockoutSeeds.length :
      poolDraws.reduce((sum, pool) => sum + Math.min(advance, pool.length), 0),
    progression);
    const settled = new Map<string, Draft>();
    const poolIds = drafts.map((contest) => contest.id);
    // Third place is settled first, so everyone can watch the final.
    const thirdPlace = bracket.find((match) => match.isThirdPlace);
    for (const match of bracket) {
      const contest = settle(knockoutContest(
        match, known ? knockoutSeeds : null, settled, poolIds));
      if (thirdPlace !== undefined && match !== thirdPlace &&
          match.roundIndex === thirdPlace.roundIndex) {
        contest.after.push(thirdPlace.id);
      }
      settled.set(contest.id, contest);
      drafts.push(contest);
    }
  }

  const contestMinutes = progression.kind === "turns" ?
    progression.turnMinutes : progression.matchMinutes;
  placeInTime(drafts, new Map((input.wishes ?? []).map((wish) =>
    [wish.id, wish])), {
    resourceUnitIds,
    from: Math.max(startsAt, now),
    now,
    contestMs: contestMinutes * MINUTE,
    changeoverMs: progression.changeoverMinutes * MINUTE,
  });
  const endsAt = Math.max(startsAt,
    ...drafts.map((contest) => contest.endsAt ?? startsAt));
  if (endsAt > input.endsAt) {
    const over = Math.ceil((endsAt - input.endsAt) / MINUTE);
    problems.push({code: "runsOver", message:
      `This needs ${over} more ${over === 1 ? "minute" : "minutes"} than the ` +
      "event has."});
  }
  return {
    contests: drafts.map(plannedContest),
    pools,
    knockoutSeeds,
    placings: placings(progression, drafts, bracket, knockoutSeeds, pools),
    endsAt,
    problems,
  };
}

/** The contest without the parts only this function needs. */
function plannedContest(draft: Draft): PlannedContest {
  const {after, loserEntryId, ...contest} = draft;
  void after;
  void loserEntryId;
  return contest;
}

function setupProblems({
  progression, entries, resourceUnitIds,
}: ContestPlanInput): ContestPlanProblem[] {
  const problems: ContestPlanProblem[] = [];
  const fewest = progression.kind === "turns" ? 1 : 2;
  if (entries.length < fewest) {
    problems.push({code: "tooFewEntries", message: fewest === 1 ?
      "Nobody has signed up yet." : "Matches need at least two entries."});
  }
  if (resourceUnitIds.length === 0) {
    problems.push({code: "nowhereToPlay", message:
      progression.kind === "turns" ? "Add a stage." : "Add at least one court."});
  }
  if (progression.kind === "pools" ||
      progression.kind === "poolsThenKnockout") {
    const smallest = Math.min(...drawPools(
      entries.map((entry) => entry.id), progression.poolSize
    ).map((pool) => pool.length));
    const needed = progression.kind === "poolsThenKnockout" ?
      progression.advancePerPool + 1 : 2;
    if (entries.length >= fewest && smallest < needed) {
      problems.push({code: "poolTooSmall", message:
        `With ${entries.length} entries, one pool would hold only ` +
        `${smallest}. Change the pool size` +
        (progression.kind === "poolsThenKnockout" ?
          " or how many go through." : ".")});
    }
  }
  return problems;
}

/** Deals entries out back and forth, so every pool is about as strong. */
function drawPools(entryIds: readonly string[], poolSize: number): string[][] {
  const count = Math.ceil(entryIds.length / poolSize);
  const pools: string[][] = Array.from({length: count}, () => []);
  entryIds.forEach((entryId, index) => {
    const across = index % count;
    const back = Math.floor(index / count) % 2 === 1;
    pools[back ? count - 1 - across : across].push(entryId);
  });
  return pools;
}

/** Everyone in a pool meets once, in an order that shares out the rests. */
function poolContests(
  pools: readonly string[][],
  resourceUnitIds: readonly string[]
): Draft[] {
  if (pools.length === 0) return [];
  const position = new Map(pools.flatMap((entryIds, poolIndex) =>
    entryIds.map((entryId, index) => [entryId, {poolIndex, index}] as const)));
  // Entries in different pools never meet, so each pool is its own round robin
  // and they all share the courts.
  const {rounds} = buildEventSuccessSequenceSchedule({
    participants: [...position.keys()].map((uid) => ({uid})),
    roundLimit: 100,
    concurrentUnits: resourceUnitIds.length,
    resourceUnitIds: [...resourceUnitIds],
    exclusionIntervalMinutes: 1,
    canMeet: (a, b) =>
      position.get(a.uid)!.poolIndex === position.get(b.uid)!.poolIndex,
  });
  const ordered = rounds.flatMap(({roundIndex, matches}) =>
    matches.map(({a, b}) => ({roundIndex, a: a.uid, b: b.uid})));
  const id = (a: string, b: string) => {
    const [first, second] = [position.get(a)!, position.get(b)!]
      .sort((x, y) => x.index - y.index);
    return `pool-${first.poolIndex}-${first.index}-${second.index}`;
  };
  const listed = new Set(ordered.map(({a, b}) => id(a, b)));
  // The scheduler stops at 100 rounds; whatever is left still gets played.
  for (const entryIds of pools) {
    entryIds.forEach((a, index) => entryIds.slice(index + 1).forEach((b) => {
      if (!listed.has(id(a, b))) ordered.push({roundIndex: 100, a, b});
    }));
  }
  return ordered.map(({roundIndex, a, b}, order) => ({
    ...blank(id(a, b), "pool", roundIndex, order),
    poolIndex: position.get(a)!.poolIndex,
    sides: [a, b].sort((x, y) => position.get(x)!.index - position.get(y)!.index)
      .map((entryId) => ({entryId, fromContestId: null, takes: null})),
  }));
}

function seedKnockout(
  pools: readonly PoolRow[][],
  advancePerPool: number,
  withdrawn: ReadonlySet<string>
): string[] {
  const seeds = advancingEntries(pools, advancePerPool, withdrawn);
  const poolOf = new Map(pools.flatMap((table, poolIndex) =>
    table.map((row) => [row.entryId, poolIndex] as const)));
  const placeOf = new Map(pools.flatMap((table) => table
    .filter((row) => !withdrawn.has(row.entryId))
    .map((row, index) => [row.entryId, index] as const)));
  return avoidPoolRematches(seeds, poolOf, placeOf);
}

function knockoutContest(
  match: KnockoutMatch,
  seeds: readonly string[] | null,
  earlier: ReadonlyMap<string, Draft>,
  poolIds: readonly string[]
): Draft {
  let sidesKnown = true;
  const sides = match.sides.map((side) => {
    if ("seed" in side) {
      if (seeds === null) sidesKnown = false;
      return {
        entryId: seeds?.[side.seed] ?? null, fromContestId: null, takes: null,
      };
    }
    const from = earlier.get(side.fromContestId)!;
    if (!isDecided(from)) sidesKnown = false;
    return {
      entryId: side.takes === "winner" ? from.winnerEntryId : from.loserEntryId,
      fromContestId: side.fromContestId,
      takes: side.takes,
    };
  });
  return {
    ...blank(match.id, "knockout", match.roundIndex, match.order),
    sides,
    status: sidesKnown ? "scheduled" : "waiting",
    after: [...sides.flatMap((side) => side.fromContestId ?? []), ...poolIds],
  };
}

function turn(entryId: string, order: number): Draft {
  return {
    ...blank(`turn-${order}`, "turn", order, order),
    sides: [{entryId, fromContestId: null, takes: null}],
  };
}

function blank(
  id: string, stage: Draft["stage"], roundIndex: number, order: number
): Draft {
  return {
    id, stage, poolIndex: null, roundIndex, order, sides: [],
    status: "scheduled", scores: null, winnerEntryId: null,
    loserEntryId: null, resourceUnitId: null, startsAt: null, endsAt: null,
    after: [],
  };
}

/** Applies what was saved, then gives matches nobody can play to the other. */
function settleContest(
  contest: Draft,
  saved: SavedContest | undefined,
  withdrawn: ReadonlySet<string>,
  problems: ContestPlanProblem[],
  now: number
): Draft {
  const present = contest.sides.flatMap((side) => side.entryId ?? []);
  const before = saved?.status === "walkover" ? saved : undefined;
  if (saved !== undefined && before === undefined) {
    if (contest.status === "waiting" || saved.entryIds.length !==
        present.length || !present.every((id) => saved.entryIds.includes(id))) {
      problems.push({code: "resultMismatch", message:
        "An earlier result changed who plays a match that has already begun."});
    }
    const {status, scores, winnerEntryId, resourceUnitId, startsAt, endsAt} =
      saved;
    Object.assign(contest, {
      status, scores, winnerEntryId, resourceUnitId, startsAt, endsAt,
    });
  }
  if (contest.status !== "waiting" && !isDecided(contest)) {
    const here = present.filter((entryId) => !withdrawn.has(entryId));
    const able = here.length > 0 ? here :
      present.filter((entryId) => entryId === before?.winnerEntryId);
    if (able.length === 0) {
      contest.status = "cancelled";
    } else if (able.length < contest.sides.length) {
      contest.status = "walkover";
      contest.winnerEntryId = able[0];
      contest.scores = null;
      if (before) {
        const {resourceUnitId, startsAt, endsAt} = before;
        Object.assign(contest, {resourceUnitId, startsAt, endsAt});
      }
    }
    // Someone left in the middle of it, so the court is free from now.
    if (isDecided(contest) && contest.endsAt !== null) {
      contest.endsAt = Math.min(contest.endsAt, now);
    }
  }
  if (isDecided(contest) && contest.winnerEntryId !== null) {
    contest.loserEntryId =
      present.find((entryId) => entryId !== contest.winnerEntryId) ?? null;
  }
  return contest;
}

function isDecided({status}: Draft): boolean {
  return status === "final" || status === "walkover" || status === "cancelled";
}

/** A cancelled match had nobody left in it, so no table counts it. */
function decidedMatch(contest: Draft): DecidedMatch[] {
  if (!isDecided(contest) || contest.status === "cancelled") return [];
  const [a, b] = contest.sides;
  const [first, second] = contest.scores ?? [];
  return [{
    entryIds: [a.entryId!, b.entryId!],
    scores: first === undefined || second === undefined ?
      null : [first, second],
    winnerEntryId: contest.winnerEntryId,
  }];
}

function placeInTime(drafts: Draft[], wishes: ReadonlyMap<string, ContestWish>,
  options: {
  resourceUnitIds: readonly string[];
  from: number;
  now: number;
  contestMs: number;
  changeoverMs: number;
}): void {
  const entryIds = (contest: Draft) =>
    contest.sides.flatMap((side) => side.entryId ?? []);
  const fixed = drafts.flatMap((contest) => {
    const {id, resourceUnitId, startsAt} = contest;
    if (resourceUnitId === null || startsAt === null) return [];
    const done = isDecided(contest) || contest.status === "reported";
    // One still going past its time holds its court until now at least.
    const endsAt = done && contest.endsAt !== null ? contest.endsAt :
      Math.max(startsAt + options.contestMs, options.now);
    contest.endsAt = endsAt;
    return [{id, resourceUnitId, startsAt, endsAt, entryIds: entryIds(contest)}];
  });
  const placedIds = new Set(fixed.map((contest) => contest.id));
  // A score can come in for a match nobody called, so it has no time to keep.
  const open = drafts.filter((contest) => !isDecided(contest) &&
    contest.status !== "reported" && !placedIds.has(contest.id));
  const byId = new Map(drafts.map((contest) => [contest.id, contest]));
  for (const {id, ...place} of scheduleContests({
    ...options,
    fixed,
    contests: open.map((contest) => ({
      id: contest.id,
      entryIds: entryIds(contest),
      after: contest.after,
      notBefore: wishes.get(contest.id)?.notBefore,
      onlyOn: wishes.get(contest.id)?.resourceUnitId,
    })),
  })) {
    Object.assign(byId.get(id)!, place);
  }
}

function placings(
  {kind}: ContestProgression,
  contests: readonly Draft[],
  bracket: readonly KnockoutMatch[],
  seeds: readonly string[],
  pools: readonly PoolRow[][]
): ContestPlan["placings"] {
  if (kind === "turns") {
    return contests.every((contest) =>
      isDecided(contest) || contest.status === "cancelled") ?
      rankByScore(contests.flatMap(({sides, scores}) => scores === null ? [] :
        [{entryId: sides[0].entryId!, score: scores[0]}])) : [];
  }
  if (kind === "pools") {
    // Pools never meet, so places across them mean something only for one.
    return pools.length === 1 && contests.every(isDecided) ?
      pools[0].map(({entryId, place}) => ({entryId, place})) : [];
  }
  const byId = new Map(contests.map((contest) => [contest.id, contest]));
  if (bracket.length === 0) {
    return seeds.map((entryId) => ({entryId, place: 1}));
  }
  const hasThird = bracket.some((match) => match.isThirdPlace);
  const finalRound = Math.max(...bracket.map((match) => match.roundIndex));
  return bracket.flatMap((match) => {
    const contest = byId.get(match.id)!;
    if (!isDecided(contest)) return [];
    const decided: ContestPlan["placings"] = [];
    const add = (entryId: string | null, place: number) => {
      if (entryId !== null) decided.push({entryId, place});
    };
    const isFinal = match.roundIndex === finalRound && !match.isThirdPlace;
    if (isFinal) add(contest.winnerEntryId, 1);
    if (match.isThirdPlace) add(contest.winnerEntryId, 3);
    // Beaten semi-finalists still have the match for third place to play.
    const playsOn = hasThird && match.roundIndex === finalRound - 1;
    if (!playsOn) add(contest.loserEntryId, match.loserPlace);
    return decided;
  }).sort((a, b) => a.place - b.place);
}
