import {act, renderHook, waitFor} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {sampleUserAnalyticsReport} from "../../../shared/api/sampleData";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import {loadPersonActivity} from "../api/peopleRepository";
import {
  personActivityQuery,
  usePersonActivityController,
} from "./usePersonActivityController";

vi.mock("../api/peopleRepository", async (importOriginal) => ({
  ...await importOriginal<typeof import("../api/peopleRepository")>(),
  loadPersonActivity: vi.fn(async (query) => sampleUserAnalyticsReport(query)),
}));

const load = vi.mocked(loadPersonActivity);

afterEach(() => load.mockClear());

function renderActivity(canRead: boolean, uid: string | null = "user_829") {
  const {wrapper} = createQueryHarness();
  return renderHook(({id}) => usePersonActivityController({canRead, uid: id}),
    {initialProps: {id: uid}, wrapper});
}

describe("usePersonActivityController", () => {
  it("loads an owner's request, and only once asked", async () => {
    const {result} = renderActivity(true);
    expect(result.current?.view).toBe("idle");
    expect(load).not.toHaveBeenCalled();
    act(() => result.current?.load());
    await waitFor(() => expect(result.current?.report?.scope.userId)
      .toBe("user_829"));
    expect(load).toHaveBeenCalledWith({userId: "user_829", rangePreset: "30d",
      granularity: "day", startDate: null, endDate: null});
    expect(result.current?.view).toBe("partial");
  });

  it("gives anyone but an owner nothing, and never calls the server", async () => {
    const {result} = renderActivity(false);
    expect(result.current).toBeNull();
    await act(async () => {
      await new Promise((resolve) => window.setTimeout(resolve, 0));
    });
    expect(load).not.toHaveBeenCalled();
  });

  it("hides one person's activity when another is chosen", async () => {
    const {result, rerender} = renderActivity(true);
    act(() => result.current?.load());
    await waitFor(() => expect(result.current?.report).not.toBeNull());
    rerender({id: "user_830"});
    expect(result.current?.uid).toBe("user_830");
    expect(result.current?.report).toBeNull();
    expect(result.current?.view).toBe("idle");
  });

  it("holds an inverted custom range back from the server", async () => {
    const {result} = renderActivity(true);
    act(() => {
      result.current?.setRange("custom");
      result.current?.setStartDate("2026-07-10");
      result.current?.setEndDate("2026-07-01");
    });
    expect(result.current?.rangeIssue)
      .toBe("Start date must be on or before end date.");
    act(() => result.current?.load());
    await act(async () => {
      await new Promise((resolve) => window.setTimeout(resolve, 0));
    });
    expect(load).not.toHaveBeenCalled();
    act(() => result.current?.setEndDate("2026-07-20"));
    await waitFor(() => expect(load).toHaveBeenCalledWith(expect.objectContaining({
      rangePreset: "custom", startDate: "2026-07-10", endDate: "2026-07-20"})));
  });

  it("sends dates only for a custom range, with the grouping asked for", () => {
    expect(personActivityQuery({uid: "user_829", range: "90d", grouping: "week",
      startDate: "2026-07-01", endDate: "2026-07-20"})).toEqual({
      userId: "user_829", rangePreset: "90d", granularity: "week",
      startDate: null, endDate: null});
  });
});
