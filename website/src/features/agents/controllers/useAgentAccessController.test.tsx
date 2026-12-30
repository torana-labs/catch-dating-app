import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, cleanup, renderHook, waitFor} from "@testing-library/react";
import type {ReactNode} from "react";
import {afterEach, expect, it, vi} from "vitest";

const api = vi.hoisted(() => ({update: vi.fn()}));
vi.mock("../../../shared/firebase/firebase", () => ({updateAgentConnection: api.update}));

import type {AgentScope, ConnectedAgent, ConnectedOrganizer} from "../model/agentsModel";
import {useAgentAccessController} from "./useAgentAccessController";

const scope = (id: string, sensitive = false): AgentScope => ({id, title: id, description: id, sensitive});
const all = [scope("events:read"), scope("events:write"), scope("money:read", true)];
const agent: ConnectedAgent = {connectionId: "synthetic-connection-0001", agentName: "Example Agent", memberName: "Asha Rao",
  mine: true, blocked: false, scopes: all, connectedAt: "2026-12-12T09:00:00Z", lastActiveAt: "2026-12-22T15:40:00Z"};
const organizer: ConnectedOrganizer = {organizerId: "harbor", name: "Harbor Lane Runners", role: "owner",
  allowed: all.map((item) => item.id), agents: [agent]};
const listKey = ["host-agents", "member"];

function open(allowed = organizer.allowed) {
  const client = new QueryClient();
  client.setQueryData(listKey, {scopes: all, organizers: [{...organizer, allowed}]});
  const wrapper = ({children}: {children: ReactNode}) => <QueryClientProvider client={client}>{children}</QueryClientProvider>;
  const view = renderHook(({uid}) => useAgentAccessController({all, listKey, organizer: {...organizer, allowed}, uid}),
    {wrapper, initialProps: {uid: "member"}});
  act(() => view.result.current.open(agent));
  return {client, ...view};
}

afterEach(() => {
  cleanup();
  vi.clearAllMocks();
});

it("saves once and puts what the server saved in the list", async () => {
  api.update.mockResolvedValue({scopes: [all[0]]});
  const {client, result} = open();
  expect(result.current.ticked).toEqual(["events:read", "events:write", "money:read"]);
  act(() => result.current.tick("events:write", false));
  act(() => {
    result.current.save?.();
    result.current.save?.();
  });
  await waitFor(() => expect(result.current.saved).toBe("Example Agent"));
  expect(api.update).toHaveBeenCalledExactlyOnceWith(
    {organizerId: "harbor", connectionId: agent.connectionId, scopes: ["events:read", "money:read"]});
  expect(result.current.agent).toBeNull();
  const list = client.getQueryData<{organizers: ConnectedOrganizer[]}>(listKey);
  expect(list?.organizers[0].agents[0].scopes).toEqual([all[0]]);
});

it("drops a scope the owner has since turned off for the member", () => {
  const {result} = open(["events:read", "events:write"]);
  expect(result.current.scopes.map((item) => item.id)).toEqual(["events:read", "events:write"]);
  expect(result.current.ticked).toEqual(["events:read", "events:write"]);
});

it("keeps the choices when saving fails, and closes for another account", async () => {
  api.update.mockRejectedValue(new Error("offline"));
  const {rerender, result} = open();
  act(() => result.current.tick("money:read", false));
  act(() => result.current.save?.());
  await waitFor(() => expect(result.current.failed).toBe(true));
  expect(result.current.ticked).toEqual(["events:read", "events:write"]);
  expect(result.current.save).not.toBeNull();
  rerender({uid: "other-member"});
  expect(result.current.agent).toBeNull();
  expect(result.current.save).toBeNull();
});
