import {useQuery} from "@tanstack/react-query";
import {useState} from "react";
import {errorText} from "../../../shared/errors/errorText";
import {loadHostSources, type HostSources, type HostSourcesRange} from "../api/hostSourcesRepository";

export interface HostSourcesController {
  range: HostSourcesRange;
  includeTest: boolean;
  data: HostSources | null;
  loadState: "loading" | "error" | "ready";
  /** The server's own reason, when it gave one. */
  loadError: string | null;
  setRange: (range: HostSourcesRange) => void;
  toggleTests: () => void;
  retry: () => void;
}

/** Host leads by page and campaign, for a range. */
export function useHostSourcesController(): HostSourcesController {
  const [range, setRange] = useState<HostSourcesRange>("90d");
  const [includeTest, setIncludeTest] = useState(false);
  const query = useQuery({queryKey: ["admin", "hostSources", range, includeTest], queryFn: () => loadHostSources({range, includeTest})});
  return {range, includeTest, data: query.data ?? null,
    loadState: query.data ? "ready" : query.isError ? "error" : "loading",
    loadError: query.error ? errorText(query.error, "") || null : null,
    setRange, toggleTests: () => setIncludeTest((current) => !current), retry: () => void query.refetch()};
}
