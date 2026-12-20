import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {cleanup, fireEvent, render, screen, waitFor} from "@testing-library/react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";
import {AdminPendingOperationProvider} from "../../../shared/pendingOperation";
import {useAssistantConnectionController} from "../controllers/useAssistantConnectionController";
import {AssistantConnectionWorkspace} from "./AssistantConnectionWorkspace";

const repository = vi.hoisted(() => ({getAssistantConnection: vi.fn(), decideAssistantConnection: vi.fn()}));
vi.mock("../api/assistantConnectionRepository", () => repository);

afterEach(cleanup);
beforeEach(() => {
  vi.clearAllMocks();
  repository.getAssistantConnection.mockResolvedValue({requestId: "request-0000000000000001",
    clientName: "Example Assistant", redirectHost: "client.example.test", expiresAt: "2026-12-21T10:10:00.000Z",
    assistants: [{clientId: "agent-one", displayName: "agent-one", delegation: {
      allowedActions: ["outreach.status", "outreach.next", "outreach.confirm"], organizers: "queue",
      expiresAt: "2026-12-27T10:00:00.000Z"}}]});
  repository.decideAssistantConnection.mockResolvedValue({redirectUrl: "https://client.example.test/callback?code=x"});
});

function Harness({requestId, redirect}: {requestId: string | null; redirect: (url: string) => void}) {
  const controller = useAssistantConnectionController({requestId, onError: vi.fn(), redirect});
  return <AssistantConnectionWorkspace controller={controller} mcpUrl="https://admin.example.test/mcp" requestId={requestId} />;
}

const draw = (requestId: string | null, redirect = vi.fn()) => render(
  <QueryClientProvider client={new QueryClient({defaultOptions: {queries: {retry: false}}})}>
    <AdminPendingOperationProvider><Harness requestId={requestId} redirect={redirect} /></AdminPendingOperationProvider>
  </QueryClientProvider>,
);

it("with no request, shows the MCP address to add", () => {
  draw(null);
  expect(screen.getByText("https://admin.example.test/mcp")).toBeTruthy();
  expect(repository.getAssistantConnection).not.toHaveBeenCalled();
});

it("approves for the chosen assistant and sends the browser back", async () => {
  const redirect = vi.fn();
  draw("request-0000000000000001", redirect);
  expect(await screen.findByText("Connect Example Assistant")).toBeTruthy();
  expect(screen.getByText("Sends the answer to client.example.test")).toBeTruthy();
  expect(screen.getByText(/3 actions on the whole outreach queue, until/u)).toBeTruthy();
  const approve = screen.getByRole("button", {name: "Approve"}) as HTMLButtonElement;
  expect(approve.disabled).toBe(true);
  fireEvent.click(screen.getByText("agent-one"));
  fireEvent.click(screen.getByRole("button", {name: "Approve"}));
  await waitFor(() => expect(redirect).toHaveBeenCalledWith("https://client.example.test/callback?code=x"));
  expect(repository.decideAssistantConnection.mock.calls[0]?.[0]).toEqual({
    requestId: "request-0000000000000001", decision: "approve", clientId: "agent-one"});
});

it("denies without choosing an assistant", async () => {
  draw("request-0000000000000001");
  fireEvent.click(await screen.findByRole("button", {name: "Deny"}));
  await waitFor(() => expect(repository.decideAssistantConnection.mock.calls[0]?.[0]).toEqual({
    requestId: "request-0000000000000001", decision: "deny"}));
});

it("an expired request says so", async () => {
  repository.getAssistantConnection.mockRejectedValue(new Error("expired"));
  draw("request-0000000000000002");
  expect(await screen.findByText("This connection request can't be answered")).toBeTruthy();
});
