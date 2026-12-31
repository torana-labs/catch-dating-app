import {useInfiniteQuery} from "@tanstack/react-query";
import {useState} from "react";
import {listAskOutmoreQuestions, type AskOutmorePage, type AskOutmoreQuestion, type AskOutmoreShow} from "../api/askOutmoreRepository";

export interface AskOutmoreController {
  show: AskOutmoreShow;
  setShow: (show: AskOutmoreShow) => void;
  questions: AskOutmoreQuestion[];
  /** Whether it answers now, and what this month has cost; null until the first page. */
  status: Pick<AskOutmorePage, "on" | "month"> | null;
  loadState: "loading" | "error" | "ready";
  retry: () => void;
  /** Loads the next page; null when there is none, or one is on its way. */
  more: (() => void) | null;
}

/** What people asked on the website: the ones no page answered first. */
export function useAskOutmoreController(): AskOutmoreController {
  const [show, setShow] = useState<AskOutmoreShow>("unanswered");
  const query = useInfiniteQuery({
    queryKey: ["admin", "askOutmore", show],
    queryFn: ({pageParam}) => listAskOutmoreQuestions(show, pageParam),
    initialPageParam: null as string | null,
    getNextPageParam: (page) => page.nextCursor,
  });
  return {
    show, setShow,
    questions: query.data?.pages.flatMap((page) => page.questions) ?? [],
    status: query.data?.pages[0] ?? null,
    loadState: query.data ? "ready" : query.isError ? "error" : "loading",
    retry: () => void query.refetch(),
    more: query.hasNextPage && !query.isFetchingNextPage ? () => void query.fetchNextPage() : null,
  };
}
