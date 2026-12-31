import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, cleanup, renderHook, waitFor} from "@testing-library/react";
import type {ReactNode} from "react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";

const api = vi.hoisted(() => ({list: vi.fn(), decide: vi.fn()}));
vi.mock("../../../shared/firebase/firebase", () => ({listAgentApprovals: api.list, decideAgentApproval: api.decide}));
import {connectedAgentsCopy as copy} from "../../../content/agents";
import type {AgentApproval} from "../model/agentsModel";
import {useAgentApprovalsController} from "./useAgentApprovalsController";

const approval: AgentApproval = {approvalId: "ap_synthetic000000000000001", organizerId: "harbor", agentName: "Example Agent",
  commandId: "message.event-update", status: "pending", previewHash: "0".repeat(64), requestedAt: "2026-12-22T12:00:00Z",
  approveBy: "2026-12-23T12:00:00Z", summary: {headline: "Update to 24 guests", lines: []}};

function wrapper({children}: {children: ReactNode}) {
  return <QueryClientProvider client={client}>{children}</QueryClientProvider>;
}
let client = new QueryClient();

async function open(search = "") {
  vi.stubGlobal("location", {...window.location, search});
  const {result} = renderHook(() => useAgentApprovalsController("member"), {wrapper});
  await waitFor(() => expect(client.isFetching()).toBe(0));
  return result;
}

beforeEach(() => {
  client = new QueryClient();
  api.list.mockResolvedValue({approvals: [approval]});
});
afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
  vi.clearAllMocks();
});

it("reads nothing for a signed-out visitor", () => {
  renderHook(() => useAgentApprovalsController(null), {wrapper});
  expect(api.list).not.toHaveBeenCalled();
});

it("a declined request goes, and so does one that is over", async () => {
  const result = await open();
  api.decide.mockResolvedValueOnce({status: "declined", approval: {...approval, status: "declined"}});
  act(() => result.current.decide(approval, "decline"));
  await waitFor(() => expect(result.current.outcome).toEqual({ok: true, lines: [copy.approvals.declined]}));
  expect(result.current.approvals).toEqual([]);
  cleanup();
  client = new QueryClient();
  const second = await open();
  api.decide.mockRejectedValueOnce({code: "functions/not-found", message: "Gone."});
  act(() => second.current.decide(approval, "approve"));
  await waitFor(() => expect(second.current.outcome).toEqual({ok: false, lines: [copy.approvals.gone]}));
  expect(second.current.approvals).toEqual([]);
});

it("a refusal keeps the request, in the command's words or, when cut off, ours", async () => {
  const result = await open();
  api.decide.mockRejectedValueOnce({code: "functions/resource-exhausted", message: "You've sent 3 updates.",
    details: {reason: "send_limit_reached"}});
  act(() => result.current.decide(approval, "approve"));
  await waitFor(() => expect(result.current.outcome?.lines).toEqual(["You've sent 3 updates."]));
  api.decide.mockRejectedValueOnce({code: "functions/internal", message: "INTERNAL"});
  act(() => result.current.decide(approval, "approve"));
  await waitFor(() => expect(result.current.outcome?.lines).toEqual([copy.approvals.failed]));
  expect(result.current.approvals).toEqual([approval]);
});

it("a link to a request that is over says so, and a waiting one doesn't", async () => {
  expect((await open(`?approval=${approval.approvalId}`)).current.outcome).toBeNull();
  cleanup();
  client = new QueryClient();
  api.list.mockResolvedValue({approvals: []});
  expect((await open(`?approval=${approval.approvalId}`)).current.outcome).toEqual({ok: false, lines: [copy.approvals.gone]});
});
