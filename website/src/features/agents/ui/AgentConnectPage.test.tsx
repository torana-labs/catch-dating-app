import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, cleanup, fireEvent, render, screen, waitFor} from "@testing-library/react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";
import type {User} from "../../../shared/firebase/firebase";

const api = vi.hoisted(() => ({get: vi.fn(), decide: vi.fn(), watch: vi.fn(), command: vi.fn()}));
vi.mock("../../../shared/firebase/firebase", () => ({invokeTryItCommand: api.command, readTryItCaller: vi.fn(),
  getAgentConnection: api.get, decideAgentConnection: api.decide,
  watchWebsiteAccountAuthState: api.watch}));
vi.mock("../../account/ui/SignInSheet", async () => {
  const {CatchButton} = await import("@catch/web-ui");
  return {SignInButton: ({label, onSignedIn}: {label: string; onSignedIn?: () => void}) =>
    <CatchButton label={label} onPressed={() => onSignedIn?.()} />};
});
import {brand} from "../../../content/brand";
import {agentConnectCopy as copy} from "../../../content/agents";
import {AgentConnectPage} from "./AgentConnectPage";
import type {AgentConnection, AgentOrganizer} from "../model/agentsModel";

const requestId = "synthetic-request-000001";
const redirectUrl = "https://agent.example/callback?code=synthetic";
const harbor: AgentOrganizer = {organizerId: "harbor", name: "Harbor Lane Runners", role: "owner", allowed: ["events:read", "guests:read", "events:write", "money:read"]};
const lantern: AgentOrganizer = {organizerId: "lantern", name: "Lantern Lane", role: "host", allowed: ["events:read", "events:write"]};
const connection: AgentConnection = {requestId, clientName: "Example Agent", redirectHost: "agent.example",
  expiresAt: "2026-12-22T10:10:00Z", organizers: [harbor], scopes: [
    {id: "events:read", title: "See events", description: "Dates and places.", sensitive: false},
    {id: "guests:read", title: "See guests", description: "Names and phone numbers.", sensitive: true},
    {id: "events:write", title: "Draft events", description: "Private drafts only.", sensitive: false},
  ]};
const refused = (code: string, reason?: string) =>
  Object.assign(new Error(code), {code: `functions/${code}`, details: reason ? {reason} : undefined});

let signIn: (user: User | null) => void = () => undefined;
const assign = vi.fn();

function open(search = `?connect=${requestId}`) {
  vi.stubGlobal("location", {...window.location, assign, search});
  render(<QueryClientProvider client={new QueryClient()}><AgentConnectPage /></QueryClientProvider>);
}
async function openSignedIn(value: AgentConnection = connection) {
  api.get.mockResolvedValue(value);
  open();
  act(() => signIn({uid: "member"} as User));
  await screen.findByRole("heading", {level: 1, name: /wants to connect to/u});
}
const button = (name: string) => screen.getByRole<HTMLButtonElement>("button", {name});
const box = (name: string) => screen.getByRole<HTMLInputElement>("checkbox", {name});
const pressAllow = () => fireEvent.click(button(copy.allow));

beforeEach(() => {
  api.watch.mockImplementation((listener: (user: User | null) => void) => {
    signIn = listener;
    return () => undefined;
  });
  api.decide.mockResolvedValue({redirectUrl});
});
afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
  assign.mockReset();
});

it("asks a signed-out visitor to sign in, then goes on with the same request", async () => {
  api.get.mockResolvedValue(connection);
  open();
  act(() => signIn(null));
  expect(screen.getByRole("heading", {level: 1, name: copy.title})).toBeTruthy();
  expect(screen.getByText(copy.signedOut.lead)).toBeTruthy();
  expect(button(copy.signedOut.action)).toBeTruthy();
  expect(api.get).not.toHaveBeenCalled();
  act(() => signIn({uid: "member"} as User));
  await screen.findByRole("heading", {level: 1, name: "Example Agent wants to connect to Harbor Lane Runners"});
  expect(api.get).toHaveBeenCalledExactlyOnceWith({requestId});
  expect(screen.getByText(`This is the name the agent gave itself. ${brand.name} hasn't checked it. You'll return to agent.example.`))
    .toBeTruthy();
});

it("asks an account without a confirmed phone for one, then reads the request again", async () => {
  api.get.mockRejectedValueOnce(refused("failed-precondition", "phone_not_verified")).mockResolvedValue(connection);
  open();
  act(() => signIn({uid: "member"} as User));
  expect(await screen.findByText(copy.phoneNeeded.lead)).toBeTruthy();
  fireEvent.click(button(copy.phoneNeeded.action));
  await screen.findByRole("heading", {level: 1, name: /wants to connect to/u});
  expect(api.get).toHaveBeenCalledTimes(2);
});

it("starts sensitive scopes unticked and sends exactly what is ticked, once, then returns to the agent", async () => {
  await openSignedIn();
  expect(box("See events").checked).toBe(true);
  expect(box("See guests").checked).toBe(false);
  fireEvent.click(box("Draft events"));
  // Two presses before React can disable the button still answer once.
  const allow = button(copy.allow);
  act(() => {allow.click(); allow.click();});
  await waitFor(() => expect(assign).toHaveBeenCalledExactlyOnceWith(redirectUrl));
  expect(api.decide).toHaveBeenCalledExactlyOnceWith({requestId, decision: "approve", organizerId: "harbor",
    scopes: ["events:read"]});
  expect(await screen.findByRole("heading", {level: 1, name: "Returning to Example Agent"})).toBeTruthy();
  expect(screen.queryByRole("button", {name: copy.allow})).toBeNull();
});

it("sends a sensitive scope only once it is ticked", async () => {
  await openSignedIn();
  fireEvent.click(box("See guests"));
  pressAllow();
  await waitFor(() => expect(assign).toHaveBeenCalled());
  expect(api.decide.mock.calls[0][0].scopes).toEqual(["events:read", "guests:read", "events:write"]);
});

it("starts again unticked when another account signs in", async () => {
  await openSignedIn();
  fireEvent.click(box("See guests"));
  act(() => signIn({uid: "other-member"} as User));
  await waitFor(() => expect(api.get).toHaveBeenCalledTimes(2));
  await screen.findByRole("heading", {level: 1, name: /wants to connect to/u});
  expect(box("See guests").checked).toBe(false);
});

it("a host who can't see sales is told why they are missing, and never sends them", async () => {
  const sales = {id: "money:read", title: "See your sales", description: "Totals.", sensitive: true};
  await openSignedIn({...connection, organizers: [harbor, lantern], scopes: [...connection.scopes, sales]});
  fireEvent.click(screen.getByText("Harbor Lane Runners"));
  fireEvent.click(box(sales.title));
  expect(screen.queryByText(copy.notYours)).toBeNull();
  fireEvent.click(screen.getByText("Lantern Lane"));
  expect(screen.queryByRole("checkbox", {name: sales.title})).toBeNull();
  expect(screen.getByText(copy.notYours)).toBeTruthy();
  pressAllow();
  await waitFor(() => expect(api.decide).toHaveBeenCalledExactlyOnceWith(
    {requestId, decision: "approve", organizerId: "lantern", scopes: ["events:read", "events:write"]}));
  cleanup();
  await openSignedIn({...connection, organizers: [lantern], scopes: [sales]});
  expect(screen.getByText(copy.nothingToAllow)).toBeTruthy();
  expect(button(copy.allow).disabled).toBe(true);
});

it("can't allow nothing", async () => {
  await openSignedIn();
  fireEvent.click(box("See events"));
  fireEvent.click(box("Draft events"));
  expect(button(copy.allow).disabled).toBe(true);
  expect(button(copy.cancel).disabled).toBe(false);
});

it("chooses the only organizer silently, and none of several until the member does", async () => {
  await openSignedIn();
  expect(screen.queryByRole("radio")).toBeNull();
  expect(button(copy.allow).disabled).toBe(false);
  cleanup();
  await openSignedIn({...connection, organizers: [harbor, lantern]});
  expect(screen.getByRole("heading", {level: 1, name: `Example Agent wants to connect to ${brand.name}`})).toBeTruthy();
  expect(screen.getAllByRole("radio", {checked: false})).toHaveLength(2);
  expect(button(copy.allow).disabled).toBe(true);
  fireEvent.click(screen.getByRole("radio", {name: "Lantern Lane"}));
  expect(screen.getByRole("heading", {level: 1, name: "Example Agent wants to connect to Lantern Lane"})).toBeTruthy();
  pressAllow();
  await waitFor(() => expect(assign).toHaveBeenCalled());
  expect(api.decide.mock.calls[0][0].organizerId).toBe("lantern");
});

it("sets up an organizer for a member who has none, then goes on with the same request", async () => {
  api.get.mockResolvedValueOnce({...connection, organizers: []}).mockResolvedValue(connection);
  const reply = {commandId: "workspace.ensure", previewHash: "a".repeat(64), summary: {headline: "This creates your private organizer.",
    lines: ["Only you can see it until you publish it."]}};
  api.command.mockResolvedValueOnce({...reply, status: "previewed"}).mockResolvedValueOnce({...reply, status: "applied"});
  open();
  act(() => signIn({uid: "member"} as User));
  expect(await screen.findByRole("heading", {level: 1, name: copy.noOrganizers.title})).toBeTruthy();
  expect(screen.queryByRole("button", {name: copy.allow})).toBeNull();
  expect(button(copy.cancel)).toBeTruthy();
  fireEvent.change(screen.getByRole("textbox", {name: copy.noOrganizers.name}), {target: {value: harbor.name}});
  fireEvent.change(screen.getByRole("combobox", {name: copy.noOrganizers.city}), {target: {value: "in-mh-mumbai"}});
  // False: the page stopped the browser's own submit, which would drop the request from the address.
  expect(fireEvent.submit(screen.getByRole("form", {name: copy.noOrganizers.title}))).toBe(false);
  expect(await screen.findByText("Only you can see it until you publish it.")).toBeTruthy();
  expect(api.command.mock.calls.map(([, payload]) => payload.mode)).toEqual(["preview"]);
  fireEvent.click(button(copy.noOrganizers.create));
  await screen.findByRole("heading", {level: 1, name: "Example Agent wants to connect to Harbor Lane Runners"});
  expect(api.get).toHaveBeenCalledTimes(2);
  expect(api.decide).not.toHaveBeenCalled();
});

it("cancelling denies the request and returns to the agent", async () => {
  const denied = "exampleagent://callback?error=access_denied";
  await openSignedIn();
  api.decide.mockResolvedValue({redirectUrl: denied});
  fireEvent.click(button(copy.cancel));
  await waitFor(() => expect(assign).toHaveBeenCalledExactlyOnceWith(denied));
  expect(api.decide).toHaveBeenCalledExactlyOnceWith({requestId, decision: "deny"});
  // A browser may block an app's own address; the button tries again without another answer.
  fireEvent.click(await screen.findByRole("button", {name: copy.answered.action}));
  expect(assign).toHaveBeenCalledTimes(2);
  expect(api.decide).toHaveBeenCalledTimes(1);
});

it("never opens an unsafe address", async () => {
  await openSignedIn();
  api.decide.mockResolvedValue({redirectUrl: "javascript:alert(1)"});
  pressAllow();
  expect(await screen.findByText(copy.unsafe.lead)).toBeTruthy();
  expect(assign).not.toHaveBeenCalled();
});

it("says a missing, unknown or already answered request has expired", async () => {
  open("");
  expect(screen.getByRole("heading", {level: 1, name: copy.expired.title})).toBeTruthy();
  expect(screen.getByText(copy.expired.lead)).toBeTruthy();
  expect(api.get).not.toHaveBeenCalled();
  cleanup();
  api.get.mockRejectedValue(refused("not-found"));
  open();
  act(() => signIn({uid: "member"} as User));
  expect(await screen.findByRole("heading", {level: 1, name: copy.expired.title})).toBeTruthy();
  cleanup();
  await openSignedIn();
  api.decide.mockRejectedValue(refused("failed-precondition", "connection_closed"));
  pressAllow();
  expect(await screen.findByRole("heading", {level: 1, name: copy.expired.title})).toBeTruthy();
});

it("a request that could not load offers a retry", async () => {
  api.get.mockRejectedValueOnce(refused("unavailable")).mockResolvedValue(connection);
  open();
  act(() => signIn({uid: "member"} as User));
  expect(await screen.findByText(copy.failed)).toBeTruthy();
  fireEvent.click(button(copy.retry));
  await screen.findByRole("heading", {level: 1, name: /wants to connect to/u});
});

it("an answer that failed keeps the ticks and can be sent again", async () => {
  await openSignedIn();
  fireEvent.click(box("Draft events"));
  api.decide.mockRejectedValueOnce(refused("unavailable"));
  pressAllow();
  expect((await screen.findByRole("alert")).textContent).toBe(copy.decideFailed);
  expect(box("Draft events").checked).toBe(false);
  pressAllow();
  await waitFor(() => expect(assign).toHaveBeenCalledWith(redirectUrl));
});
