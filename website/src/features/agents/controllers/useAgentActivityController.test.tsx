import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, cleanup, renderHook, waitFor} from "@testing-library/react";
import type {ReactNode} from "react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";

const api = vi.hoisted(() => ({list: vi.fn()}));
vi.mock("../../../shared/firebase/firebase", () => ({listAgentActivity: api.list}));
import {useAgentActivityController} from "./useAgentActivityController";

const entry = (activityId: string) => ({activityId, action: "events.list", outcome: "done", people: 0, files: 0,
  at: "2026-12-22T12:00:00Z"});

function wrapper({children}: {children: ReactNode}) {
  return <QueryClientProvider client={client}>{children}</QueryClientProvider>;
}
let client = new QueryClient();

beforeEach(() => {
  client = new QueryClient();
});
afterEach(() => {
  cleanup();
  vi.clearAllMocks();
});

it("reads an agent's activity when it is opened, a page at a time, and closes it again", async () => {
  api.list.mockResolvedValueOnce({today: {people: 3, exports: 1}, entries: [entry("one")], nextCursor: "1_one"})
    .mockResolvedValueOnce({today: {people: 3, exports: 1}, entries: [entry("two")], nextCursor: null});
  const {result} = renderHook(() => useAgentActivityController("member", "harbor"), {wrapper});
  expect(api.list).not.toHaveBeenCalled();
  act(() => result.current.toggle("connection-one"));
  await waitFor(() => expect(result.current.phase).toBe("ready"));
  expect(api.list).toHaveBeenLastCalledWith({organizerId: "harbor", connectionId: "connection-one"});
  act(() => result.current.showMore?.());
  await waitFor(() => expect(result.current.entries.map((item) => item.activityId)).toEqual(["one", "two"]));
  expect(api.list).toHaveBeenLastCalledWith({organizerId: "harbor", connectionId: "connection-one", cursor: "1_one"});
  expect(result.current.showMore).toBeNull();
  expect(result.current.today).toEqual({people: 3, exports: 1});
  act(() => result.current.toggle("connection-one"));
  expect(result.current.openId).toBeNull();
});

it("says when the activity could not load, and can try again", async () => {
  api.list.mockRejectedValueOnce(new Error("offline")).mockResolvedValue({today: {people: 0, exports: 0}, entries: [], nextCursor: null});
  const {result} = renderHook(() => useAgentActivityController("member", "harbor"), {wrapper});
  act(() => result.current.toggle("connection-one"));
  await waitFor(() => expect(result.current.phase).toBe("failed"));
  act(() => result.current.retry());
  await waitFor(() => expect(result.current.phase).toBe("ready"));
});
