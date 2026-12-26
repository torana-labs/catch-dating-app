import {useMutation, useQueryClient, type QueryKey} from "@tanstack/react-query";
import {useRef, useState} from "react";
import {updateAgentConnection, type ListAgentConnectionsCallableResponse} from "../../../shared/firebase/firebase";
import {agentName, offeredScopes, withScopes, type AgentScope, type ConnectedAgent, type ConnectedOrganizer} from "../model/agentsModel";

export interface AgentAccessController {
  /** The agent whose access is open for changing; null when none is. */
  agent: ConnectedAgent | null;
  /** What the member may let it do. Empty until the server says, so nothing can be changed. */
  scopes: readonly AgentScope[];
  ticked: readonly string[];
  tick: (scopeId: string, ticked: boolean) => void;
  open: (agent: ConnectedAgent) => void;
  close: () => void;
  /** Null when nothing is ticked or it is being saved. */
  save: (() => void) | null;
  saving: boolean;
  failed: boolean;
  /** The agent whose change was saved last. */
  saved: string | null;
}

/** Changing what the member's own agent may do, while it stays connected. */
export function useAgentAccessController({all, listKey, organizer, uid}: {
  all: readonly AgentScope[]; listKey: QueryKey; organizer: ConnectedOrganizer | null; uid: string | null;
}): AgentAccessController {
  const client = useQueryClient();
  const [open, setOpen] = useState<{agent: ConnectedAgent; uid: string | null} | null>(null);
  const [choices, setChoices] = useState<ReadonlySet<string>>(new Set());
  const [saved, setSaved] = useState<string | null>(null);
  // Never the last account's agent, once another signs in.
  const agent = open && open.uid === uid ? open.agent : null;
  const scopes = offeredScopes(all, organizer?.role);
  // Only what is on the page: an owner-only scope kept from before is dropped on save.
  const ticked = scopes.filter((scope) => choices.has(scope.id)).map((scope) => scope.id);
  // Set in the same tick as the first press, before React can draw the button disabled.
  const sending = useRef(false);
  const change = useMutation({retry: false, gcTime: 0,
    mutationFn: (input: {organizerId: string; agent: ConnectedAgent; scopes: string[]}) =>
      updateAgentConnection({organizerId: input.organizerId, connectionId: input.agent.connectionId, scopes: input.scopes}),
    onSuccess: async (done, input) => {
      // A reload already under way read the list before this change.
      await client.cancelQueries({queryKey: listKey});
      client.setQueryData<ListAgentConnectionsCallableResponse>(listKey, (current) =>
        current && withScopes(current, input.agent.connectionId, done.scopes));
      // Something it asked for may not be allowed any more.
      void client.invalidateQueries({queryKey: ["host-agent-approvals", uid]});
      setSaved(agentName(input.agent.agentName));
      setOpen(null);
    },
    onSettled: () => {
      sending.current = false;
    }});
  return {
    agent, scopes, ticked, saved, saving: change.isPending, failed: change.isError,
    tick: (scopeId, on) => setChoices((current) => {
      const next = new Set(current);
      if (on) next.add(scopeId);
      else next.delete(scopeId);
      return next;
    }),
    open: (chosen) => {
      change.reset();
      setSaved(null);
      setChoices(new Set(chosen.scopes.map((scope) => scope.id)));
      setOpen({agent: chosen, uid});
    },
    close: () => {
      if (!sending.current) setOpen(null);
    },
    save: agent && organizer && ticked.length && !change.isPending ?
      () => {
        if (sending.current) return;
        sending.current = true;
        change.mutate({organizerId: organizer.organizerId, agent, scopes: ticked});
      } : null,
  };
}
