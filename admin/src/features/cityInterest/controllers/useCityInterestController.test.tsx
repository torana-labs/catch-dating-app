import {act, renderHook, waitFor} from "@testing-library/react";
import {describe, expect, it} from "vitest";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import {sampleCityInterest} from "../api/cityInterestRepository";
import {useCityInterestController} from "./useCityInterestController";

describe("useCityInterestController", () => {
  it("reads interest by city", async () => {
    const {wrapper} = createQueryHarness();
    const {result} = renderHook(() => useCityInterestController(), {wrapper});
    expect(result.current.loadState).toBe("loading");
    await waitFor(() => expect(result.current.loadState).toBe("ready"));
    expect(result.current.data).toEqual(sampleCityInterest());
  });

  it("keeps what is on screen when a refresh fails", async () => {
    const {client, wrapper} = createQueryHarness();
    const {result} = renderHook(() => useCityInterestController(), {wrapper});
    await waitFor(() => expect(result.current.loadState).toBe("ready"));
    await act(async () => {
      await Promise.allSettled(client.getQueryCache().getAll().map((query) =>
        query.fetch({...query.options, queryFn: () => Promise.reject(new Error("The connection dropped."))})));
      await new Promise((done) => setTimeout(done));
    });
    expect(result.current.loadState).toBe("ready");
  });
});
