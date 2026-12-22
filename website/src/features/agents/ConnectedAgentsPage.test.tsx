import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, cleanup, fireEvent, render, screen, waitFor, within} from "@testing-library/react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";
import type {User} from "../../firebase";

const api = vi.hoisted(() => ({list: vi.fn(), disconnect: vi.fn(), watch: vi.fn()}));
vi.mock("../../firebase", () => ({listAgentConnections: api.list, disconnectAgent: api.disconnect,
  watchWebsiteAccountAuthState: api.watch}));
vi.mock("../account/SignInSheet", async () => {
  const {CatchButton} = await import("@catch/web-ui");
  return {SignInButton: ({label}: {label: string}) => <CatchButton label={label} onPressed={() => undefined} />};
});
import {brand} from "../../content/brand";
import {connectedAgentsCopy as copy} from "../../content/agents";
import {ConnectedAgentsPage} from "./ConnectedAgentsPage";
import type {ConnectedAgent, ConnectedOrganizer} from "./agentsModel";

const agent = (connectionId: string, agentName: string, extra: Partial<ConnectedAgent> = {}): ConnectedAgent => ({
  connectionId, agentName, memberName: "Asha Rao", mine: false, connectedAt: "2026-12-12T12:00:00Z",
  lastActiveAt: "2026-12-22T12:00:00Z", scopes: [
    {id: "events:read", title: "See events", description: "Dates and places.", sensitive: false},
    {id: "events:write", title: "Draft events", description: "Private drafts only.", sensitive: false}], ...extra});
const harbor: ConnectedOrganizer = {organizerId: "harbor", name: "Harbor Lane Runners", role: "owner", agents: [
  agent("synthetic-connection-0001", "Example Agent", {mine: true}), agent("synthetic-connection-0002", "Sample Helper")]};
const lantern: ConnectedOrganizer = {organizerId: "lantern", name: "Lantern Lane", role: "host",
  agents: [agent("synthetic-connection-0003", "Lantern Helper", {memberName: null})]};

let signIn: (user: User | null) => void = () => undefined;

async function openSignedIn(organizers: ConnectedOrganizer[], search = "", client = new QueryClient()) {
  vi.stubGlobal("location", {...window.location, search});
  api.list.mockResolvedValue({organizers});
  render(<QueryClientProvider client={client}><ConnectedAgentsPage /></QueryClientProvider>);
  act(() => signIn({uid: "member"} as User));
  await waitFor(() => expect(screen.queryByText(copy.loading)).toBeNull());
}
const askToDisconnect = (name: string) => {
  fireEvent.click(screen.getByRole("button", {name: `Disconnect ${name}`}));
  return within(screen.getByRole("dialog", {name: `Disconnect ${name}?`}));
};

beforeEach(() => {
  api.watch.mockImplementation((listener: (user: User | null) => void) => {
    signIn = listener;
    return () => undefined;
  });
  api.disconnect.mockResolvedValue({disconnected: true});
});
afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

it("asks a signed-out visitor to sign in", () => {
  render(<QueryClientProvider client={new QueryClient()}><ConnectedAgentsPage /></QueryClientProvider>);
  act(() => signIn(null));
  expect(screen.getByRole("heading", {level: 1, name: copy.signedOut.title})).toBeTruthy();
  expect(screen.getByRole("button", {name: copy.signedOut.action})).toBeTruthy();
  expect(api.list).not.toHaveBeenCalled();
});

it("lists each organizer's own agents, with who connected them", async () => {
  await openSignedIn([harbor, lantern]);
  expect(screen.getByText("Example Agent")).toBeTruthy();
  expect(screen.getByText(/^Connected by you on/u)).toBeTruthy();
  expect(screen.getByText(/^Connected by Asha Rao on/u)).toBeTruthy();
  expect(screen.getAllByText("See events, Draft events")).toHaveLength(2);
  expect(screen.getAllByText(/^Last active Dec/u)).toHaveLength(2);
  expect(screen.queryByText("Lantern Helper")).toBeNull();
  fireEvent.click(screen.getByRole("tab", {name: "Lantern Lane"}));
  expect(screen.getByText("Lantern Helper")).toBeTruthy();
  expect(screen.getByText(/^Connected by a former team member on/u)).toBeTruthy();
  expect(screen.queryByText("Example Agent")).toBeNull();
});

it("a link's ?organizerId= preselects that organizer, and one the member doesn't manage is ignored", async () => {
  await openSignedIn([harbor, lantern], "?organizerId=lantern");
  expect(screen.getByRole("tab", {selected: true}).textContent).toBe("Lantern Lane");
  cleanup();
  await openSignedIn([harbor, lantern], "?organizerId=other");
  expect(screen.getByRole("tab", {selected: true}).textContent).toBe("Harbor Lane Runners");
});

it("confirms first, disconnects once, drops the row and says so", async () => {
  await openSignedIn([harbor]);
  const dialog = askToDisconnect("Example Agent");
  expect(dialog.getByText(copy.confirm.message)).toBeTruthy();
  expect(api.disconnect).not.toHaveBeenCalled();
  const confirm = dialog.getByRole("button", {name: copy.confirm.confirm});
  act(() => {confirm.click(); confirm.click();});
  expect(await screen.findByText("Example Agent is disconnected.")).toBeTruthy();
  expect(api.disconnect).toHaveBeenCalledExactlyOnceWith({organizerId: "harbor", connectionId: "synthetic-connection-0001"});
  expect(screen.queryByText("Example Agent")).toBeNull();
  expect(screen.getByText("Sample Helper")).toBeTruthy();
  expect(screen.queryByRole("dialog")).toBeNull();
});

it("keeping an agent connected calls nothing", async () => {
  await openSignedIn([harbor]);
  fireEvent.click(askToDisconnect("Example Agent").getByRole("button", {name: copy.confirm.cancel}));
  expect(screen.queryByRole("dialog")).toBeNull();
  expect(api.disconnect).not.toHaveBeenCalled();
});

it("a disconnect that failed keeps the row, says so and can be tried again", async () => {
  await openSignedIn([harbor]);
  api.disconnect.mockRejectedValueOnce(new Error("offline"));
  fireEvent.click(askToDisconnect("Example Agent").getByRole("button", {name: copy.confirm.confirm}));
  expect(await screen.findByText("Example Agent could not be disconnected. Try again.")).toBeTruthy();
  expect(screen.getByText("Example Agent")).toBeTruthy();
  fireEvent.click(askToDisconnect("Example Agent").getByRole("button", {name: copy.confirm.confirm}));
  expect(await screen.findByText("Example Agent is disconnected.")).toBeTruthy();
  expect(api.disconnect).toHaveBeenCalledTimes(2);
});

it("a reload that fails keeps the list, and one under way can't bring a disconnected agent back", async () => {
  const client = new QueryClient();
  await openSignedIn([harbor], "", client);
  api.list.mockRejectedValueOnce(new Error("offline"));
  await act(() => client.refetchQueries());
  expect(screen.getByText("Example Agent")).toBeTruthy();
  let reload: (value: {organizers: ConnectedOrganizer[]}) => void = () => undefined;
  api.list.mockImplementationOnce(() => new Promise((resolve) => {reload = resolve;}));
  act(() => {void client.refetchQueries();});
  fireEvent.click(askToDisconnect("Example Agent").getByRole("button", {name: copy.confirm.confirm}));
  expect(await screen.findByText("Example Agent is disconnected.")).toBeTruthy();
  await act(async () => reload({organizers: [harbor]}));
  expect(screen.queryByText("Example Agent")).toBeNull();
});

it("with no agents it gives the address to add, and copies it", async () => {
  const writeText = vi.fn().mockResolvedValue(undefined);
  vi.stubGlobal("navigator", {clipboard: {writeText}});
  await openSignedIn([{...harbor, agents: []}]);
  expect(screen.getByText(copy.empty.title)).toBeTruthy();
  expect(screen.getByText(`${brand.web.origin}/mcp`)).toBeTruthy();
  fireEvent.click(screen.getByRole("button", {name: copy.empty.copy}));
  expect(await screen.findByText(copy.empty.copied)).toBeTruthy();
  expect(writeText).toHaveBeenCalledWith(`${brand.web.origin}/mcp`);
  writeText.mockRejectedValue(new Error("blocked"));
  fireEvent.click(screen.getByRole("button", {name: copy.empty.copy}));
  expect(await screen.findByText(copy.empty.copyFailed)).toBeTruthy();
});

it("says when the member manages no organizer, and offers a retry when the list fails", async () => {
  await openSignedIn([]);
  expect(screen.getByText(copy.noOrganizers.title)).toBeTruthy();
  expect(screen.getByRole("link", {name: copy.noOrganizers.action}).getAttribute("href")).toBe("/host/");
  cleanup();
  api.list.mockRejectedValueOnce(new Error("offline")).mockResolvedValue({organizers: [harbor]});
  render(<QueryClientProvider client={new QueryClient()}><ConnectedAgentsPage /></QueryClientProvider>);
  act(() => signIn({uid: "member"} as User));
  fireEvent.click(await screen.findByRole("button", {name: copy.retry}));
  expect(await screen.findByText("Example Agent")).toBeTruthy();
});
