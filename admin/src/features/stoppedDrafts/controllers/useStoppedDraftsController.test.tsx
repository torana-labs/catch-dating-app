import {act, renderHook, waitFor} from "@testing-library/react";
import {expect, it} from "vitest";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import {useStoppedDraftsController} from "./useStoppedDraftsController";

it("adds the claimed drafts when asked", async () => {
  const {wrapper} = createQueryHarness();
  const {result} = renderHook(() => useStoppedDraftsController(), {wrapper});
  await waitFor(() => expect(result.current.data?.rows).toHaveLength(3));
  act(() => result.current.toggle("includeClaimed"));
  await waitFor(() => expect(result.current.data?.rows).toHaveLength(4));
});
