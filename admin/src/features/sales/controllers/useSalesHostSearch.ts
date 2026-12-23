import {keepPreviousData, useQuery} from "@tanstack/react-query";
import {listSalesAccounts} from "../api/salesRepository";

/** Hosts whose name or city holds a word, for picking one. Never the host itself, nor an archived one. */
export function useSalesHostSearch(text: string, excludedId: string) {
  const word = text.trim().split(/\s+/u)[0] ?? "";
  const enabled = word.length <= 80 && /[A-Za-z0-9]{2}/u.test(word);
  const found = useQuery({
    queryKey: ["sales", "host-search", word.toLocaleLowerCase()],
    queryFn: () => listSalesAccounts({limit: 25, query: word}),
    enabled,
    placeholderData: keepPreviousData,
  });
  const wanted = text.trim().toLocaleLowerCase();
  return {
    enabled,
    isFailed: found.isError,
    isLoading: enabled && (found.isPending || found.isPlaceholderData),
    // The server matches one word; the rest of what was typed narrows it here.
    hosts: (enabled ? found.data?.rows ?? [] : []).filter((row) => row.organizerId !== excludedId &&
      row.researchStatus !== "archived" && `${row.name} ${row.city ?? ""}`.toLocaleLowerCase().includes(wanted)).slice(0, 6),
  };
}
