import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {cleanup, fireEvent, render, screen, waitFor} from "@testing-library/react";
import {useState} from "react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";
import {AdminPendingOperationProvider} from "../../../shared/pendingOperation";
import type {AssistantRequest} from "../../../shared/api/assistantRequestsApi";
import {RequestsRouteScreen} from "./RequestsRouteScreen";

const api = vi.hoisted(() => ({listAssistantRequests: vi.fn(), decideAssistantRequest: vi.fn()}));
vi.mock("../../../shared/api/assistantRequestsApi", () => api);

const request = (letter: string, patch: Partial<AssistantRequest> = {}): AssistantRequest => ({
  approvalId: `ap_${letter.repeat(24)}`, organizerId: null, agentName: "Example Assistant", commandId: "organizers.update",
  status: "pending", previewHash: letter.repeat(64), permission: "Correct records", guiPath: "/organizers",
  summary: {headline: `Correction ${letter}`, lines: ["Description is now Old words"]},
  rows: [{label: "Description", value: "New words"}], requestedAt: "2026-12-23T08:00:00.000Z",
  approveBy: "2026-12-24T08:00:00.000Z", ...patch});
const first = request("a");
const second = request("b");
const onError = vi.fn();
const onNotice = vi.fn();

function Harness({start}: {start: string | null}) {
  const [selectedId, setSelectedId] = useState(start);
  return <RequestsRouteScreen isSessionReady selectedId={selectedId} onSelect={setSelectedId} onError={onError} onNotice={onNotice} />;
}
const draw = (start: string | null = first.approvalId) => render(
  <QueryClientProvider client={new QueryClient({defaultOptions: {queries: {retry: false}}})}>
    <AdminPendingOperationProvider><Harness start={start} /></AdminPendingOperationProvider>
  </QueryClientProvider>,
);

afterEach(cleanup);
beforeEach(() => {
  vi.clearAllMocks();
  api.listAssistantRequests.mockResolvedValue([first, second]);
});

it("shows everything a request would send and approves that exact preview", async () => {
  api.decideAssistantRequest.mockResolvedValue({status: "approved",
    approval: {...first, status: "approved", summary: {headline: "Done: Correction a", lines: []}}});
  draw();
  expect(await screen.findByText("New words")).toBeTruthy();
  expect(screen.getByText("Description is now Old words")).toBeTruthy();
  fireEvent.click(screen.getByRole("button", {name: "Approve"}));
  await waitFor(() => expect(onNotice).toHaveBeenCalledWith("Done: Correction a"));
  expect(api.decideAssistantRequest.mock.calls[0]?.[0]).toEqual({approvalId: first.approvalId, decision: "approve", previewHash: first.previewHash});
  // The next request opens, so a person can work through them.
  expect(await screen.findByRole("heading", {name: "Correction b"})).toBeTruthy();
});

it("shows the new state when the record changed, and does nothing else", async () => {
  const fresh = request("a", {previewHash: "c".repeat(64), summary: {headline: "Correction a", lines: ["Description is now Newer words"]}});
  api.decideAssistantRequest.mockResolvedValue({status: "changed", approval: fresh});
  draw();
  await screen.findByText("New words");
  api.listAssistantRequests.mockResolvedValue([fresh, second]);
  fireEvent.click(screen.getByRole("button", {name: "Approve"}));
  expect(await screen.findByText("Description is now Newer words")).toBeTruthy();
  expect(onError).toHaveBeenLastCalledWith(expect.stringMatching(/nothing was done/u));
  expect(onNotice).not.toHaveBeenCalledWith(expect.stringMatching(/Done/u));
});

it("declines without changing anything", async () => {
  api.decideAssistantRequest.mockResolvedValue({status: "declined", approval: {...first, status: "declined"}});
  draw();
  await screen.findByText("New words");
  fireEvent.click(screen.getByRole("button", {name: "Decline"}));
  await waitFor(() => expect(onNotice).toHaveBeenCalledWith("Declined. Nothing was changed."));
});

it("says when nothing waits, when a linked request is over, and when loading fails", async () => {
  api.listAssistantRequests.mockResolvedValue([]);
  draw();
  expect(await screen.findByText("Nothing to approve")).toBeTruthy();
  expect(screen.getByText("This request isn't waiting any more")).toBeTruthy();
  cleanup();
  api.listAssistantRequests.mockRejectedValue(new Error("offline"));
  draw(null);
  expect(await screen.findByText("Requests could not be loaded")).toBeTruthy();
});
