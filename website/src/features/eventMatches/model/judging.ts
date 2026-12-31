import type {EventBoardRecord, EventContestMarks} from "../../../shared/firebase/firebase";
import type {Contest} from "./eventBoard";
import type {PendingSend} from "./pendingSends";

export interface JudgedTurn {
  entryId: string;
  contest: Contest;
  mark: number | null;
  note: string | null;
  /** Given, but still only on this device. */
  unsent: boolean;
}

export interface JudgeSheet {
  onStage: JudgedTurn | null;
  /** Everyone whose turn has begun, the latest first. */
  begun: JudgedTurn[];
  next: Contest | null;
  range: {minimum: number; maximum: number};
  revealed: boolean;
}

/** What one judge can mark now; null when judges don't decide this event. */
export function judgeSheet(board: EventBoardRecord, marks: EventContestMarks, sends: readonly PendingSend[]): JudgeSheet | null {
  if (board.result.kind !== "judged") return null;
  const turns = board.contests.filter(({stage}) => stage === "turn").sort((a, b) => a.order - b.order);
  const judged = (contest: Contest): JudgedTurn[] => {
    const entryId = contest.sides[0]?.entryId;
    if (!entryId || !["called", "reported", "final"].includes(contest.status)) return [];
    const waiting = sends.find((send) => send.kind === "mark" && send.payload.entryId === entryId);
    if (waiting?.kind === "mark") {
      return [{entryId, contest, mark: waiting.payload.mark, note: waiting.payload.note ?? null, unsent: true}];
    }
    return [{entryId, contest, mark: marks[entryId]?.mark ?? null, note: marks[entryId]?.note ?? null, unsent: false}];
  };
  const begun = turns.flatMap(judged).sort((a, b) => (b.contest.startsAtMillis ?? 0) - (a.contest.startsAtMillis ?? 0));
  return {
    onStage: begun.find(({contest}) => contest.status === "called") ?? null,
    begun, next: turns.find(({status}) => status === "scheduled") ?? null,
    range: {minimum: board.result.minimumMark, maximum: board.result.maximumMark},
    revealed: board.revealedAt !== null,
  };
}

/** A mark for each button, or null when there are too many for buttons. */
export function markChoices({minimum, maximum}: JudgeSheet["range"]): number[] | null {
  return maximum - minimum > 10 ? null : Array.from({length: maximum - minimum + 1}, (_, index) => minimum + index);
}

export function typedMark(value: string, {minimum, maximum}: JudgeSheet["range"]): number | null {
  const mark = /^\d{1,3}$/u.test(value.trim()) ? Number(value) : null;
  return mark !== null && mark >= minimum && mark <= maximum ? mark : null;
}

