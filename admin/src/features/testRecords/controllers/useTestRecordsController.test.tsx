import {act, renderHook, waitFor} from "@testing-library/react";
import {expect, it, vi} from "vitest";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import {useTestRecordsController} from "./useTestRecordsController";

it("says why a mark was not saved", async () => {
  const {wrapper} = createQueryHarness();
  const onError = vi.fn();
  const onNotice = vi.fn();
  const {result} = renderHook(() => useTestRecordsController({onError, onNotice}), {wrapper});
  await waitFor(() => expect(result.current.loadState).toBe("ready"));
  let saved: boolean | undefined;
  await act(async () => {
    saved = await result.current.change({kind: "organizer", value: "sample", test: true});
  });
  expect(saved).toBe(false);
  expect(onError).toHaveBeenLastCalledWith("Sample data can’t be marked.");
  expect(onNotice).not.toHaveBeenCalled();
});
