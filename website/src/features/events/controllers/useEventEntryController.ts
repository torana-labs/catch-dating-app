import {useState, useSyncExternalStore} from "react";
import {useMutation, useQuery, useQueryClient} from "@tanstack/react-query";
import {eventEntryCopy as copy} from "../../../content/events";
import {errorText} from "../../../shared/errors/errorText";
import {manageWebsiteEventEntry, type EventEntryView} from "../../../shared/firebase/firebase";
import {eventEntryLink, invitedEntryId} from "../model/eventEntryLink";

type Change = {action: "start"; name?: string} | {action: "join"; entryId: string} | {action: "leave"};
const never = () => () => undefined;

/** The pair or team a link on this page points to; null while the server renders. */
export function useInvitedEntry(eventId: string): string | null {
  return useSyncExternalStore(never, () => invitedEntryId(eventId), () => null);
}

/** One booked guest's pair or team. The server decides every change. */
export function useEventEntryController(eventId: string, uid: string) {
  const invitedId = useInvitedEntry(eventId);
  const [name, setName] = useState("");
  const [message, setMessage] = useState("");
  const cache = useQueryClient();
  const queryKey = ["event-entry", eventId, uid];
  const query = useQuery<EventEntryView>({queryKey, retry: 1,
    queryFn: () => manageWebsiteEventEntry({eventId, action: "view", ...(invitedId && {entryId: invitedId})})});
  const mutation = useMutation({retry: false,
    mutationFn: (change: Change) => manageWebsiteEventEntry({eventId, ...change}),
    onMutate: () => setMessage(""),
    onSuccess: (view) => { cache.setQueryData(queryKey, view); setName(""); },
    onError: (error) => {
      setMessage(errorText(error, copy.failed));
      // Someone else may have filled or closed the team meanwhile.
      void cache.invalidateQueries({queryKey});
    }});

  async function invite(entryId: string, entryName: string) {
    const url = eventEntryLink(eventId, entryId);
    try {
      if (navigator.share) {
        await navigator.share({title: copy.shareTitle(entryName), url});
        return;
      }
      await navigator.clipboard.writeText(url);
      setMessage(copy.copied);
    } catch (error) {
      // A dismissed share sheet is not a failure.
      if (error instanceof DOMException && error.name === "AbortError") return;
      setMessage(copy.copyFailed(url));
    }
  }

  return {
    view: query.data ?? null, loading: query.isPending, failed: query.isError && !query.data,
    invited: invitedId !== null, name, setName, message, pending: mutation.isPending, invite,
    start: () => mutation.mutate({action: "start", ...(name.trim() && {name: name.trim()})}),
    join: (entryId: string) => mutation.mutate({action: "join", entryId}),
    leave: () => mutation.mutate({action: "leave"}),
    retry: () => void query.refetch(),
  };
}
