import {act, renderHook, waitFor} from "@testing-library/react";
import {describe, expect, it, vi} from "vitest";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import {loadNominatorCredits} from "../api/growthRepository";
import {useGrowthController} from "./useGrowthController";

vi.mock("../api/growthRepository", async (importActual) => {
  const actual = await importActual<typeof import("../api/growthRepository")>();
  return {...actual, loadNominatorCredits: vi.fn(actual.loadNominatorCredits)};
});

describe("useGrowthController", () => {
  it("filters nominators and approves owed credit", async () => {
    const {wrapper} = createQueryHarness();
    const {result} = renderHook(() =>
      useGrowthController({initialView: "nominators"}), {wrapper});
    await waitFor(() => expect(result.current.loadState).toBe("ready"));
    expect(result.current.data?.cohorts).toHaveLength(5);
    act(() => result.current.setNominatorFilter("associate"));
    expect(result.current.nominators.every((row) => row.role === "associate"))
      .toBe(true);
    act(() => result.current.setNominatorFilter("all"));
    act(() => result.current.selectNominator("sample-neha"));
    await waitFor(() => expect(result.current.selectedCredit?.payable)
      .toBe(true));
    await act(async () => {
      expect(await result.current.approveCredit(null)).toBe(true);
    });
    await waitFor(() => expect(result.current.selectedCredit?.approvedMinor)
      .toBe(140_000));
  });

  it("filters the best organizers", async () => {
    const {wrapper} = createQueryHarness();
    const {result} = renderHook(() => useGrowthController({initialView:
      "best"}), {wrapper});
    await waitFor(() => expect(result.current.loadState).toBe("ready"));
    act(() => result.current.setBestFilter("quiet"));
    expect(result.current.best.map((row) => row.name))
      .toEqual(["Quayside Supper Club"]);
  });

  it("keeps what is on screen when a refresh fails", async () => {
    const {client, wrapper} = createQueryHarness();
    const {result} = renderHook(() => useGrowthController({initialView: "nominators"}), {wrapper});
    await waitFor(() => expect(result.current.loadState).toBe("ready"));
    await act(async () => {
      await Promise.allSettled(client.getQueryCache().getAll().map((query) =>
        query.fetch({...query.options, queryFn: () => Promise.reject(new Error("The connection dropped."))})));
      await new Promise((done) => setTimeout(done));
    });
    expect(result.current.loadState).toBe("ready");
  });

  it("tells credit details that failed from a nominator with none", async () => {
    vi.mocked(loadNominatorCredits).mockRejectedValueOnce(new Error("The connection dropped."));
    const {wrapper} = createQueryHarness();
    const {result} = renderHook(() => useGrowthController({initialView: "nominators"}), {wrapper});
    await waitFor(() => expect(result.current.creditsFailed).toBe(true));
    act(() => result.current.retryCredits());
    await waitFor(() => expect(result.current.credits).not.toBeNull());
    expect(result.current.creditsFailed).toBe(false);
  });
});
