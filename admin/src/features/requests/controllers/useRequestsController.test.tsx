import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, renderHook, waitFor} from "@testing-library/react";
import type {ReactNode} from "react";
import {beforeEach, expect, it, vi} from "vitest";
import {AdminPendingOperationProvider} from "../../../shared/pendingOperation";
import type {AssistantRequest} from "../../../shared/api/assistantRequestsApi";
import {useRequestsController} from "./useRequestsController";

const api = vi.hoisted(() => ({listAssistantRequests: vi.fn(), decideAssistantRequest: vi.fn()}));
vi.mock("../../../shared/api/assistantRequestsApi", () => api);

const request = (letter: string): AssistantRequest => ({
  approvalId: `ap_${letter.repeat(24)}`, organizerId: null, agentName: "Example Assistant", commandId: "organizers.update",
  status: "pending", previewHash: letter.repeat(64), permission: "Correct records", guiPath: "/organizers",
  summary: {headline: `Correction ${letter}`, lines: []}, rows: [],
  requestedAt: "2026-12-23T08:00:00.000Z", approveBy: "2026-12-24T08:00:00.000Z"});
const [first, second] = [request("a"), request("b")];
const onSelect = vi.fn();
const onError = vi.fn();
const onNotice = vi.fn();

function draw(selectedId: string | null) {
  const client = new QueryClient({defaultOptions: {queries: {retry: false}}});
  return renderHook(() => useRequestsController({isSessionReady: true, selectedId, onSelect, onError, onNotice}), {
    wrapper: ({children}: {children: ReactNode}) => (
      <QueryClientProvider client={client}><AdminPendingOperationProvider>{children}</AdminPendingOperationProvider></QueryClientProvider>
    )});
}

beforeEach(() => {
  vi.clearAllMocks();
  api.listAssistantRequests.mockResolvedValue([first, second]);
});

it("answers once, for the preview on screen, and opens the next request", async () => {
  let finish: (value: unknown) => void = () => undefined;
  api.decideAssistantRequest.mockReturnValue(new Promise((resolve) => {
    finish = resolve;
  }));
  const {result} = draw(first.approvalId);
  await waitFor(() => expect(result.current.selected).toEqual(first));
  act(() => {
    result.current.approve(first);
    result.current.decline(first);
  });
  await act(async () => finish({status: "approved", approval: first}));
  expect(api.decideAssistantRequest).toHaveBeenCalledTimes(1);
  expect(api.decideAssistantRequest.mock.calls[0]?.[0]).toEqual(
    {approvalId: first.approvalId, decision: "approve", previewHash: first.previewHash});
  await waitFor(() => expect(onSelect).toHaveBeenCalledWith(second.approvalId));
});

it("says why an answer failed and keeps the request open", async () => {
  api.decideAssistantRequest.mockRejectedValue(new Error("This request isn't waiting for your approval any more."));
  const {result} = draw(first.approvalId);
  await waitFor(() => expect(result.current.selected).toEqual(first));
  await act(async () => result.current.approve(first));
  await waitFor(() => expect(onError).toHaveBeenLastCalledWith(expect.stringMatching(/isn't waiting/u)));
  expect(onSelect).not.toHaveBeenCalled();
});
