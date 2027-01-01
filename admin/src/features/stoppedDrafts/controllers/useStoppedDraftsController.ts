import {useQuery} from "@tanstack/react-query";
import {useState} from "react";
import {errorText} from "../../../shared/errors/errorText";
import {loadStoppedDrafts, type StoppedDrafts, type StoppedDraftsQuery} from "../api/stoppedDraftsRepository";

export interface StoppedDraftsController {
  filters: StoppedDraftsQuery;
  data: StoppedDrafts | null;
  loadState: "loading" | "error" | "ready";
  /** The server's own reason, when it gave one. */
  loadError: string | null;
  toggle: (filter: keyof StoppedDraftsQuery) => void;
  retry: () => void;
}

/** Drafts hosts started with a website tool and left. */
export function useStoppedDraftsController(): StoppedDraftsController {
  const [filters, setFilters] = useState<StoppedDraftsQuery>({includeClaimed: false, includeTest: false});
  const query = useQuery({queryKey: ["admin", "stoppedDrafts", filters], queryFn: () => loadStoppedDrafts(filters)});
  return {filters, data: query.data ?? null,
    loadState: query.data ? "ready" : query.isError ? "error" : "loading",
    loadError: query.error ? errorText(query.error, "") || null : null,
    toggle: (filter) => setFilters((current) => ({...current, [filter]: !current[filter]})), retry: () => void query.refetch()};
}
