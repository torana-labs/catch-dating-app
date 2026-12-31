import type {EventBoard} from "../../../shared/firebase/firebase";
import {eventBoardCopy as copy} from "../../../content/eventMatches";

export type Contest = EventBoard["contests"][number];
const MINUTE = 60_000;

/** Whether an event moves on by matches or stage turns, which these pages show. */
export function contestStageOf(kind: EventBoard["progression"]["kind"] | null | undefined): "match" | "turn" | null {
  if (kind === "turns") return "turn";
  return kind === "pools" || kind === "knockout" || kind === "poolsThenKnockout" ? "match" : null;
}

export function entryName(board: EventBoard, entryId: string): string {
  return board.entries.find((entry) => entry.entryId === entryId)?.name ?? copy.undecided;
}

export function placeName(board: EventBoard, contest: Pick<Contest, "resourceUnitId">): string | null {
  return board.resources.find(({id}) => id === contest.resourceUnitId)?.label ?? null;
}

/** Who a side is, or which match on court decides it. */
export function sideName(board: EventBoard, side: Contest["sides"][number]): string {
  if (side.entryId !== null) return entryName(board, side.entryId);
  const from = board.contests.find(({id}) => id === side.fromContestId);
  const place = from?.status === "called" ? placeName(board, from) : null;
  if (place === null) return copy.undecided;
  return side.takes === "loser" ? copy.loserFrom(place) : copy.winnerFrom(place);
}

export function contestName(board: EventBoard, contest: Contest): string {
  const [left, right] = contest.sides.map((side) => sideName(board, side));
  return right === undefined ? left ?? copy.undecided : copy.versus(left!, right);
}

/** Whole minutes until a contest on now should end; below zero once it runs over. */
export function minutesLeft(board: EventBoard, contest: Contest, nowMillis: number): number | null {
  const {progression} = board;
  const minutes = "turnMinutes" in progression ? progression.turnMinutes :
    "matchMinutes" in progression ? progression.matchMinutes : null;
  if (contest.status !== "called" || contest.startsAtMillis === null || minutes === null) return null;
  return Math.ceil((contest.startsAtMillis + minutes * MINUTE - nowMillis) / MINUTE);
}

/** On now, in court order. */
export function contestsOnNow(board: EventBoard): Contest[] {
  const courts = new Map(board.resources.map(({id}, index) => [id, index]));
  const courtOf = ({resourceUnitId}: Contest) => courts.get(resourceUnitId ?? "") ?? courts.size;
  return board.contests.filter(({status}) => status === "called").sort((a, b) => courtOf(a) - courtOf(b));
}

/** Everything with a time, soonest first. */
export function contestsUpNext(board: EventBoard): Contest[] {
  return board.contests.filter(({status}) => status === "scheduled")
    .sort((a, b) => (a.startsAtMillis ?? Infinity) - (b.startsAtMillis ?? Infinity) || a.order - b.order);
}

/** Whether a contest can still change what happens next. */
const over = new Set<Contest["status"]>(["final", "walkover", "cancelled"]);
export const isOver = ({status}: Contest): boolean => over.has(status);

export interface KnockoutRound {
  name: string;
  contests: Contest[];
}

/** The knockout by round, the final last, with the match for third place beside it. */
export function knockoutRounds(board: EventBoard): {rounds: KnockoutRound[]; thirdPlace: Contest | null} {
  const knockout = board.contests.filter(({stage}) => stage === "knockout");
  const thirdPlace = knockout.find(({sides}) => sides.some(({takes}) => takes === "loser")) ?? null;
  const byRound = new Map<number, Contest[]>();
  for (const contest of knockout) {
    if (contest === thirdPlace) continue;
    byRound.set(contest.roundIndex, [...byRound.get(contest.roundIndex) ?? [], contest]);
  }
  const rounds = [...byRound].sort(([a], [b]) => a - b).map(([, contests], index, all) => ({
    // Named for a full round, so byes in the first one don't change its name.
    name: copy.round(2 ** (all.length - 1 - index)),
    contests: contests.sort((a, b) => a.order - b.order),
  }));
  return {rounds, thirdPlace};
}

/** Whether the pools still decide who goes through. */
export function poolsAreOn(board: EventBoard): boolean {
  return board.contests.some((contest) => contest.stage === "pool" && !isOver(contest));
}

/** The final places, best first, with each entry's name. */
export function finalPlaces(board: EventBoard): Array<{entryId: string; place: number; name: string; mark: number | null}> {
  return [...board.placings].sort((a, b) => a.place - b.place).map(({entryId, place}) => ({
    entryId, place, name: entryName(board, entryId),
    mark: board.contests.find(({stage, sides}) => stage === "turn" && sides[0]?.entryId === entryId)?.scores?.[0] ?? null,
  }));
}

/** The score as the match's sides read, when both are typed as whole numbers. */
export function typedScores(values: readonly string[]): [number, number] | null {
  const scores = values.map((value) => /^\d{1,4}$/u.test(value.trim()) ? Number(value) : null);
  return scores.length === 2 && scores[0] != null && scores[1] != null ? [scores[0], scores[1]] : null;
}

/** Whether a score settles a match under the event's own setting for a draw. */
export function decidesMatch(board: EventBoard, scores: readonly number[]): boolean {
  return scores[0] !== scores[1] || (board.result.kind === "match" && board.result.allowDraw);
}
