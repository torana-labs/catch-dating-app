import {useMutation, useQuery} from "@tanstack/react-query";
import {useEffect, useRef, useState} from "react";
import {
  decideAgentConnection,
  getAgentConnection,
  watchWebsiteAccountAuthState,
  type DecideAgentConnectionCallablePayload,
} from "../../../shared/firebase/firebase";
import {
  agentRefusal,
  chosenOrganizer,
  connectionRequestId,
  offeredScopes,
  safeRedirect,
  tickedScopes,
  type AgentConnection,
  type AgentOrganizer,
  type AgentScope,
} from "../model/agentsModel";
import {useNewOrganizerController, type NewOrganizerController} from "./useNewOrganizerController";

export type AgentConnectPhase = "loading" | "signedOut" | "phoneNeeded" | "expired" | "failed" | "noOrganizers" | "ready" |
  "answered" | "unsafe";

export interface AgentConnectController {
  phase: AgentConnectPhase;
  connection: AgentConnection | null;
  organizer: AgentOrganizer | null;
  chooseOrganizer: (organizerId: string) => void;
  /** What this member may allow for the chosen organizer. */
  scopes: readonly AgentScope[];
  ticked: readonly string[];
  tick: (scopeId: string, ticked: boolean) => void;
  canAllow: boolean;
  deciding: "approve" | "deny" | null;
  decideFailed: boolean;
  /** Sets up an organizer for a member who manages none, then goes on with the same request. */
  newOrganizer: NewOrganizerController;
  allow: () => void;
  cancel: () => void;
  /** Opens the agent again, for a browser that blocked or dismissed the first try. */
  returnToAgent: () => void;
  refresh: () => void;
}

/**
 * The consent page: reads the agent's request (?connect=) once the member is
 * signed in, holds their organizer and ticks, and sends one answer. The
 * answer's address carries a one-time code, so it stays in this page's memory
 * and goes only to the browser's address bar, never to a log or to analytics.
 */
export function useAgentConnectController(): AgentConnectController {
  const [requestId] = useState(() => typeof window === "undefined" ? null : connectionRequestId(window.location.search));
  const [identity, setIdentity] = useState<{uid: string | null; loaded: boolean}>({uid: null, loaded: false});
  const [chosen, setChosen] = useState<string | null>(null);
  const [choices, setChoices] = useState<Readonly<Record<string, boolean>>>({});
  const [redirectUrl, setRedirectUrl] = useState<string | null>(null);
  // Set in the same tick as the first press, before React can draw the buttons disabled.
  const answering = useRef(false);
  useEffect(() => watchWebsiteAccountAuthState((user) => {
    setIdentity({uid: user?.uid ?? null, loaded: true});
    // Another account starts from the unticked state; one person's ticks never answer for the next.
    setChosen(null);
    setChoices({});
  }), []);
  const {uid} = identity;

  const request = useQuery({queryKey: ["agent-connect", uid, requestId], enabled: Boolean(uid && requestId), retry: false,
    gcTime: 0, staleTime: Infinity, queryFn: () => getAgentConnection({requestId: requestId!})});
  const newOrganizer = useNewOrganizerController(uid, () => void request.refetch());
  const connection = request.data ?? null;
  const organizer = chosenOrganizer(connection?.organizers ?? [], chosen);
  const scopes = offeredScopes(connection?.scopes ?? [], organizer?.role);
  const ticked = tickedScopes(scopes, choices);

  const decision = useMutation({retry: false, gcTime: 0,
    mutationFn: (answer: DecideAgentConnectionCallablePayload) => decideAgentConnection(answer),
    onSuccess: (answer) => {
      setRedirectUrl(answer.redirectUrl);
      open(answer.redirectUrl);
    },
    onError: () => {answering.current = false;},
  });

  function open(url: string) {
    if (safeRedirect(url)) window.location.assign(url);
  }
  function answer(payload: DecideAgentConnectionCallablePayload) {
    if (answering.current) return;
    answering.current = true;
    decision.mutate(payload);
  }

  const refusal = decision.error ? agentRefusal(decision.error) : request.error ? agentRefusal(request.error) : null;
  const phase: AgentConnectPhase = !requestId ? "expired" :
    redirectUrl !== null ? safeRedirect(redirectUrl) ? "answered" : "unsafe" :
      !identity.loaded ? "loading" :
        !uid ? "signedOut" :
          refusal === "expired" ? "expired" :
            refusal === "phone" ? "phoneNeeded" :
              request.isFetching ? "loading" :
                !connection ? "failed" :
                  connection.organizers.length === 0 ? "noOrganizers" : "ready";
  const canAllow = phase === "ready" && organizer !== null && ticked.length > 0 && !decision.isPending;
  return {
    phase, connection, organizer, scopes, ticked, canAllow, newOrganizer,
    chooseOrganizer: setChosen,
    tick: (scopeId, value) => setChoices((current) => ({...current, [scopeId]: value})),
    deciding: decision.isPending ? decision.variables.decision : null,
    decideFailed: decision.isError,
    allow: () => {
      if (canAllow && requestId) answer({requestId, decision: "approve", organizerId: organizer.organizerId, scopes: ticked});
    },
    cancel: () => {
      if (requestId) answer({requestId, decision: "deny"});
    },
    returnToAgent: () => {
      if (redirectUrl !== null) open(redirectUrl);
    },
    refresh: () => {
      decision.reset();
      void request.refetch();
    },
  };
}
