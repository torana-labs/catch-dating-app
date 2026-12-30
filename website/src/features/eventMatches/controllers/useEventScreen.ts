import {useQuery} from "@tanstack/react-query";
import {getEventScreen, type EventScreen} from "../../../shared/firebase/firebase";
import {websiteQueryKeys} from "../../../shared/query/queryKeys";
import {liveReadErrorCode} from "../../../shared/query/useLiveRead";
import {useNow} from "../../../shared/moment/useMoment";

const POLL_MILLIS = 15_000;
/** Nobody taps this screen, so a link that stopped working is asked about less often, never given up. */
const GONE_POLL_MILLIS = 60_000;

/** The big screen: read through its link again and again, keeping the last picture when a read fails. */
export function useEventScreen(eventId: string, token: string) {
  const gone = (error: unknown) => ["not-found", "invalid-argument"].includes(liveReadErrorCode(error) ?? "");
  const query = useQuery<EventScreen>({
    queryKey: websiteQueryKeys.eventMatches.screen(eventId, token),
    queryFn: () => getEventScreen({eventId, token}),
    // Runs without a connection too, so the page itself can say it has none.
    networkMode: "always", refetchIntervalInBackground: true, retry: false,
    refetchInterval: ({state}) => gone(state.error) ? GONE_POLL_MILLIS : POLL_MILLIS,
  });
  const now = useNow();
  return {
    screen: query.data ?? null, now,
    // One missed read is not news; the picture is stale after a few.
    offlineSince: query.isError && !gone(query.error) && now - query.dataUpdatedAt > 3 * POLL_MILLIS ? query.dataUpdatedAt : null,
    status: gone(query.error) ? "gone" as const : query.data ? "ready" as const : query.isError ? "failed" as const : "loading" as const,
  };
}

export type EventScreenController = ReturnType<typeof useEventScreen>;
