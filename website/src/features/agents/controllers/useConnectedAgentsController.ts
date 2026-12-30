import {useMutation, useQuery, useQueryClient} from "@tanstack/react-query";
import {useEffect, useRef, useState} from "react";
import {
  disconnectAgent,
  listAgentConnections,
  watchWebsiteAccountAuthState,
  type ListAgentConnectionsCallableResponse,
} from "../../../shared/firebase/firebase";
import {agentName, withoutAgent, type ConnectedAgent, type ConnectedOrganizer} from "../model/agentsModel";
import {useAgentAccessController, type AgentAccessController} from "./useAgentAccessController";
import {useAgentActivityController, type AgentActivityController} from "./useAgentActivityController";
import {useAgentApprovalsController, type AgentApprovalsController} from "./useAgentApprovalsController";

export type ConnectedAgentsPhase = "loading" | "signedOut" | "noOrganizers" | "failed" | "ready";

export interface ConnectedAgentsController {
  approvals: AgentApprovalsController;
  activity: AgentActivityController;
  access: AgentAccessController;
  phase: ConnectedAgentsPhase;
  organizers: readonly ConnectedOrganizer[];
  organizer: ConnectedOrganizer | null;
  selectOrganizer: (organizerId: string) => void;
  /** The agent the open confirmation names. */
  confirming: ConnectedAgent | null;
  askDisconnect: (agent: ConnectedAgent) => void;
  keep: () => void;
  disconnect: () => void;
  disconnecting: boolean;
  /** How the last disconnect ended, by the agent's name. */
  result: {agent: string; ok: boolean} | null;
  copied: "copied" | "failed" | null;
  copyAddress: (address: string) => void;
  refresh: () => void;
}

function initialOrganizerId(): string | null {
  return typeof window === "undefined" ? null : new URLSearchParams(window.location.search).get("organizerId");
}

/** The signed-in member's connected agents, by organizer, and ending one of them. */
export function useConnectedAgentsController(): ConnectedAgentsController {
  const queryClient = useQueryClient();
  const [identity, setIdentity] = useState<{uid: string | null; loaded: boolean}>({uid: null, loaded: false});
  // A link may preselect its organizer (?organizerId=); one the member doesn't manage is ignored.
  const [chosen, setChosen] = useState<string | null>(initialOrganizerId);
  const [confirming, setConfirming] = useState<ConnectedAgent | null>(null);
  const [result, setResult] = useState<ConnectedAgentsController["result"]>(null);
  const [copied, setCopied] = useState<ConnectedAgentsController["copied"]>(null);
  const sending = useRef(false);
  useEffect(() => watchWebsiteAccountAuthState((user) => setIdentity({uid: user?.uid ?? null, loaded: true})), []);
  const {uid} = identity;
  const queryKey = ["host-agents", uid];

  const list = useQuery({queryKey, enabled: Boolean(uid), retry: false, gcTime: 0,
    queryFn: () => listAgentConnections({})});
  const organizers = list.data?.organizers ?? [];
  const organizer = organizers.find((item) => item.organizerId === chosen) ?? organizers[0] ?? null;

  const approvals = useAgentApprovalsController(uid);
  const activity = useAgentActivityController(uid, organizer?.organizerId ?? null);
  const access = useAgentAccessController({all: list.data?.scopes ?? [], listKey: queryKey, organizer, uid});

  const ending = useMutation({retry: false, gcTime: 0,
    mutationFn: ({organizerId, agent}: {organizerId: string; agent: ConnectedAgent}) =>
      disconnectAgent({organizerId, connectionId: agent.connectionId}),
    onSuccess: async (_done, {organizerId, agent}) => {
      // A reload already under way read the list before this disconnect and would bring the row back.
      await queryClient.cancelQueries({queryKey});
      queryClient.setQueryData<ListAgentConnectionsCallableResponse>(queryKey, (current) =>
        current && withoutAgent(current, organizerId, agent.connectionId));
      // What it asked for can't be approved any more.
      void queryClient.invalidateQueries({queryKey: ["host-agent-approvals", uid]});
      setResult({agent: agentName(agent.agentName), ok: true});
    },
    onError: (_error, {agent}) => setResult({agent: agentName(agent.agentName), ok: false}),
    onSettled: () => {
      sending.current = false;
      setConfirming(null);
    },
  });

  const phase: ConnectedAgentsPhase = !identity.loaded ? "loading" :
    !uid ? "signedOut" :
      list.isPending ? "loading" :
        // A reload that fails keeps the list already on the page.
        !list.data ? "failed" :
          organizer ? "ready" : "noOrganizers";
  return {
    phase, organizers, organizer, confirming, result, copied, approvals, activity, access,
    selectOrganizer: (organizerId) => {
      setChosen(organizerId);
      setResult(null);
      setCopied(null);
    },
    askDisconnect: (agent) => {
      setResult(null);
      setConfirming(agent);
    },
    keep: () => {
      if (!sending.current) setConfirming(null);
    },
    disconnect: () => {
      if (!organizer || !confirming || sending.current) return;
      sending.current = true;
      ending.mutate({organizerId: organizer.organizerId, agent: confirming});
    },
    disconnecting: ending.isPending,
    copyAddress: (address) => {
      // No clipboard (an old or insecure page) counts as a failed copy.
      Promise.resolve().then(() => navigator.clipboard.writeText(address))
        .then(() => setCopied("copied"), () => setCopied("failed"));
    },
    refresh: () => void list.refetch(),
  };
}
