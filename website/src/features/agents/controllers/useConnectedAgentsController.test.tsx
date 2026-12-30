import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, cleanup, renderHook, waitFor} from "@testing-library/react";
import type {ReactNode} from "react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";
import type {User} from "../../../shared/firebase/firebase";

const api = vi.hoisted(() => ({list: vi.fn(), disconnect: vi.fn(), watch: vi.fn(), approvals: vi.fn(), decide: vi.fn(), activity: vi.fn()}));
vi.mock("../../../shared/firebase/firebase", () => ({listAgentConnections: api.list, disconnectAgent: api.disconnect,
  listAgentApprovals: api.approvals, decideAgentApproval: api.decide, listAgentActivity: api.activity,
  watchWebsiteAccountAuthState: api.watch}));
import type {ConnectedAgent, ConnectedOrganizer} from "../model/agentsModel";
import {useConnectedAgentsController} from "./useConnectedAgentsController";

const agent = (connectionId: string, agentName: string): ConnectedAgent => ({connectionId, agentName, memberName: "Asha Rao",
  mine: true, connectedAt: "2026-12-12T12:00:00Z", lastActiveAt: "2026-12-22T12:00:00Z", blocked: false, scopes: []});
const first = agent("synthetic-connection-0001", "Example Agent");
const second = agent("synthetic-connection-0002", "Sample Helper");
const harbor: ConnectedOrganizer = {organizerId: "harbor", name: "Harbor Lane Runners", role: "owner", allowed: ["events:read", "events:write", "guests:read", "money:read"], agents: [first]};
const lantern: ConnectedOrganizer = {organizerId: "lantern", name: "Lantern Lane", role: "host", allowed: ["events:read", "events:write", "guests:read"], agents: [second]};

let signIn: (user: User | null) => void = () => undefined;

function open() {
  const client = new QueryClient();
  const wrapper = ({children}: {children: ReactNode}) => <QueryClientProvider client={client}>{children}</QueryClientProvider>;
  return renderHook(() => useConnectedAgentsController(), {wrapper});
}

beforeEach(() => {
  api.watch.mockImplementation((listener: (user: User | null) => void) => {
    signIn = listener;
    return () => undefined;
  });
  api.list.mockResolvedValue({scopes: [], organizers: [harbor, lantern]});
  api.disconnect.mockResolvedValue({disconnected: true});
  api.approvals.mockResolvedValue({approvals: []});
});
afterEach(cleanup);

it("disconnects the asked agent from the chosen organizer only, and nothing without asking", async () => {
  const {result} = open();
  act(() => signIn({uid: "member"} as User));
  await waitFor(() => expect(result.current.phase).toBe("ready"));
  act(() => result.current.disconnect());
  expect(api.disconnect).not.toHaveBeenCalled();
  act(() => result.current.selectOrganizer("lantern"));
  act(() => result.current.askDisconnect(second));
  act(() => {
    result.current.disconnect();
    result.current.disconnect();
  });
  await waitFor(() => expect(result.current.result).toEqual({agent: "Sample Helper", ok: true}));
  expect(api.disconnect).toHaveBeenCalledExactlyOnceWith(
    {organizerId: "lantern", connectionId: "synthetic-connection-0002"});
  expect(result.current.organizer?.agents).toEqual([]);
  expect(result.current.organizers[0].agents).toEqual([first]);
});

it("shows the next account its own list, never the last one's", async () => {
  const {result} = open();
  act(() => signIn({uid: "member"} as User));
  await waitFor(() => expect(result.current.phase).toBe("ready"));
  api.list.mockReturnValue(new Promise(() => undefined));
  act(() => signIn({uid: "other-member"} as User));
  expect(result.current.phase).toBe("loading");
  expect(result.current.organizers).toEqual([]);
  act(() => signIn(null));
  expect(result.current.phase).toBe("signedOut");
});
