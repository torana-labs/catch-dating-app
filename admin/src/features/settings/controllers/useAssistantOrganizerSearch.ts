import {useQuery} from "@tanstack/react-query";
import {useDeferredValue, useState} from "react";
import {searchAssistantOrganizers} from "../api/assistantConnectionRepository";

/** The Sales hosts whose name matches, for limiting an assistant to some of them. */
export function useAssistantOrganizerSearch() {
  const [query, setQuery] = useState("");
  const searched = useDeferredValue(query.trim());
  const organizers = useQuery({
    enabled: searched.length >= 2,
    queryKey: ["settings", "assistant-organizers", searched],
    queryFn: () => searchAssistantOrganizers(searched),
  });
  return {query, setQuery, organizers};
}
