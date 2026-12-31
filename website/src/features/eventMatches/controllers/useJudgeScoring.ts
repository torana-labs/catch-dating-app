import {useEffect, useState} from "react";
import {judgeCopy as copy} from "../../../content/eventMatches";
import {
  signOutWebsiteAccount,
  watchOwnEventMarks,
  watchWebsiteAccountAuthState,
  type EventContestMarks,
} from "../../../shared/firebase/firebase";
import {useLiveRead} from "../../../shared/query/useLiveRead";
import {judgeSheet} from "../model/judging";
import {useEventBoard} from "./useEventBoard";
import {useNow, useOfflineSince} from "../../../shared/moment/useMoment";
import {usePendingSends} from "./usePendingSends";

/** One judge's page. Being a judge is the host's to grant; rules decide what the page can read. */
export function useJudgeScoring(eventId: string) {
  const [account, setAccount] = useState<{uid: string | null; phone: string | null; loaded: boolean}>(
    {uid: null, phone: null, loaded: false});
  useEffect(() => watchWebsiteAccountAuthState((user) =>
    setAccount({uid: user?.uid ?? null, phone: user?.phoneNumber ?? null, loaded: true})), []);
  const {uid, phone, loaded} = account;
  const read = useEventBoard(eventId, uid);
  const {board} = read;
  const marks = useLiveRead<EventContestMarks>(uid && board ? `${eventId}/${uid}` : null, (onValue, onError) =>
    watchOwnEventMarks(eventId, uid!, onValue, onError));
  const queue = usePendingSends(eventId, uid, copy.saveFailed);
  const now = useNow();
  const offlineSince = useOfflineSince();
  const sheet = board && marks.data ? judgeSheet(board, marks.data, queue.sends) : null;
  const phase = !loaded ? "loading" as const : !uid ? "signedOut" as const :
    read.status === "refused" ? "notJudge" as const :
      read.status === "failed" || marks.status === "error" ? "failed" as const :
        read.status === "pending" || (board && marks.status === "pending") ? "loading" as const :
          board === null ? "noTurns" as const : sheet === null ? "notJudged" as const : "ready" as const;
  return {
    phase, phone, board, sheet, now, offlineSince, busy: queue.busy, problem: queue.problem,
    save: (entryId: string, mark: number, note: string) =>
      queue.send({kind: "mark", payload: {eventId, entryId, mark, ...(note.trim() ? {note: note.trim()} : {})}}),
    retry: read.retry,
    changeAccount: () => void signOutWebsiteAccount(),
  };
}

export type JudgeScoringController = ReturnType<typeof useJudgeScoring>;
