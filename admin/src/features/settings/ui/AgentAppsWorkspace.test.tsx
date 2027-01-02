import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {cleanup, fireEvent, render, screen, waitFor, within} from "@testing-library/react";
import {afterEach, beforeAll, beforeEach, expect, it, vi} from "vitest";
import {AdminPendingOperationProvider} from "../../../shared/pendingOperation";
import type {AgentApp} from "../api/agentAppsRepository";
import {useAgentAppsController} from "../controllers/useAgentAppsController";
import {AgentAppsWorkspace} from "./AgentAppsWorkspace";

const repository = vi.hoisted(() => ({listAgentApps: vi.fn(), setAgentAppBlock: vi.fn()}));
vi.mock("../api/agentAppsRepository", () => repository);

const web: AgentApp = {appKey: "https://agent.example.com", names: ["Example Agent"], connections: 14, organizers: 9,
  lastActiveAt: "2026-12-22T09:30:00.000Z", block: null};
const local: AgentApp = {appKey: "localhost sample helper", names: ["Sample Helper"], connections: 1, organizers: 1,
  lastActiveAt: "2026-12-20T09:30:00.000Z", block: null};
const blocked: AgentApp = {appKey: "sampleapp://", names: [], connections: 0, organizers: 0, lastActiveAt: null,
  block: {reason: "It kept answers.", blockedAt: "2026-12-21T09:30:00.000Z"}};

const onError = vi.fn();
beforeAll(() => {
  HTMLDialogElement.prototype.showModal = function showModal() { this.open = true; };
  HTMLDialogElement.prototype.close = function close() { this.open = false; };
});
afterEach(cleanup);
beforeEach(() => {
  vi.clearAllMocks();
  repository.listAgentApps.mockResolvedValue({apps: [blocked, web, local], truncated: false});
  repository.setAgentAppBlock.mockResolvedValue({block: null});
});

function Harness() {
  return <AgentAppsWorkspace controller={useAgentAppsController({enabled: true, onError})} />;
}
const draw = () => render(
  <QueryClientProvider client={new QueryClient({defaultOptions: {queries: {retry: false}}})}>
    <AdminPendingOperationProvider><Harness /></AdminPendingOperationProvider>
  </QueryClientProvider>,
);
const ask = async (action: string) => {
  fireEvent.click(await screen.findByRole("button", {name: action}));
  return within(screen.getByRole("dialog", {name: `${action}?`}));
};

it("lists each app by where it leads, how many use it and why it is blocked", async () => {
  draw();
  expect(await screen.findByText("Example Agent")).toBeTruthy();
  expect(screen.getByText(/^agent\.example\.com · /u)).toBeTruthy();
  expect(screen.getByText(/14 connections at 9 organizers · Last active 22 Dec$/u)).toBeTruthy();
  expect(screen.getByText(/^Runs on the person's own computer/u)).toBeTruthy();
  expect(screen.getByText(/1 connection at 1 organizer · Last active 20 Dec$/u)).toBeTruthy();
  expect(screen.getByText("Blocked 21 Dec")).toBeTruthy();
  expect(screen.getByText(/It kept answers\./u)).toBeTruthy();
});

it("blocks an app only with a reason, then reloads", async () => {
  draw();
  const dialog = await ask("Block Example Agent");
  const confirm = dialog.getByRole<HTMLButtonElement>("button", {name: "Block"});
  expect(confirm.disabled).toBe(true);
  fireEvent.change(dialog.getByRole("textbox", {name: "Why"}), {target: {value: "  It leaked answers.  "}});
  fireEvent.click(confirm);
  await waitFor(() => expect(repository.listAgentApps).toHaveBeenCalledTimes(2));
  expect(repository.setAgentAppBlock.mock.calls[0]?.[0]).toEqual(
    {appKey: "https://agent.example.com", blocked: true, reason: "It leaked answers."});
  expect(screen.queryByRole("dialog")).toBeNull();
});

it("unblocks without a reason, and says when a block is easy to get around", async () => {
  draw();
  const local = await ask("Block Sample Helper");
  expect(local.getByText(/could return under another one/u)).toBeTruthy();
  fireEvent.click(local.getByRole("button", {name: "Cancel"}));
  expect(repository.setAgentAppBlock).not.toHaveBeenCalled();
  const dialog = await ask("Unblock sampleapp://");
  expect(dialog.queryByRole("textbox")).toBeNull();
  fireEvent.click(dialog.getByRole("button", {name: "Unblock"}));
  await waitFor(() => expect(repository.setAgentAppBlock).toHaveBeenCalled());
  expect(repository.setAgentAppBlock.mock.calls[0]?.[0]).toEqual({appKey: "sampleapp://", blocked: false});
});

it("shows why a change was refused", async () => {
  repository.setAgentAppBlock.mockRejectedValue(new Error("Say why you're blocking it."));
  draw();
  fireEvent.click((await ask("Unblock sampleapp://")).getByRole("button", {name: "Unblock"}));
  await waitFor(() => expect(onError).toHaveBeenLastCalledWith("Say why you're blocking it."));
});

it("says when nothing is connected and when the list fails", async () => {
  repository.listAgentApps.mockResolvedValue({apps: [], truncated: false});
  draw();
  expect(await screen.findByText("No organizer has connected an agent.")).toBeTruthy();
  cleanup();
  repository.listAgentApps.mockRejectedValue(new Error("offline"));
  draw();
  expect(await screen.findByText("Apps couldn't be loaded")).toBeTruthy();
});
