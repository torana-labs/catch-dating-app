import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {cleanup, fireEvent, render, screen, waitFor, within} from "@testing-library/react";
import {useState} from "react";
import {afterEach, beforeAll, beforeEach, describe, expect, it, vi} from "vitest";
import {sampleWalkthroughHours, sampleWalkthroughs, type WalkthroughList} from "../../../shared/api/walkthroughsApi";
import {AdminPendingOperationProvider} from "../../../shared/pendingOperation";
import {WalkthroughsRouteScreen} from "./WalkthroughsRouteScreen";

const api = vi.hoisted(() => ({list: vi.fn(), update: vi.fn(), save: vi.fn()}));
vi.mock("../../../shared/api/walkthroughsApi", async (original) => ({...await original<object>(),
  listWalkthroughs: api.list, updateWalkthrough: api.update, saveWalkthroughHours: api.save}));

const [toConfirm, confirmed, cancelled] = sampleWalkthroughs(Date.now());
const answer = (patch: Partial<WalkthroughList> = {}): WalkthroughList => ({generatedAt: new Date().toISOString(), timeZone: "Asia/Kolkata",
  fromDate: "2026-11-01", toDate: "2026-12-30", availability: {settings: sampleWalkthroughHours, revision: 4, updatedAt: "2026-11-01T00:00:00.000Z",
    updatedByUid: "sample-owner"}, calendar: {source: "saved", settings: sampleWalkthroughHours}, openSlotCount: 12,
  bookings: [toConfirm!, confirmed!, cancelled!], truncated: false, ...patch});

const onError = vi.fn();
const onNotice = vi.fn();

function Route({start}: {start: string | null}) {
  const [selectedId, setSelectedId] = useState(start);
  return <WalkthroughsRouteScreen onError={onError} onNotice={onNotice} onSelect={setSelectedId} selectedId={selectedId} />;
}
const draw = (start: string | null = null) => render(
  <QueryClientProvider client={new QueryClient({defaultOptions: {queries: {retry: false}}})}>
    <AdminPendingOperationProvider><Route start={start} /></AdminPendingOperationProvider>
  </QueryClientProvider>);

describe("Walkthroughs", () => {
  beforeAll(() => {
    HTMLDialogElement.prototype.showModal = function showModal() { this.open = true; };
    HTMLDialogElement.prototype.close = function close() { this.open = false; };
  });
  beforeEach(() => {
    vi.resetAllMocks();
    api.list.mockImplementation(async () => answer());
    api.update.mockResolvedValue(toConfirm);
    api.save.mockResolvedValue(undefined);
  });
  afterEach(cleanup);

  it("lists what is coming up, without the cancelled ones, and asks for the past when it is picked", async () => {
    draw();
    expect(await screen.findByText("Kavya Rao")).toBeTruthy();
    expect(screen.getByText("Arjun Bhatia")).toBeTruthy();
    // The time leads the row's second line, so neither a narrow pane nor a phone can lose it.
    expect(screen.getByText((text) => text.startsWith(`${toConfirm!.slot.label} · `))).toBeTruthy();
    expect(screen.queryByText("Meher Shah")).toBeNull();
    fireEvent.click(screen.getByRole("button", {name: "Past"}));
    expect(await screen.findByText("Meher Shah")).toBeTruthy();
    const [upcoming, past] = api.list.mock.calls.map(([input]) => input as {fromDate: string; days: number});
    expect(upcoming!.days).toBe(60);
    expect(Date.parse(upcoming!.fromDate) - Date.parse(past!.fromDate)).toBe(60 * 86_400_000);
  });

  it("confirms a booking without a note", async () => {
    draw(toConfirm!.bookingId);
    fireEvent.click(await screen.findByRole("button", {name: "I confirmed it"}));
    await waitFor(() => expect(api.update.mock.calls[0]![0]).toEqual({bookingId: toConfirm!.bookingId, action: "confirm"}));
    await waitFor(() => expect(onNotice).toHaveBeenCalledWith(`Kavya Rao is confirmed for ${toConfirm!.slot.label}.`));
  });

  it("cancels only with a reason, and says the host isn't told", async () => {
    draw(confirmed!.bookingId);
    fireEvent.click(await screen.findByRole("button", {name: "Cancel it"}));
    expect(api.update).not.toHaveBeenCalled();
    fireEvent.change(screen.getByRole("textbox", {name: /Note for the record/u}), {target: {value: "They asked us to"}});
    fireEvent.click(screen.getByRole("button", {name: "Cancel it"}));
    await waitFor(() => expect(api.update.mock.calls[0]![0]).toEqual({bookingId: confirmed!.bookingId, action: "cancel", note: "They asked us to"}));
    await waitFor(() => expect(onNotice).toHaveBeenCalledWith(expect.stringContaining("isn't told")));
  });

  it("says why a change was refused", async () => {
    api.update.mockRejectedValue(new Error("This booking was cancelled."));
    draw(toConfirm!.bookingId);
    fireEvent.click(await screen.findByRole("button", {name: "I confirmed it"}));
    await waitFor(() => expect(onError).toHaveBeenLastCalledWith("This booking was cancelled."));
  });

  it("saves hours against the copy it opened, and keeps the sheet open when someone else saved first", async () => {
    draw();
    await screen.findByText("Kavya Rao");
    fireEvent.click(screen.getByRole("button", {name: "Change hours"}));
    const sheet = within(screen.getByRole("dialog"));
    const monday = () => within(sheet.getByRole("group", {name: /^Monday/u}));
    fireEvent.click(sheet.getByRole("button", {name: "Remove Friday 10:00 to 18:00"}));
    fireEvent.change(monday().getByLabelText("Until"), {target: {value: "10:00"}});
    fireEvent.click(sheet.getByRole("button", {name: "Save hours"}));
    expect(await sheet.findByText("Monday: the hours must end after they start.")).toBeTruthy();
    expect(api.save).not.toHaveBeenCalled();

    api.save.mockRejectedValueOnce(Object.assign(new Error("Reload"), {code: "functions/aborted"}));
    fireEvent.change(monday().getByLabelText("Until"), {target: {value: "13:00"}});
    fireEvent.click(sheet.getByRole("button", {name: "Save hours"}));
    expect(await sheet.findByText(/Someone else changed the hours/u)).toBeTruthy();
    const [saved] = api.save.mock.calls[0]!;
    expect(saved.expectedRevision).toBe(4);
    expect(saved.settings.weeklyWindows).toHaveLength(4);
    expect(saved.settings.weeklyWindows[0]).toEqual({weekday: 1, start: "10:00", end: "13:00"});

    fireEvent.click(sheet.getByRole("button", {name: "Save hours"}));
    await waitFor(() => expect(screen.queryByRole("dialog")).toBeNull());
  });

  it("starts from revision 0 while the standard hours are in use", async () => {
    api.list.mockImplementation(async () => answer({availability: null, calendar: {source: "default", settings: sampleWalkthroughHours}}));
    draw();
    await screen.findByText("Kavya Rao");
    fireEvent.click(screen.getByRole("button", {name: "Change hours"}));
    fireEvent.click(within(screen.getByRole("dialog")).getByRole("button", {name: "Save hours"}));
    await waitFor(() => expect(api.save.mock.calls[0]![0].expectedRevision).toBe(0));
  });

  it("offers a retry when the list doesn't load", async () => {
    api.list.mockRejectedValue(new Error("offline"));
    draw();
    expect(await screen.findByText("Walkthroughs could not be loaded")).toBeTruthy();
    expect(screen.getByRole("button", {name: "Try again"})).toBeTruthy();
  });
});
