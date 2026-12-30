import {
  reportEventContestResult,
  saveEventContestMark,
  type EventContestMarkInput,
  type EventContestReport,
} from "../../../shared/firebase/firebase";
import {liveReadErrorCode} from "../../../shared/query/useLiveRead";

/** A score or a mark someone entered, kept on this device until the server has it. */
export type PendingSend =
  | {kind: "score"; id: string; payload: EventContestReport}
  | {kind: "mark"; id: string; payload: EventContestMarkInput};
type Draft = PendingSend extends infer Send ? Send extends PendingSend ? Omit<Send, "id"> : never : never;

const storageKey = (eventId: string, uid: string) => `event-matches.unsent.${eventId}.${uid}`;
/** One of each: a newer score for the same match, or mark for the same entry, replaces the older. */
const subjectOf = (send: Draft) => send.kind === "score" ? send.payload.contestId : send.payload.entryId;

export function readPendingSends(eventId: string, uid: string): PendingSend[] {
  try {
    const saved: unknown = JSON.parse(window.localStorage.getItem(storageKey(eventId, uid)) ?? "[]");
    return Array.isArray(saved) ? saved as PendingSend[] : [];
  } catch {
    return [];
  }
}

/** False when this browser keeps nothing, such as in a private window. */
function store(eventId: string, uid: string, sends: readonly PendingSend[]): boolean {
  try {
    if (sends.length) window.localStorage.setItem(storageKey(eventId, uid), JSON.stringify(sends));
    else window.localStorage.removeItem(storageKey(eventId, uid));
    return true;
  } catch {
    return false;
  }
}

export function withPendingSend(sends: readonly PendingSend[], draft: Draft, id: string): PendingSend[] {
  return [...sends.filter((send) => send.kind !== draft.kind || subjectOf(send) !== subjectOf(draft)),
    {...draft, id} as PendingSend];
}

/** The server read it and said no, so sending it again can't help. Anything else is the connection. */
const refusals = new Set(["invalid-argument", "failed-precondition", "permission-denied", "not-found", "out-of-range"]);
export const wasRefused = (error: unknown): boolean => refusals.has(liveReadErrorCode(error) ?? "");

export {store as storePendingSends};

export function deliver(send: PendingSend): Promise<unknown> {
  return send.kind === "score" ? reportEventContestResult(send.payload) : saveEventContestMark(send.payload);
}
