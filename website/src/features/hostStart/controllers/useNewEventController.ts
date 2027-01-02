import {useMutation} from "@tanstack/react-query";
import {useEffect, useState, useSyncExternalStore, type FormEvent} from "react";
import type {HostStartFormat} from "../../../content/hostStart";
import {createTryItFlow} from "../../tryIt/model/tryItFlow";
import {HostStartError, type HostStartClient} from "../api/hostStartClient";
import {useHostStartClient} from "../model/hostStartClientContext";
import {emptyNewEvent, newEventProblems, type NewEventFields, type NewEventProblems, type SavedDraft} from "../model/newEvent";

export interface NewEventOptions {
  readonly organizerId: string;
  /** The format picked at sign-up; without one the form asks. */
  readonly format: HostStartFormat | null;
  /** Reading a link saves into the account's one page, so an account with several types its event in. */
  readonly canImport: boolean;
  readonly onSaved: (draft: SavedDraft) => void;
}

/** One new private event draft, typed in or read from a public event page. */
export function useNewEventController({organizerId, format, canImport, onSaved}: NewEventOptions) {
  const client = useHostStartClient();
  const [mode, setMode] = useState<"typed" | "link">("typed");
  const [fields, setFields] = useState<NewEventFields>({...emptyNewEvent, format});
  const [problems, setProblems] = useState<NewEventProblems>({});
  const saving = useMutation({retry: false, gcTime: 0, mutationFn: async (event: NewEventFields & {date: string; time: string}): Promise<SavedDraft> => {
    const name = event.name.trim().replace(/\s+/gu, " ").slice(0, 120);
    const place = event.place.trim().slice(0, 240);
    const eventId = await client.draftEvent({organizerId, name, localDate: event.date, localStartTime: event.time,
      ...(event.format ? {activity: event.format} : {}), ...(place ? {venueName: place} : {})});
    return {eventId, name, localDate: event.date, localStartTime: event.time, imported: false};
  }, onSuccess: onSaved});
  const link = useLinkImport(client, {organizerId, format: fields.format, onSaved});
  return {
    mode: canImport ? mode : "typed" as const,
    canImport,
    asksFormat: format === null,
    fields, problems,
    set: <K extends keyof NewEventFields>(key: K, value: NewEventFields[K]) => {
      setFields((current) => ({...current, [key]: value}));
      setProblems((current) => ({...current, [key]: undefined}));
    },
    submit: (event?: FormEvent) => {
      event?.preventDefault();
      const found = newEventProblems(fields, new Date());
      setProblems(found);
      const {date, time} = fields;
      if (date && time && Object.keys(found).length === 0 && !saving.isPending) saving.mutate({...fields, date, time});
    },
    saving: saving.isPending,
    error: saving.error ? HostStartError.from(saving.error) : null,
    showLink: () => setMode("link"),
    showTyped: () => setMode("typed"),
    link,
  };
}
export type NewEventController = ReturnType<typeof useNewEventController>;

/**
 * event.import-from-link through the try-it event tool's own steps
 * (features/tryIt/model/tryItFlow): read, choose, review, save. The format the
 * host picked goes onto the saved draft; if that fails, its review page asks.
 */
function useLinkImport(client: HostStartClient, {organizerId, format, onSaved}: {
  organizerId: string; format: HostStartFormat | null; onSaved: (draft: SavedDraft) => void;
}) {
  const [flow] = useState(() => createTryItFlow("event", {client: client.commands}));
  useEffect(() => {
    flow.resume();
    return () => flow.dispose();
  }, [flow]);
  const state = useSyncExternalStore(flow.subscribe, flow.getState, flow.getState);
  const confirm = async () => {
    await flow.confirm();
    const {stage} = flow.getState();
    if (stage.name !== "done" || stage.step !== "event") return;
    const {eventId, name, localDate, localStartTime} = stage.draft;
    if (format) await client.draftEvent({organizerId, eventId, activity: format}).catch(() => undefined);
    onSaved({eventId, name, localDate, localStartTime, imported: true});
  };
  return {
    state, flow,
    submit: (event?: FormEvent) => {
      event?.preventDefault();
      void flow.submit();
    },
    confirm: () => void confirm(),
  };
}
