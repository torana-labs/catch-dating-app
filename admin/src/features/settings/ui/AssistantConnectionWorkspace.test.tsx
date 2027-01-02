import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {cleanup, fireEvent, render, screen, waitFor} from "@testing-library/react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";
import {AdminPendingOperationProvider} from "../../../shared/pendingOperation";
import {useAssistantConnectionController} from "../controllers/useAssistantConnectionController";
import {AssistantConnectionWorkspace} from "./AssistantConnectionWorkspace";

const repository = vi.hoisted(() => ({getAssistantConnection: vi.fn(), decideAssistantConnection: vi.fn(),
  searchAssistantOrganizers: vi.fn()}));
vi.mock("../api/assistantConnectionRepository", () => repository);

afterEach(cleanup);
beforeEach(() => {
  vi.clearAllMocks();
  repository.getAssistantConnection.mockResolvedValue({requestId: "request-0000000000000001",
    clientName: "Example Assistant", redirectHost: "client.example.test", expiresAt: "2026-12-21T10:10:00.000Z",
    assistants: [{clientId: "agent-one", displayName: "agent-one", delegation: {
      allowedActions: ["outreach.status", "outreach.next", "outreach.confirm"], permissions: ["send"], adminPermissions: [],
      organizers: "queue", namedOrganizers: [],
      expiresAt: "2026-12-27T10:00:00.000Z"}}]});
  repository.decideAssistantConnection.mockResolvedValue({redirectUrl: "https://client.example.test/callback?code=x", askedOwner: false});
});

function Harness({requestId, redirect, roles}: {requestId: string | null; redirect: (url: string) => void; roles: string[]}) {
  const controller = useAssistantConnectionController({requestId, onError: vi.fn(), redirect});
  return <AssistantConnectionWorkspace controller={controller} mcpUrl="https://admin.example.test/mcp" requestId={requestId} roles={roles} />;
}

const draw = (requestId: string | null, redirect = vi.fn(), roles = ["adminOwner"]) => render(
  <QueryClientProvider client={new QueryClient({defaultOptions: {queries: {retry: false}}})}>
    <AdminPendingOperationProvider><Harness requestId={requestId} redirect={redirect} roles={roles} /></AdminPendingOperationProvider>
  </QueryClientProvider>,
);

it("with no request, shows the MCP address to add", () => {
  draw(null);
  expect(screen.getByText("https://admin.example.test/mcp")).toBeTruthy();
  expect(repository.getAssistantConnection).not.toHaveBeenCalled();
});

const approveButton = () => screen.getByRole("button", {name: "Approve"}) as HTMLButtonElement;
const sent = () => repository.decideAssistantConnection.mock.calls[0]?.[0];

it("with no assistant accounts, ticking a permission and approving is enough", async () => {
  const request = await repository.getAssistantConnection();
  repository.getAssistantConnection.mockResolvedValue({...request, assistants: []});
  const redirect = vi.fn();
  draw("request-0000000000000001", redirect);
  expect(await screen.findByText("Connect Example Assistant")).toBeTruthy();
  expect(screen.getByText(/your answer goes to client\.example\.test/u)).toBeTruthy();
  expect(approveButton().disabled).toBe(true);
  fireEvent.click(screen.getByRole("checkbox", {name: /Send approved messages/u}));
  expect(screen.getByText(/access lasts 90\s+days/u)).toBeTruthy();
  fireEvent.click(approveButton());
  await waitFor(() => expect(redirect).toHaveBeenCalledWith("https://client.example.test/callback?code=x"));
  expect(sent()).toEqual({requestId: "request-0000000000000001", decision: "approve", access: {permissions: ["send"]}});
});

it("every permission covers every host, without naming any", async () => {
  draw("request-0000000000000001");
  for (const name of [/Send approved messages/u, /Draft messages/u, /Prepare demos/u, /Sales records/u]) {
    fireEvent.click(await screen.findByRole("checkbox", {name}));
  }
  expect(screen.getByText("Works on every host in Sales")).toBeTruthy();
  expect(screen.queryByRole("textbox", {name: /Search hosts/u})).toBeNull();
  fireEvent.click(approveButton());
  await waitFor(() => expect(sent()).toEqual({requestId: "request-0000000000000001", decision: "approve",
    access: {permissions: ["send", "draft", "demo", "records"]}}));
  expect(repository.searchAssistantOrganizers).not.toHaveBeenCalled();
});

it("the Owner can still limit it to certain hosts, and take that back", async () => {
  repository.searchAssistantOrganizers.mockResolvedValue([
    {organizerId: "example-run-club", name: "Example Run Club", city: "Mumbai"}]);
  draw("request-0000000000000001");
  fireEvent.click(await screen.findByRole("checkbox", {name: /Draft messages/u}));
  fireEvent.click(screen.getByRole("button", {name: /Limit to some/u}));
  expect(approveButton().disabled).toBe(true);
  fireEvent.click(screen.getByRole("button", {name: "Cover every host"}));
  expect(approveButton().disabled).toBe(false);
  fireEvent.click(screen.getByRole("button", {name: /Limit to some/u}));
  fireEvent.change(screen.getByRole("textbox", {name: /Search hosts/u}), {target: {value: "run"}});
  fireEvent.click(await screen.findByRole("button", {name: /Add/u}));
  fireEvent.click(approveButton());
  await waitFor(() => expect(sent()).toEqual({requestId: "request-0000000000000001", decision: "approve",
    access: {permissions: ["draft"], organizerIds: ["example-run-club"]}}));
});

it("an existing assistant keeps the access it has", async () => {
  draw("request-0000000000000001");
  expect(await screen.findByText(/Keeps its access: 3 Sales actions on the whole outreach queue, until/u)).toBeTruthy();
  fireEvent.click(screen.getByText("agent-one"));
  expect(screen.queryByRole("checkbox")).toBeNull();
  fireEvent.click(approveButton());
  await waitFor(() => expect(sent()).toEqual({requestId: "request-0000000000000001", decision: "approve", clientId: "agent-one"}));
});

it("reconnecting can widen an assistant that already has access", async () => {
  draw("request-0000000000000001");
  fireEvent.click(await screen.findByText("agent-one"));
  fireEvent.click(screen.getByRole("button", {name: "Change its access"}));
  expect((screen.getByRole("checkbox", {name: /Send approved messages/u}) as HTMLInputElement).checked).toBe(true);
  fireEvent.click(screen.getByRole("checkbox", {name: /Sales records/u}));
  fireEvent.click(approveButton());
  await waitFor(() => expect(sent()).toEqual({requestId: "request-0000000000000001", decision: "approve", clientId: "agent-one",
    access: {permissions: ["send", "records"]}}));
});

it("denies without choosing an assistant", async () => {
  draw("request-0000000000000001");
  fireEvent.click(await screen.findByRole("button", {name: "Deny"}));
  await waitFor(() => expect(repository.decideAssistantConnection.mock.calls[0]?.[0]).toEqual({
    requestId: "request-0000000000000001", decision: "deny"}));
});

it("an expired request says so in the server's words", async () => {
  repository.getAssistantConnection.mockRejectedValue(new Error("This connection request has expired or was already answered."));
  draw("request-0000000000000002");
  expect(await screen.findByText("This connection request could not be opened")).toBeTruthy();
  expect(screen.getByText(/has expired or was already answered\./u)).toBeTruthy();
});

it("a dropped connection is not called expired, and can be tried again", async () => {
  const request = await repository.getAssistantConnection();
  repository.getAssistantConnection.mockRejectedValueOnce(Object.assign(new Error("internal"), {code: "functions/internal"}))
    .mockResolvedValue(request);
  draw("request-0000000000000001");
  expect(await screen.findByText("This connection request could not be opened")).toBeTruthy();
  expect(screen.queryByText(/expired|already answered/u)).toBeNull();
  fireEvent.click(screen.getByRole("button", {name: "Try again"}));
  expect(await screen.findByText("Connect Example Assistant")).toBeTruthy();
});

it("gives Admin permissions by area, with nothing ticked at first", async () => {
  draw("request-0000000000000001");
  expect(await screen.findByRole("heading", {name: "Money"})).toBeTruthy();
  expect(screen.getAllByRole<HTMLInputElement>("checkbox").some((box) => box.checked)).toBe(false);
  fireEvent.click(screen.getByRole("checkbox", {name: /Review listings/u}));
  // The hosts it works on only matter to Sales.
  expect(screen.queryByText("Works on every host in Sales")).toBeNull();
  fireEvent.click(approveButton());
  await waitFor(() => expect(sent()).toEqual({requestId: "request-0000000000000001", decision: "approve",
    access: {permissions: [], adminPermissions: ["listings.review"]}}));
});

it("Sales staff choose from their own work and ask the Owner", async () => {
  const redirect = vi.fn();
  repository.decideAssistantConnection.mockResolvedValue({redirectUrl: null, askedOwner: true});
  draw("request-0000000000000001", redirect, ["salesStaff"]);
  fireEvent.click(await screen.findByRole("checkbox", {description: /hosts assigned to you/u}));
  expect(screen.queryByRole("checkbox", {name: /Draft messages/u})).toBeNull();
  expect(screen.queryByRole("heading", {name: "Money"})).toBeNull();
  expect(screen.queryByText("Works on every host in Sales")).toBeNull();
  fireEvent.click(screen.getByRole("button", {name: "Ask the Owner"}));
  expect(await screen.findByText("Sent to the Owner")).toBeTruthy();
  expect(redirect).not.toHaveBeenCalled();
});

it("only the Owner and the safety reviewer can let an assistant read safety reports", async () => {
  for (const [role, offered] of [["admin", false], ["support", false], ["safetyReviewer", true], ["adminOwner", true]] as const) {
    draw("request-0000000000000001", vi.fn(), [role]);
    await screen.findByText("Connect Example Assistant");
    expect(screen.queryByRole("checkbox", {name: /Read safety reports/u}) !== null).toBe(offered);
    cleanup();
  }
});
