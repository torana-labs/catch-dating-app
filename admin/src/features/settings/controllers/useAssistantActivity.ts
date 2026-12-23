import {useInfiniteQuery} from "@tanstack/react-query";
import {listAssistantActivity} from "../api/assistantConnectionRepository";

/** One assistant's calls, a page at a time. */
export function useAssistantActivity(clientId: string) {
  const pages = useInfiniteQuery({
    queryKey: ["settings", "assistant-activity", clientId],
    queryFn: ({pageParam}) => listAssistantActivity(clientId, pageParam),
    initialPageParam: null as string | null,
    getNextPageParam: (page) => page.nextCursor,
  });
  return {pages, entries: pages.data?.pages.flatMap((page) => page.entries) ?? []};
}
