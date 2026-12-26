import {useInfiniteQuery} from "@tanstack/react-query";
import {useState} from "react";
import {listAgentActivity} from "../../../shared/firebase/firebase";
import type {AgentActivityEntry} from "../model/agentsModel";

export interface AgentActivityController {
  /** The agent whose activity is open, by its connection. */
  openId: string | null;
  toggle: (connectionId: string) => void;
  phase: "loading" | "failed" | "ready";
  entries: readonly AgentActivityEntry[];
  today: {people: number; exports: number};
  /** Null when there is no more to show. */
  showMore: (() => void) | null;
  loadingMore: boolean;
  retry: () => void;
}

/** What one connected agent did in the last 30 days, read when it is opened. */
export function useAgentActivityController(uid: string | null, organizerId: string | null): AgentActivityController {
  const [openId, setOpenId] = useState<string | null>(null);
  const list = useInfiniteQuery({
    queryKey: ["host-agent-activity", uid, organizerId, openId],
    enabled: Boolean(uid && organizerId && openId), retry: false, gcTime: 0,
    initialPageParam: null as string | null,
    queryFn: ({pageParam}) => listAgentActivity({organizerId: organizerId ?? "", connectionId: openId ?? "",
      ...(pageParam ? {cursor: pageParam} : {})}),
    getNextPageParam: (page) => page.nextCursor,
  });
  const pages = list.data?.pages ?? [];
  return {
    openId,
    toggle: (connectionId) => setOpenId((current) => current === connectionId ? null : connectionId),
    // A later page that fails keeps what is already shown.
    phase: pages.length ? "ready" : list.isError ? "failed" : "loading",
    entries: pages.flatMap((page) => page.entries),
    today: pages[0]?.today ?? {people: 0, exports: 0},
    showMore: list.hasNextPage ? () => void list.fetchNextPage() : null,
    loadingMore: list.isFetchingNextPage,
    retry: () => void list.refetch(),
  };
}
