import type {EventBoard} from "../../../shared/firebase/firebase";
import {contestsOnNow, contestsUpNext, isOver, type Contest} from "./eventBoard";
import type {PendingSend} from "./pendingSends";

/** The one thing a guest needs to know first. */
export type GuestHero =
  | {kind: "onNow" | "next"; contest: Contest}
  /** Every turn or match of theirs is over and their place is certain. */
  | {kind: "place"; entryId: string; place: number}
  | {kind: "turnDone"; contest: Contest}
  | {kind: "nothingNext"}
  | {kind: "notPlaying"};

export function ownContests(board: EventBoard, mine: ReadonlySet<string>): Contest[] {
  return board.contests.filter(({sides}) => sides.some(({entryId}) => entryId !== null && mine.has(entryId)));
}

export function guestHero(board: EventBoard, mine: ReadonlySet<string>): GuestHero {
  const own = {...board, contests: ownContests(board, mine)};
  const [onNow] = contestsOnNow(own);
  if (onNow) return {kind: "onNow", contest: onNow};
  const [next] = contestsUpNext(own);
  if (next) return {kind: "next", contest: next};
  if (!board.entries.some(({entryId}) => mine.has(entryId))) return {kind: "notPlaying"};
  const placing = board.placings.filter(({entryId}) => mine.has(entryId)).sort((a, b) => a.place - b.place)[0];
  if (placing && own.contests.every(isOver)) return {kind: "place", ...placing};
  const turn = own.contests.find(({stage, status}) => stage === "turn" && status === "reported");
  return turn ? {kind: "turnDone", contest: turn} : {kind: "nothingNext"};
}

/** How many turns come before this one, the one on stage included. */
export function turnsBefore(board: EventBoard, contest: Contest): number {
  return board.contests.filter(({stage, status, order}) => stage === "turn" && order < contest.order &&
    (status === "scheduled" || status === "called")).length;
}

export interface ScoreTask {
  contest: Contest;
  /** Which of the match's two sides is the guest's. */
  side: 0 | 1;
  /** unsent: still on this device. enter: nobody has. sent: theirs to confirm. confirm: the guest's to confirm. */
  kind: "unsent" | "enter" | "sent" | "confirm" | "disputed";
  own: number[] | null;
  theirs: number[] | null;
}

/** The guest's matches that need a score, or a yes to one, most urgent first. */
export function scoreTasks(
  board: EventBoard, mine: ReadonlySet<string>, sends: readonly PendingSend[], nowMillis: number
): ScoreTask[] {
  if (board.result.kind !== "match") return [];
  const tasks = ownContests(board, mine).flatMap((contest): ScoreTask[] => {
    if (contest.sides.length !== 2 || contest.sides.some(({entryId}) => entryId === null) || isOver(contest)) return [];
    const side = mine.has(contest.sides[0]!.entryId!) ? 0 : 1;
    const entryId = contest.sides[side]!.entryId;
    const own = contest.reports.find((report) => report.entryId === entryId)?.scores ?? null;
    const theirs = contest.reports.find((report) => report.entryId !== entryId)?.scores ?? null;
    const unsent = sends.find((send) => send.kind === "score" && send.payload.contestId === contest.id);
    const task = (kind: ScoreTask["kind"], score = own): ScoreTask[] => [{contest, side, kind, own: score, theirs}];
    if (unsent?.kind === "score") return task("unsent", unsent.payload.scores);
    if (contest.status === "disputed") return task("disputed");
    if (own) return task("sent");
    if (theirs) return task("confirm");
    // Players may start before the host sends them on, so the time is enough.
    const begun = contest.status === "called" ||
      contest.status === "scheduled" && contest.startsAtMillis !== null && contest.startsAtMillis <= nowMillis;
    return begun ? task("enter") : [];
  });
  const urgency = ["unsent", "confirm", "disputed", "enter", "sent"];
  return tasks.sort((a, b) => urgency.indexOf(a.kind) - urgency.indexOf(b.kind) || a.contest.order - b.contest.order);
}
