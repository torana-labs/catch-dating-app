import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, cleanup, renderHook, waitFor} from "@testing-library/react";
import type {ReactNode} from "react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";

const api = vi.hoisted(() => ({reviewed: vi.fn(), previewed: vi.fn(), saved: vi.fn()}));
vi.mock("../../../shared/firebase/firebase", () => ({previewPlanApproval: api.reviewed, previewEventPlan: api.previewed,
  saveEventPlan: api.saved}));
import {tournamentPlan} from "../../../stories/fixtures/eventPlanFixtures";
import type {ReviewedEvent} from "../model/eventReviewModel";
import {useEventPlanController} from "./useEventPlanController";

const event = {eventId: "event-one", organizerId: "harbor", revision: 3} as ReviewedEvent;
const target = {organizerId: "harbor", eventId: "event-one"};
const reviewed = (previewHash: string, missing: string[] = []) =>
  ({previewHash, result: {plan: tournamentPlan, problems: [], missing, booking: "form"}});
const problem = {reason: "matches_run_over", message: "The matches need more time.", fixes: [{label: "Use 5 courts.", input: {courts: 5}}]};

async function open() {
  const wrapper = ({children}: {children: ReactNode}) =>
    <QueryClientProvider client={new QueryClient()}>{children}</QueryClientProvider>;
  const {result} = renderHook(() => useEventPlanController({uid: "member", event, organizer: null, attempt: 0, active: true}), {wrapper});
  await waitFor(() => expect(result.current.controller.approval.status).not.toBe("loading"));
  return result;
}

beforeEach(() => {
  api.reviewed.mockResolvedValue(reviewed("read-one"));
  api.previewed.mockResolvedValue({status: "previewed", previewHash: "change", result: {problems: [], reasons: []}});
  api.saved.mockResolvedValue({});
});
afterEach(() => {
  cleanup();
  vi.resetAllMocks();
});

it("saves a part with the same request it checked, then reads the plan again", async () => {
  const plan = await open();
  expect(plan.current.previewHash).toBe("read-one");
  act(() => plan.current.controller.edit("run"));
  api.reviewed.mockResolvedValue(reviewed("read-two"));
  act(() => plan.current.controller.save({courts: 5}));
  await waitFor(() => expect(plan.current.controller.editing).toBeNull());
  const [key, input] = api.previewed.mock.calls[0];
  expect(input).toEqual({...target, courts: 5});
  expect(api.saved).toHaveBeenCalledWith(key, input, "change");
  expect(plan.current.previewHash).toBe("read-two");
});

it("keeps the editor open with the reason and fixes, and a fix goes with the change it was offered for", async () => {
  const plan = await open();
  act(() => plan.current.controller.edit("event"));
  api.previewed.mockResolvedValueOnce({status: "refused", result: {problems: [problem], reasons: ["matches_run_over"]}});
  act(() => plan.current.controller.save({capacity: 64}));
  await waitFor(() => expect(plan.current.controller.saveProblems).toEqual([problem]));
  expect(plan.current.controller).toMatchObject({editing: "event", saveFailed: null});
  expect(api.saved).not.toHaveBeenCalled();
  act(() => plan.current.controller.takeFix({courts: 5}));
  await waitFor(() => expect(plan.current.controller.editing).toBeNull());
  expect(api.previewed.mock.calls[1][1]).toEqual({...target, capacity: 64, courts: 5});
});

it("closes without saving when nothing changed", async () => {
  const plan = await open();
  act(() => plan.current.controller.edit("run"));
  api.previewed.mockResolvedValue({status: "refused", result: {problems: [], reasons: ["nothing_to_change"]}});
  act(() => plan.current.controller.save({courts: 4}));
  await waitFor(() => expect(plan.current.controller.editing).toBeNull());
  expect(api.saved).not.toHaveBeenCalled();
});

it("says whether someone else changed the plan or the save failed, and forgets it on the next edit", async () => {
  const plan = await open();
  act(() => plan.current.controller.edit("run"));
  api.saved.mockRejectedValueOnce(Object.assign(new Error("aborted"), {code: "functions/aborted"}));
  act(() => plan.current.controller.save({courts: 5}));
  await waitFor(() => expect(plan.current.controller.saveFailed).toBe("changed"));
  api.saved.mockRejectedValueOnce(new Error("offline"));
  act(() => plan.current.controller.save({courts: 5}));
  await waitFor(() => expect(plan.current.controller.saveFailed).toBe("failed"));
  act(() => plan.current.controller.edit("event"));
  await waitFor(() => expect(plan.current.controller.saveFailed).toBeNull());
});

it("names no plan to approve while something is missing or it couldn't be read", async () => {
  api.reviewed.mockResolvedValue(reviewed("read-one", ["venue"]));
  const missing = await open();
  expect(missing.current.controller.approval).toMatchObject({status: "ready", missing: ["venue"], booking: "form"});
  expect(missing.current.previewHash).toBeNull();
  cleanup();
  api.reviewed.mockRejectedValue(new Error("offline"));
  const failed = await open();
  expect(failed.current.controller.approval.status).toBe("failed");
  expect(failed.current.previewHash).toBeNull();
});
