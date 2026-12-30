import type {EventBoard} from "../../../shared/firebase/firebase";
import {isOver, knockoutRounds, poolsAreOn, type Contest, type KnockoutRound} from "./eventBoard";

/** How long one page of a long list stays up. Nobody can scroll this screen. */
const PAGE_MILLIS = 20_000;

/** The part of a list to show now, when all of it can't fit. */
export function pageOf<Item>(items: readonly Item[], size: number, nowMillis: number): Item[] {
  const pages = Math.max(1, Math.ceil(items.length / size));
  const page = Math.floor(nowMillis / PAGE_MILLIS) % pages;
  return items.slice(page * size, (page + 1) * size);
}

export type ScreenSide =
  | {kind: "places"}
  | {kind: "turns"; turns: Array<{contest: Contest; position: number}>}
  | {kind: "pools"; pools: number[]}
  | {kind: "bracket"; rounds: KnockoutRound[]};

const POOLS = 4;
const TURNS = 14;
const ROUNDS = 3;
const MATCHES = 8;

/** How the event stands, for the right of the screen. */
export function screenSide(board: EventBoard, nowMillis: number): ScreenSide {
  if (board.placings.length && board.contests.every(isOver)) return {kind: "places"};
  if (board.progression.kind === "turns") {
    const turns = board.contests.filter(({stage}) => stage === "turn").sort((a, b) => a.order - b.order)
      .map((contest, index) => ({contest, position: index + 1}));
    const next = turns.findIndex(({contest}) => contest.status === "called" || contest.status === "scheduled");
    // From the turn before the one that is on, so the last one stays in sight.
    const start = Math.max(0, Math.min(next < 0 ? turns.length : next - 1, turns.length - TURNS));
    return {kind: "turns", turns: turns.slice(start, start + TURNS)};
  }
  const {rounds, thirdPlace} = knockoutRounds(board);
  if (!rounds.length || poolsAreOn(board)) return {kind: "pools", pools: pageOf(board.pools.map((_, index) => index), POOLS, nowMillis)};
  const current = rounds.findIndex(({contests}) => contests.some((contest) => !isOver(contest)));
  const start = Math.max(0, Math.min(current < 0 ? rounds.length : current - 1, rounds.length - ROUNDS));
  const shown = rounds.slice(start, start + ROUNDS)
    .map(({name, contests}) => ({name, contests: pageOf(contests, MATCHES, nowMillis)}));
  if (thirdPlace && start + shown.length === rounds.length) shown.at(-1)!.contests.push(thirdPlace);
  return {kind: "bracket", rounds: shown};
}
