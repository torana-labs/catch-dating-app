import {useMutation, useQuery} from "@tanstack/react-query";
import {useRef, useState} from "react";
import {errorText} from "../../../shared/errors/errorText";
import {useAdminPendingOperationGuard} from "../../../shared/pendingOperation";
import {adminQueryKeys} from "../../../shared/query/queryKeys";
import {
  loadOrganizerOverview,
  refreshOrganizerEvents,
  type OrganizerOverview,
} from "../api/organizerRecordsRepository";

export interface OrganizerOverviewController {
  overview: OrganizerOverview | null;
  loadState: "loading" | "error" | "ready";
  loadError: string | null;
  refresh: () => void;
  /** Pages staff paste to read instead of the calendar links on the organizer's page. */
  eventLinks: string;
  setEventLinks: (value: string) => void;
  /** Why the pasted links can't be read, or null. */
  eventLinksError: string | null;
  /** Reads new events from the pasted links, or the organizer's calendar links; they go through the publication policy. */
  checkForEvents: () => Promise<void>;
  isCheckingForEvents: boolean;
}

/** The most pages one check may read, as the callable allows. */
export const maxEventLinks = 10;

/**
 * The pasted links as the callable takes them: split on spaces and new lines,
 * duplicates dropped. Empty means "read the organizer's own calendar links".
 */
export function parseEventLinks(value: string): {urls: string[]; error: string | null} {
  const urls = [...new Set(value.split(/\s+/u).filter(Boolean))];
  if (urls.some((url) => !/^https?:\/\/\S+$/u.test(url) || url.length > 2000)) {
    return {urls, error: "Each link must start with http:// or https://."};
  }
  if (urls.length > maxEventLinks) return {urls, error: `Paste at most ${maxEventLinks} links.`};
  return {urls, error: null};
}

/** The Overview tab of one organizer page. */
export function useOrganizerOverviewController(
  organizerId: string,
  {onError, onNotice}: {onError: (message: string | null) => void; onNotice: (message: string) => void}
): OrganizerOverviewController {
  const query = useQuery({
    queryKey: adminQueryKeys.organizers.overview(organizerId),
    queryFn: () => loadOrganizerOverview(organizerId),
    retry: false,
  });
  const {beginOperation, endOperation} = useAdminPendingOperationGuard();
  const checking = useMutation({mutationFn: refreshOrganizerEvents});
  // A retry of the same check keeps its request id, so the server replays it;
  // new links are new content, so they start a new request.
  const requestId = useRef<string | null>(null);
  const [eventLinks, setLinks] = useState("");
  const parsed = parseEventLinks(eventLinks);
  const setEventLinks = (value: string) => {
    requestId.current = null;
    setLinks(value);
  };
  const checkForEvents = async () => {
    if (parsed.error) {
      onError(parsed.error);
      return;
    }
    const operation = beginOperation();
    if (!operation) return;
    requestId.current ??= `refresh-${crypto.randomUUID()}`;
    onError(null);
    try {
      const result = await checking.mutateAsync({requestId: requestId.current, organizerId, urls: parsed.urls});
      requestId.current = null;
      onNotice(`Reading ${result.urls.length} page${result.urls.length === 1 ? "" : "s"} for new events. ` +
        "Any that need a person reach the Inbox when the read finishes.");
    } catch (error) {
      onError(errorText(error, "The check for new events did not start. Try again."));
    } finally {
      endOperation(operation);
    }
  };
  return {
    eventLinks,
    setEventLinks,
    eventLinksError: parsed.error,
    checkForEvents,
    isCheckingForEvents: checking.isPending,
    overview: query.data ?? null,
    loadState: query.data ? "ready" : query.isError ? "error" : "loading",
    loadError: query.error ? errorText(query.error, "This organizer could not be loaded. Try again.") : null,
    refresh: () => void query.refetch(),
  };
}
