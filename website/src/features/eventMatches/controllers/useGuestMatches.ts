import {useMemo} from "react";
import {useQuery} from "@tanstack/react-query";
import {guestMatchesCopy as copy} from "../../../content/eventMatches";
import {
  manageWebsiteEventEntry,
  watchEventProgressionKind,
  type EventBoard,
  type EventEntryView,
} from "../../../shared/firebase/firebase";
import {websiteQueryKeys} from "../../../shared/query/queryKeys";
import {useLiveRead} from "../../../shared/query/useLiveRead";
import {contestStageOf} from "../model/eventBoard";
import {useEventBoard} from "./useEventBoard";
import {useNow, useOfflineSince} from "../../../shared/moment/useMoment";
import {usePendingSends} from "./usePendingSends";

/** One guest's matches or stage turn. The page shows nothing for events that move on another way. */
export function useGuestMatches(eventId: string, uid: string) {
  const kind = useLiveRead<EventBoard["progression"]["kind"] | null>(`${eventId}/${uid}`, (onValue, onError) =>
    watchEventProgressionKind(eventId, onValue, onError));
  const planned = contestStageOf(kind.data);
  const read = useEventBoard(eventId, planned ? uid : null);
  const {board} = read;
  // A new draw can change who a guest plays as; a result never does.
  const draw = board?.entries.map(({entryId}) => entryId).join(" ") ?? null;
  const own = useQuery<EventEntryView["playing"]>({
    enabled: draw !== null,
    queryKey: websiteQueryKeys.eventMatches.playing(eventId, uid, draw),
    queryFn: async () => (await manageWebsiteEventEntry({eventId, action: "view"})).playing,
    // Tries without a connection too, so the page can say so instead of waiting.
    networkMode: "always", retry: 1, staleTime: Infinity,
  });
  const playing = own.data ?? null;
  const mine = useMemo(() => new Set(playing?.map(({entryId}) => entryId)), [playing]);
  const queue = usePendingSends(eventId, uid, copy.sendFailed);
  const now = useNow();
  const offlineSince = useOfflineSince();
  return {
    eventId, board, mine, playing, now, offlineSince, queue,
    stage: contestStageOf(board?.progression.kind) ?? planned,
    status: read.status === "pending" || (board !== null && own.isPending) ? "loading" as const :
      read.status === "failed" || own.isError ? "failed" as const :
        board === null ? "notYet" as const : "ready" as const,
    retry: () => {
      if (read.status === "failed") read.retry();
      else void own.refetch();
    },
  };
}

export type GuestMatchesController = ReturnType<typeof useGuestMatches>;
