import {useInfiniteQuery} from "@tanstack/react-query";
import {listAgentFeatureRequests} from "../api/agentFeatureRequestsRepository";

/** Settings → Assistants: what organizers' agents couldn't do, a page at a time. */
export function useAgentFeatureRequests({enabled}: {enabled: boolean}) {
  const pages = useInfiniteQuery({
    enabled,
    queryKey: ["settings", "agent-feature-requests"],
    queryFn: ({pageParam}) => listAgentFeatureRequests(pageParam),
    initialPageParam: null as string | null,
    getNextPageParam: (page) => page.nextCursor,
  });
  return {pages, requests: pages.data?.pages.flatMap((page) => page.requests) ?? []};
}

export type AgentFeatureRequestsController = ReturnType<typeof useAgentFeatureRequests>;
