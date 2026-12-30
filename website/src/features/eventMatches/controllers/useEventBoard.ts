import {useEffect, useState} from "react";
import {watchEventBoard, type EventBoardRecord} from "../../../shared/firebase/firebase";
import {liveReadErrorCode, useLiveRead} from "../../../shared/query/useLiveRead";

const ASK_AGAIN_MILLIS = 20_000;

export type BoardRead =
  | {status: "pending" | "failed"; board: null}
  /** The host has not shown it, or this person may not see it. */
  | {status: "refused"; board: null}
  | {status: "ready"; board: EventBoardRecord | null};

/**
 * One event's board, live. A refused listener stops for good, and showing the
 * matches is what lets guests in, so this asks again until it is let in.
 */
export function useEventBoard(eventId: string, uid: string | null): BoardRead & {retry: () => void} {
  const [attempt, setAttempt] = useState(0);
  const [refusedFor, setRefusedFor] = useState<string | null>(null);
  const key = uid && eventId ? `${eventId}/${uid}` : null;
  const read = useLiveRead<EventBoardRecord | null>(key === null ? null : `${key}/${attempt}`,
    (onValue, onError) => watchEventBoard(eventId, onValue, onError));
  const refused = read.status === "error" && liveReadErrorCode(read.error) === "permission-denied";
  const {status} = read;
  useEffect(() => {
    if (status === "success") setRefusedFor(null);
    if (status !== "error") return;
    setRefusedFor(refused ? key : null);
    const timer = window.setTimeout(() => setAttempt((count) => count + 1), ASK_AGAIN_MILLIS);
    return () => window.clearTimeout(timer);
  }, [key, refused, status]);
  const retry = () => setAttempt((count) => count + 1);
  if (read.status === "success") return {status: "ready", board: read.data, retry};
  // Asking again is not news: the page keeps saying what it said.
  if (refused || (read.status === "pending" && key !== null && refusedFor === key)) return {status: "refused", board: null, retry};
  return {status: read.status === "error" ? "failed" : "pending", board: null, retry};
}
