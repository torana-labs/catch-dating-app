import {useMutation, useQuery} from "@tanstack/react-query";
import {createContext, createElement, useContext, useEffect, useRef, useState, type ReactNode} from "react";
import {createTryItAction, createTryItCommandClient, type TryItAction, type TryItCommandClient} from "../../../shared/api/tryItCommands";
import {watchWebsiteAccountAuthState, type TryItDrafts, type TryItDraftsLinkStatus} from "../../../shared/firebase/firebase";
import {siteTryItDraftsClient, type TryItDraftsClient} from "../model/tryItDrafts";
import {tryItSessionDraft} from "./useTryItToolController";

const draftsClientContext = createContext<TryItDraftsClient>(siteTryItDraftsClient);

/**
 * Gives the drafts offer inside `children` this client.
 *
 * @internal stories and tests answer the calls themselves
 */
export function provideTryItDraftsClient(client: TryItDraftsClient, children: ReactNode): ReactNode {
  return createElement(draftsClientContext.Provider, {value: client}, children);
}

const draftsKey = (uid: string | null) => ["try-it-drafts", uid];

/**
 * The end of a tool: until when what it made is kept, and the link to it.
 * While our own WhatsApp message is off, or could not be sent, the visitor
 * sends the link to themselves instead. A failed read only hides the date.
 */
export function useTryItComeBack(uid: string | null) {
  const client = useContext(draftsClientContext);
  const drafts = useQuery({queryKey: draftsKey(uid), enabled: Boolean(uid), retry: false, gcTime: 0, staleTime: 0, queryFn: () => client.read()});
  const sending = useMutation({retry: false, gcTime: 0, mutationFn: () => client.sendLink()});
  const status: TryItDraftsLinkStatus | null = sending.isError ? "failed" : sending.data ?? null;
  return {
    drafts: drafts.data ?? null,
    status,
    sending: sending.isPending,
    /** Our number sends it; otherwise the button opens the visitor's own WhatsApp. */
    send: drafts.data?.whatsapp.link && (status === null || status === "sent" || status === "already_sent") ? () => sending.mutate() : null,
  };
}

export type DraftsPhase = "loading" | "signedOut" | "phoneNeeded" | "failed" | "empty" | "ready";
export interface DraftsPageController {
  readonly phase: DraftsPhase;
  readonly drafts: TryItDrafts | null;
  readonly phone: string | null;
  /** Keeps the drafts 30 more days; null when nothing would delete them. */
  readonly keep: (() => void) | null;
  readonly keeping: "idle" | "busy" | "done" | "failed";
  /** Remembers one of the draft events for this tab, so the tool its link opens uses it. */
  readonly remember: (event: TryItDrafts["events"][number]) => void;
  readonly refresh: () => void;
}

/** The Your drafts page: what the try-it tools made for the signed-in phone number, and keeping it longer. */
export function useDraftsPageController(options: {client?: TryItCommandClient} = {}): DraftsPageController {
  const draftsClient = useContext(draftsClientContext);
  const [identity, setIdentity] = useState<{uid: string | null; phone: string | null; loaded: boolean}>({uid: null, phone: null, loaded: false});
  useEffect(() => watchWebsiteAccountAuthState((user) => setIdentity({uid: user?.uid ?? null, phone: user?.phoneNumber ?? null, loaded: true})), []);
  const {uid, phone, loaded} = identity;
  const list = useQuery({queryKey: draftsKey(uid), enabled: Boolean(uid && phone), retry: false, gcTime: 0, queryFn: () => draftsClient.read()});
  const drafts = list.data ?? null;
  // One key per ask, kept while it fails, so a retry is the same request.
  const action = useRef<TryItAction<"workspace.ensure"> | null>(null);
  const keeping = useMutation({retry: false, gcTime: 0, mutationFn: async ({name, marketId}: {name: string; marketId: string}) => {
    action.current ??= createTryItAction(options.client ?? createTryItCommandClient(), "workspace.ensure");
    // There is nothing to review: keeping them only moves the date, so it applies with no preview to match.
    const call = await action.current.apply({organizerName: name, marketId}, "");
    if (!call.ok) throw new Error(call.problem);
    action.current = null;
    await list.refetch();
  }});
  const organizer = drafts?.organizer ?? null;
  const marketId = organizer?.marketId ?? null;
  const phase: DraftsPhase = !loaded ? "loading" : !uid ? "signedOut" : !phone ? "phoneNeeded" : list.isPending ? "loading" :
    !drafts ? "failed" : organizer ? "ready" : "empty";
  return {
    phase, drafts, phone,
    keep: organizer && marketId && drafts?.deletesAt ? () => {
      if (!keeping.isPending) keeping.mutate({name: organizer.name, marketId});
    } : null,
    keeping: keeping.isPending ? "busy" : keeping.isError ? "failed" : keeping.isSuccess ? "done" : "idle",
    remember: ({eventId, name, localDate, localStartTime}) => {
      if (uid) tryItSessionDraft.write({uid, eventId, name, localDate, localStartTime});
    },
    refresh: () => void list.refetch(),
  };
}
