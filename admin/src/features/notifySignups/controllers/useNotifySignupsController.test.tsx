import {act, renderHook, waitFor} from "@testing-library/react";
import {beforeEach, describe, expect, it, vi} from "vitest";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import * as repository from "../api/notifySignupsRepository";
import {useNotifySignupsController} from "./useNotifySignupsController";

const setup = async () => {
  const onError = vi.fn();
  const onNotice = vi.fn();
  const {wrapper} = createQueryHarness();
  const {result} = renderHook(() => useNotifySignupsController({onError, onNotice}), {wrapper});
  await waitFor(() => expect(result.current.loadState).toBe("ready"));
  return {result, onError, onNotice};
};

beforeEach(() => vi.restoreAllMocks());

describe("useNotifySignupsController", () => {
  it("opens one city's people and exports only them", async () => {
    const manage = vi.spyOn(repository, "manageNotifySignups");
    const {result} = await setup();
    const group = result.current.data!.groups[1]!;
    act(() => result.current.open(group));
    await waitFor(() => expect(result.current.groupLoading).toBe(false));
    expect(result.current.data!.opening?.cityId).toBe(group.cityId);
    await act(async () => {
      expect((await result.current.exportNumbers())?.rowCount).toBe(1);
    });
    expect(manage.mock.calls[0]![0]).toEqual({action: "export", notice: "cityLaunch", cityKey: group.cityKey});
  });

  it("approves exactly what was shown, and says why when the server refuses", async () => {
    const manage = vi.spyOn(repository, "manageNotifySignups");
    const {result, onError, onNotice} = await setup();
    act(() => result.current.open(result.current.data!.groups[1]!));
    await waitFor(() => expect(result.current.groupLoading).toBe(false));
    const opening = result.current.data!.opening!;
    await act(async () => {
      expect(await result.current.approve(opening)).toBe(true);
    });
    expect(manage.mock.calls[0]![0]).toEqual({action: "approveOpening", cityId: opening.cityId, people: 93, reviewHash: opening.reviewHash});
    expect(onNotice).toHaveBeenCalledWith(expect.stringContaining("93 people"));
    manage.mockRejectedValueOnce(new Error("Who would get this has changed. Review it again."));
    await act(async () => {
      expect(await result.current.approve(opening)).toBe(false);
    });
    expect(onError).toHaveBeenLastCalledWith("Who would get this has changed. Review it again.");
  });
});
