import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, cleanup, fireEvent, render, screen, waitFor, within} from "@testing-library/react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";
import type {User} from "../../../shared/firebase/firebase";

const api = vi.hoisted(() => ({list: vi.fn(), disconnect: vi.fn(), watch: vi.fn(), approvals: vi.fn(), decide: vi.fn(), activity: vi.fn(), update: vi.fn()}));
vi.mock("../../../shared/firebase/firebase", () => ({updateAgentConnection: api.update, listAgentConnections: api.list, disconnectAgent: api.disconnect,
  listAgentApprovals: api.approvals, decideAgentApproval: api.decide, listAgentActivity: api.activity,
  watchWebsiteAccountAuthState: api.watch}));
vi.mock("../../account/ui/SignInSheet", async () => {
  const {CatchButton} = await import("@catch/web-ui");
  return {SignInButton: ({label}: {label: string}) => <CatchButton label={label} onPressed={() => undefined} />};
});
import {brand} from "../../../content/brand";
import {connectedAgentsCopy as copy} from "../../../content/agents";
import {ConnectedAgentsPage} from "./ConnectedAgentsPage";
import type {AgentApproval, AgentScope, ConnectedAgent, ConnectedOrganizer} from "../model/agentsModel";

const grantable: AgentScope[] = [
  {id: "events:read", title: "See events", description: "Dates and places.", sensitive: false},
  {id: "events:write", title: "Draft events", description: "Private drafts only.", sensitive: false},
  {id: "money:read", title: "See your sales", description: "Totals.", sensitive: true}];
const agent = (connectionId: string, agentName: string, extra: Partial<ConnectedAgent> = {}): ConnectedAgent => ({
  connectionId, agentName, memberName: "Asha Rao", mine: false, blocked: false, connectedAt: "2026-12-12T12:00:00Z",
  lastActiveAt: "2026-12-22T12:00:00Z", scopes: [
    {id: "events:read", title: "See events", description: "Dates and places.", sensitive: false},
    {id: "events:write", title: "Draft events", description: "Private drafts only.", sensitive: false}], ...extra});
const harbor: ConnectedOrganizer = {organizerId: "harbor", name: "Harbor Lane Runners", role: "owner", allowed: ["events:read", "events:write", "guests:read", "money:read"], agents: [
  agent("synthetic-connection-0001", "Example Agent", {mine: true}), agent("synthetic-connection-0002", "Sample Helper")]};
const lantern: ConnectedOrganizer = {organizerId: "lantern", name: "Lantern Lane", role: "host", allowed: ["events:read", "events:write", "guests:read"],
  agents: [agent("synthetic-connection-0003", "Lantern Helper", {memberName: null})]};

let signIn: (user: User | null) => void = () => undefined;

async function openSignedIn(organizers: ConnectedOrganizer[], search = "", client = new QueryClient()) {
  vi.stubGlobal("location", {...window.location, search});
  api.list.mockResolvedValue({scopes: grantable, organizers});
  render(<QueryClientProvider client={client}><ConnectedAgentsPage /></QueryClientProvider>);
  act(() => signIn({uid: "member"} as User));
  await waitFor(() => expect(screen.queryByRole("progressbar", {name: copy.loading})).toBeNull());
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
  api.approvals.mockResolvedValue({approvals: []});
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
  expect(screen.getAllByText("See events · Draft events")).toHaveLength(2);
  expect(screen.getAllByText(/^Last active \d+ Dec 2026$/u)).toHaveLength(2);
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
  let reload: (value: {scopes: AgentScope[]; organizers: ConnectedOrganizer[]}) => void = () => undefined;
  api.list.mockImplementationOnce(() => new Promise((resolve) => {reload = resolve;}));
  act(() => {void client.refetchQueries();});
  fireEvent.click(askToDisconnect("Example Agent").getByRole("button", {name: copy.confirm.confirm}));
  expect(await screen.findByText("Example Agent is disconnected.")).toBeTruthy();
  await act(async () => reload({scopes: grantable, organizers: [harbor]}));
  expect(screen.queryByText("Example Agent")).toBeNull();
});

const changeAccess = (name: string) => {
  fireEvent.click(screen.getByRole("button", {name: `Change access for ${name}`}));
  return within(screen.getByRole("dialog", {name: `What ${name} can do`}));
};

it("changes what the member's own agent can do, starting from what it can do now", async () => {
  api.update.mockRejectedValueOnce(new Error("offline")).mockResolvedValue({scopes: [grantable[0], grantable[2]]});
  await openSignedIn([harbor]);
  // Only the person an agent acts as may change it, the owner included.
  expect(screen.queryByRole("button", {name: "Change access for Sample Helper"})).toBeNull();
  const dialog = changeAccess("Example Agent");
  expect(dialog.getAllByRole("checkbox")).toHaveLength(3);
  fireEvent.click(dialog.getByRole("checkbox", {name: "Draft events"}));
  fireEvent.click(dialog.getByRole("checkbox", {name: "See your sales"}));
  const save = dialog.getByRole("button", {name: copy.change.save});
  act(() => {save.click(); save.click();});
  expect(await dialog.findByText(copy.change.failed)).toBeTruthy();
  expect(api.update).toHaveBeenCalledExactlyOnceWith({organizerId: "harbor", connectionId: "synthetic-connection-0001",
    scopes: ["events:read", "money:read"]});
  fireEvent.click(dialog.getByRole("button", {name: copy.change.save}));
  expect(await screen.findByText("Example Agent's access is saved.")).toBeTruthy();
  expect(screen.queryByRole("dialog")).toBeNull();
  expect(screen.getByText("See events · See your sales")).toBeTruthy();
});

it("offers no owner-only access to a member who isn't the owner, and can't save nothing", async () => {
  await openSignedIn([{...lantern, agents: [agent("synthetic-connection-0004", "Lantern Helper", {mine: true, scopes: grantable})]}]);
  const dialog = changeAccess("Lantern Helper");
  expect(dialog.queryByRole("checkbox", {name: "See your sales"})).toBeNull();
  for (const name of ["See events", "Draft events"]) fireEvent.click(dialog.getByRole("checkbox", {name}));
  expect((dialog.getByRole("button", {name: copy.change.save}) as HTMLButtonElement).disabled).toBe(true);
  fireEvent.click(dialog.getAllByRole("button", {name: copy.change.cancel})[0]);
  expect(screen.queryByRole("dialog")).toBeNull();
  expect(api.update).not.toHaveBeenCalled();
});

it("says when staff blocked an agent's app", async () => {
  await openSignedIn([{...harbor, agents: [agent("synthetic-connection-0001", "Example Agent", {blocked: true})]}]);
  expect(screen.getByText(copy.blocked)).toBeTruthy();
  expect(screen.queryByRole("button", {name: "Change access for Example Agent"})).toBeNull();
  expect(screen.queryByText(/See events/u)).toBeNull();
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
  api.list.mockRejectedValueOnce(new Error("offline")).mockResolvedValue({scopes: grantable, organizers: [harbor]});
  render(<QueryClientProvider client={new QueryClient()}><ConnectedAgentsPage /></QueryClientProvider>);
  act(() => signIn({uid: "member"} as User));
  fireEvent.click(await screen.findByRole("button", {name: copy.retry}));
  expect(await screen.findByText("Example Agent")).toBeTruthy();
});

const approval: AgentApproval = {approvalId: "ap_synthetic000000000000001", organizerId: "harbor", agentName: "Example Agent",
  commandId: "message.event-update", status: "pending", previewHash: "0".repeat(64), requestedAt: "2026-12-22T12:00:00Z",
  approveBy: "2026-12-23T12:00:00Z", summary: {headline: "Update to 24 guests", lines: ["Text: Doors open at 7.\nBring water."]}};
const approve = () => fireEvent.click(screen.getByRole("button", {name: copy.approvals.approve}));

it("shows the exact message first, and sends only what was shown, once", async () => {
  api.approvals.mockResolvedValue({approvals: [approval]});
  await openSignedIn([harbor]);
  expect(await screen.findByRole("heading", {level: 3, name: "Update to 24 guests"})).toBeTruthy();
  // Its line break is kept, so nothing about the text is hidden.
  expect(screen.getByText("Text: Doors open at 7.")).toBeTruthy();
  expect(screen.getByText("Bring water.")).toBeTruthy();
  expect(api.decide).not.toHaveBeenCalled();
  api.decide.mockResolvedValue({status: "approved", approval: {...approval, status: "approved",
    summary: {headline: "Update sent to 24 guests", lines: []}}});
  approve();
  approve();
  expect(await screen.findByText("Update sent to 24 guests")).toBeTruthy();
  expect(api.decide).toHaveBeenCalledExactlyOnceWith({approvalId: approval.approvalId, decision: "approve",
    previewHash: approval.previewHash});
  expect(screen.queryByRole("heading", {level: 3})).toBeNull();
});

it("a changed message is shown again before it can be sent", async () => {
  api.approvals.mockResolvedValue({approvals: [approval]});
  await openSignedIn([harbor]);
  await screen.findByRole("heading", {level: 3});
  const changed = {...approval, previewHash: "1".repeat(64), summary: {headline: "Update to 25 guests", lines: []}};
  api.decide.mockResolvedValue({status: "changed", approval: changed});
  approve();
  expect(await screen.findByText(copy.approvals.changed)).toBeTruthy();
  expect(screen.getByRole("heading", {level: 3, name: "Update to 25 guests"})).toBeTruthy();
  approve();
  await waitFor(() => expect(api.decide).toHaveBeenLastCalledWith({approvalId: approval.approvalId, decision: "approve",
    previewHash: changed.previewHash}));
});

it("opens one agent's activity at a time, in plain words", async () => {
  await openSignedIn([harbor]);
  api.activity.mockResolvedValue({today: {people: 12, exports: 0}, nextCursor: null, entries: [
    {activityId: "one", action: "attendance.get", outcome: "done", people: 12, files: 0, at: "2026-12-22T12:00:00Z"},
    {activityId: "two", action: "money.summary", outcome: "refused", people: 0, files: 0, at: "2026-12-21T12:00:00Z"}]});
  expect(api.activity).not.toHaveBeenCalled();
  fireEvent.click(screen.getByRole("button", {name: "See activity of Example Agent"}));
  expect(await screen.findByText("Read who came to an event")).toBeTruthy();
  expect(screen.getByText(/· 12 people$/u)).toBeTruthy();
  expect(screen.getByText("Refused")).toBeTruthy();
  fireEvent.click(screen.getByRole("button", {name: "Hide activity of Example Agent"}));
  expect(screen.queryByText("Read who came to an event")).toBeNull();
});

it("sends a whole event plan to its own page instead of approving it here", async () => {
  api.approvals.mockResolvedValue({approvals: [{...approval, commandId: "event.approve-plan", eventId: "event-one"}]});
  await openSignedIn([harbor]);
  const review = await screen.findByRole("link", {name: copy.approvals.review});
  expect(review.getAttribute("href")).toBe("/host/events/review/?eventId=event-one");
  expect(screen.queryByRole("button", {name: copy.approvals.approve})).toBeNull();
  expect(screen.getByRole("button", {name: copy.approvals.decline})).toBeTruthy();
});
