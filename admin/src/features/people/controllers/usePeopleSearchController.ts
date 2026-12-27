import {useQuery} from "@tanstack/react-query";
import {useCallback, useState} from "react";
import {adminQueryKeys} from "../../../shared/query/queryKeys";
import {
  findPeople,
  type PeopleSearchResult,
  type PersonRow,
} from "../api/peopleRepository";

export interface PeopleSearchController {
  draft: string;
  submitted: string;
  result: PeopleSearchResult | null;
  rows: PersonRow[];
  selected: PersonRow | null;
  loadState: "idle" | "loading" | "error" | "ready";
  setDraft: (value: string) => void;
  search: () => void;
  retry: () => void;
  select: (uid: string | null) => void;
}

/**
 * What People sends for a typed search. A pasted record path, users/{uid},
 * or uid:{uid} becomes the bare user id, so the server matches it exactly;
 * anything else is sent as typed.
 */
export function peopleSearchQuery(input: string): string {
  const trimmed = input.trim();
  const prefixed = trimmed.replace(/^\/+/u, "")
    .match(/^(?:users\/|uid:\s*)([A-Za-z0-9_-]{1,128})\/?$/iu);
  return (prefixed?.[1] ?? trimmed).slice(0, 120);
}

/**
 * People (board AdminPeople): search by name, phone or user id. A search
 * runs only when submitted, because the server logs each one with the
 * searcher's name.
 */
export function usePeopleSearchController(): PeopleSearchController {
  const [draft, setDraft] = useState("");
  const [submitted, setSubmitted] = useState("");
  const [selectedUid, setSelectedUid] = useState<string | null>(null);
  const query = useQuery({
    queryKey: adminQueryKeys.people.search(submitted),
    queryFn: () => findPeople(submitted),
    enabled: submitted.length > 0,
  });
  const rows = query.data?.rows ?? [];
  const search = useCallback(() => {
    const next = peopleSearchQuery(draft);
    setSubmitted(next);
    setSelectedUid(null);
  }, [draft]);
  return {
    draft,
    submitted,
    result: query.data ?? null,
    rows,
    selected: rows.find((row) => row.uid === selectedUid) ?? rows[0] ?? null,
    loadState: !submitted ? "idle" : query.isPending ? "loading" :
      query.data ? "ready" : "error",
    setDraft,
    search,
    retry: () => void query.refetch(),
    select: setSelectedUid,
  };
}
