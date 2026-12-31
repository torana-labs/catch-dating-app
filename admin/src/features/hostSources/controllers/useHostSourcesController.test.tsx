import {act, renderHook, waitFor} from "@testing-library/react";
import {expect, it} from "vitest";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import {useHostSourcesController} from "./useHostSourcesController";

it("reads the report again for another range", async () => {
  const {wrapper} = createQueryHarness();
  const {result} = renderHook(() => useHostSourcesController(), {wrapper});
  await waitFor(() => expect(result.current.data?.range).toBe("90d"));
  act(() => result.current.setRange("30d"));
  await waitFor(() => expect(result.current.data?.range).toBe("30d"));
  act(() => result.current.toggleTests());
  expect(result.current.includeTest).toBe(true);
});
