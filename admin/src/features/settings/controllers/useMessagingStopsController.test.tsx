import {act, renderHook, waitFor} from "@testing-library/react";
import {beforeEach, describe, expect, it, vi} from "vitest";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import {useMessagingStopsController} from "./useMessagingStopsController";

const mocks = vi.hoisted(() => ({
  loadMessagingStops: vi.fn(),
  saveMessagingStops: vi.fn(),
}));

vi.mock("../api/messagingStopsRepository", () => mocks);

const none = {channels: [], updatedAtMillis: null, updatedByUid: null};
const whatsappStopped = {channels: ["whatsapp"],
  updatedAtMillis: 1_800_000_000_000, updatedByUid: "staff-1"};

function open(canEdit = true) {
  const onError = vi.fn();
  const onNotice = vi.fn();
  const {wrapper} = createQueryHarness();
  const {result} = renderHook(() =>
    useMessagingStopsController({canEdit, onError, onNotice}), {wrapper});
  return {onError, onNotice, result};
}

describe("useMessagingStopsController", () => {
  beforeEach(() => {
    vi.resetAllMocks();
    mocks.loadMessagingStops.mockResolvedValue(none);
  });

  it("shows what the server saved", async () => {
    mocks.saveMessagingStops.mockResolvedValue(whatsappStopped);
    const {onError, onNotice, result} = open();
    await waitFor(() => expect(result.current.loadState).toBe("ready"));
    await act(async () => {
      expect(await result.current.save(["whatsapp"])).toBe(true);
    });
    expect(mocks.saveMessagingStops.mock.calls[0]?.[0]).toEqual(["whatsapp"]);
    await waitFor(() =>
      expect(result.current.stops).toEqual(whatsappStopped));
    expect(onError).toHaveBeenLastCalledWith(null);
    expect(onNotice).toHaveBeenCalledTimes(1);
  });

  it("keeps the channels as they were when the save fails", async () => {
    mocks.saveMessagingStops.mockRejectedValue(new Error("Try again."));
    const {onError, onNotice, result} = open();
    await waitFor(() => expect(result.current.loadState).toBe("ready"));
    await act(async () => {
      expect(await result.current.save(["whatsapp"])).toBe(false);
    });
    expect(result.current.stops).toEqual(none);
    expect(onError).toHaveBeenLastCalledWith("Try again.");
    expect(onNotice).not.toHaveBeenCalled();
  });

  it("refuses staff who may only look", async () => {
    const {onError, result} = open(false);
    await waitFor(() => expect(result.current.loadState).toBe("ready"));
    await act(async () => {
      expect(await result.current.save(["whatsapp"])).toBe(false);
    });
    expect(mocks.saveMessagingStops).not.toHaveBeenCalled();
    expect(onError).toHaveBeenLastCalledWith(
      "Only the owner or an admin can stop messages.");
  });

  it("sends a double click once", async () => {
    let finish: (value: unknown) => void = () => undefined;
    mocks.saveMessagingStops.mockReturnValue(new Promise((resolve) => {
      finish = resolve;
    }));
    const {result} = open();
    await waitFor(() => expect(result.current.loadState).toBe("ready"));
    await act(async () => {
      const first = result.current.save(["whatsapp"]);
      expect(await result.current.save([])).toBe(false);
      finish(whatsappStopped);
      expect(await first).toBe(true);
    });
    expect(mocks.saveMessagingStops).toHaveBeenCalledTimes(1);
  });

  it("says when the channels could not be loaded", async () => {
    mocks.loadMessagingStops.mockRejectedValue(new Error("offline"));
    const {result} = open();
    await waitFor(() => expect(result.current.loadState).toBe("error"));
    expect(result.current.stops).toBeNull();
  });
});
