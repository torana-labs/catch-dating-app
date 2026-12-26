import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, renderHook, waitFor} from "@testing-library/react";
import type {ReactNode} from "react";
import {beforeEach, describe, expect, it, vi} from "vitest";
import {sampleWalkthroughs, type WalkthroughHours} from "../../../shared/api/walkthroughsApi";
import {useWalkthroughsController} from "./useWalkthroughsController";

const api = vi.hoisted(() => ({list: vi.fn(), update: vi.fn(), save: vi.fn()}));
vi.mock("../../../shared/api/walkthroughsApi", async (original) => ({
  ...await original<typeof import("../../../shared/api/walkthroughsApi")>(),
  listWalkthroughs: api.list, updateWalkthrough: api.update, saveWalkthroughHours: api.save,
}));

const bookings = sampleWalkthroughs(Date.now());
const hours = {enabled: true} as WalkthroughHours;

async function open(selectedId: string | null = null) {
  const on = {onSelect: vi.fn(), onError: vi.fn(), onNotice: vi.fn()};
  const client = new QueryClient({defaultOptions: {queries: {retry: false}}});
  const view = renderHook(() => useWalkthroughsController({selectedId, ...on}), {wrapper:
    ({children}: {children: ReactNode}) => <QueryClientProvider client={client}>{children}</QueryClientProvider>});
  await waitFor(() => expect(view.result.current.list.isSuccess).toBe(true));
  return {...on, view};
}

beforeEach(() => {
  vi.resetAllMocks();
  api.list.mockResolvedValue({bookings, calendar: {settings: hours}, availability: {revision: 7}, openSlotCount: 12});
  api.update.mockResolvedValue({});
  api.save.mockResolvedValue({});
});

describe("useWalkthroughsController", () => {
  it("shows booked walkthroughs ahead, and every one, newest first, behind", async () => {
    const {view} = await open(bookings[0].bookingId);
    expect(view.result.current.bookings.every(({status}) => status === "booked")).toBe(true);
    expect(view.result.current.bookings.length).toBeLessThan(bookings.length);
    expect(view.result.current.selected).toBe(bookings[0]);
    expect(view.result.current).toMatchObject({hours, revision: 7, openSlotCount: 12});
    const ahead = api.list.mock.calls[0][0].fromDate;
    act(() => view.result.current.setView("past"));
    await waitFor(() => expect(view.result.current.bookings).toEqual([...bookings].reverse()));
    expect(api.list.mock.lastCall?.[0].fromDate < ahead).toBe(true);
  });

  it("confirms with the note, keeps the booking open and reads the list again", async () => {
    const {view, onNotice, onSelect} = await open();
    await act(async () => view.result.current.confirm(bookings[0], "Sent the details"));
    await waitFor(() => expect(onNotice).toHaveBeenCalledWith(`Kavya Rao is confirmed for ${bookings[0].slot.label}.`));
    expect(api.update.mock.calls[0][0]).toEqual({bookingId: bookings[0].bookingId, action: "confirm", note: "Sent the details"});
    expect(onSelect).not.toHaveBeenCalled();
    await waitFor(() => expect(api.list).toHaveBeenCalledTimes(2));
  });

  it("cancels, closes the booking and says the host isn't told", async () => {
    const {view, onNotice, onSelect} = await open();
    await act(async () => view.result.current.cancel(bookings[0], ""));
    await waitFor(() => expect(onSelect).toHaveBeenCalledWith(null));
    expect(api.update.mock.calls[0][0]).toEqual({bookingId: bookings[0].bookingId, action: "cancel"});
    expect(onNotice.mock.lastCall?.[0]).toMatch(/isn't told/u);
  });

  it("says why a change was refused and leaves the booking open", async () => {
    api.update.mockRejectedValue(new Error("This walkthrough already happened."));
    const {view, onError, onNotice, onSelect} = await open();
    await act(async () => view.result.current.cancel(bookings[0], ""));
    await waitFor(() => expect(onError).toHaveBeenLastCalledWith("This walkthrough already happened."));
    expect(onNotice).not.toHaveBeenCalled();
    expect(onSelect).not.toHaveBeenCalled();
  });

  it("saves hours against the version that was read, and explains someone else's change", async () => {
    const {view, onNotice} = await open();
    let problem: string | null = "unset";
    await act(async () => {problem = await view.result.current.saveHours(hours, 7);});
    expect(problem).toBeNull();
    expect(api.save.mock.calls[0][0]).toEqual({settings: hours, expectedRevision: 7});
    expect(onNotice).toHaveBeenLastCalledWith("Hours saved. The website offers them now.");
    api.save.mockRejectedValue(Object.assign(new Error("aborted"), {code: "functions/aborted"}));
    await act(async () => {problem = await view.result.current.saveHours(hours, 7);});
    expect(problem).toMatch(/Someone else changed the hours/u);
  });

  it("runs one change at a time", async () => {
    let release!: () => void;
    api.update.mockImplementation(() => new Promise<void>((resolve) => {release = resolve;}));
    const {view, onError} = await open();
    act(() => view.result.current.confirm(bookings[0], ""));
    await act(async () => view.result.current.confirm(bookings[1], ""));
    expect(onError).toHaveBeenLastCalledWith(expect.stringMatching(/still being saved/u));
    await waitFor(() => expect(api.update).toHaveBeenCalledTimes(1));
    await act(async () => release());
  });
});
