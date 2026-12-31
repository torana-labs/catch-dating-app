import {renderHook, waitFor} from "@testing-library/react";
import {expect, it, vi} from "vitest";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import {useLeadFollowUps} from "./useLeadFollowUps";

const repository = vi.hoisted(() => ({listLeadFollowUps: vi.fn()}));
vi.mock("../api/leadFollowUpsRepository", () => repository);

it("reads the leads to follow up, and says when it couldn't", async () => {
  const row = {itemId: "enquiry-loft", title: "List a space: The Loft", followUpAt: "2026-11-05T04:30:00.000Z", assigneeName: "Riya Sharma"};
  repository.listLeadFollowUps.mockResolvedValueOnce([row]);
  const first = renderHook(() => useLeadFollowUps(), {wrapper: createQueryHarness().wrapper});
  await waitFor(() => expect(first.result.current.rows).toEqual([row]));
  repository.listLeadFollowUps.mockRejectedValue(new Error("offline"));
  const second = renderHook(() => useLeadFollowUps(), {wrapper: createQueryHarness().wrapper});
  await waitFor(() => expect(second.result.current.isFailed).toBe(true));
  expect(second.result.current.rows).toEqual([]);
});
