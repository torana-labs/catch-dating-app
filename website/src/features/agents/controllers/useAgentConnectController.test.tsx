import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, cleanup, renderHook, waitFor} from "@testing-library/react";
import type {ReactNode} from "react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";
import type {User} from "../../../shared/firebase/firebase";

const api = vi.hoisted(() => ({get: vi.fn(), decide: vi.fn(), watch: vi.fn()}));
vi.mock("../../../shared/firebase/firebase", () => ({getAgentConnection: api.get, decideAgentConnection: api.decide,
  watchWebsiteAccountAuthState: api.watch}));
import type {AgentConnection} from "../model/agentsModel";
import {useAgentConnectController} from "./useAgentConnectController";

const requestId = "synthetic-request-000001";
const redirectUrl = "https://agent.example/callback?code=synthetic-code";
const connection: AgentConnection = {requestId, clientName: "Example Agent", redirectHost: "agent.example",
  expiresAt: "2026-12-22T10:10:00Z",
  organizers: [{organizerId: "harbor", name: "Harbor Lane Runners", role: "owner", allowed: ["events:read", "events:write", "guests:read", "money:read"]}, {organizerId: "lantern", name: "Lantern Lane", role: "host", allowed: ["events:read", "events:write", "guests:read"]}],
  scopes: [
    {id: "events:read", title: "See events", description: "Dates and places.", sensitive: false},
    {id: "guests:read", title: "See guests", description: "Names and phone numbers.", sensitive: true},
  ]};

let signIn: (user: User | null) => void = () => undefined;
const assign = vi.fn();

function open() {
  vi.stubGlobal("location", {...window.location, assign, search: `?connect=${requestId}`});
  const client = new QueryClient();
  const wrapper = ({children}: {children: ReactNode}) => <QueryClientProvider client={client}>{children}</QueryClientProvider>;
  return {client, ...renderHook(() => useAgentConnectController(), {wrapper})};
}

beforeEach(() => {
  api.watch.mockImplementation((listener: (user: User | null) => void) => {
    signIn = listener;
    return () => undefined;
  });
  api.get.mockResolvedValue(connection);
  api.decide.mockResolvedValue({redirectUrl});
});
afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
  assign.mockReset();
});

it("reads nothing until someone signs in, and can't allow before an organizer is chosen", async () => {
  const {result} = open();
  expect(result.current.phase).toBe("loading");
  act(() => signIn(null));
  expect(result.current.phase).toBe("signedOut");
  expect(api.get).not.toHaveBeenCalled();
  act(() => signIn({uid: "member"} as User));
  await waitFor(() => expect(result.current.phase).toBe("ready"));
  expect(result.current.ticked).toEqual(["events:read"]);
  expect(result.current.canAllow).toBe(false);
  act(() => result.current.allow());
  expect(api.decide).not.toHaveBeenCalled();
  act(() => result.current.chooseOrganizer("lantern"));
  expect(result.current.canAllow).toBe(true);
});

it("drops one account's organizer and ticks when another signs in", async () => {
  const {result} = open();
  act(() => signIn({uid: "member"} as User));
  await waitFor(() => expect(result.current.phase).toBe("ready"));
  act(() => {
    result.current.chooseOrganizer("harbor");
    result.current.tick("guests:read", true);
  });
  expect(result.current.ticked).toEqual(["events:read", "guests:read"]);
  act(() => signIn({uid: "other-member"} as User));
  await waitFor(() => expect(result.current.phase).toBe("ready"));
  expect(result.current.organizer).toBeNull();
  expect(result.current.ticked).toEqual(["events:read"]);
});

it("answers once, and keeps the one-time code out of the query cache and browser storage", async () => {
  const {result, client} = open();
  act(() => signIn({uid: "member"} as User));
  await waitFor(() => expect(result.current.phase).toBe("ready"));
  act(() => result.current.chooseOrganizer("harbor"));
  act(() => {
    result.current.allow();
    result.current.cancel();
  });
  await waitFor(() => expect(result.current.phase).toBe("answered"));
  expect(api.decide).toHaveBeenCalledExactlyOnceWith(
    {requestId, decision: "approve", organizerId: "harbor", scopes: ["events:read"]});
  expect(assign).toHaveBeenCalledExactlyOnceWith(redirectUrl);
  const kept = JSON.stringify([client.getQueryCache().getAll().map((query) => query.state.data),
    {...localStorage}, {...sessionStorage}]);
  expect(kept).not.toContain("synthetic-code");
});
