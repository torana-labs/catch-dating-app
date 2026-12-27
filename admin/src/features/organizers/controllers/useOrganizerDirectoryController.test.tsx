import {brand} from "@catch/brand";
import {act, renderHook, waitFor} from "@testing-library/react";
import {describe, expect, it, vi} from "vitest";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import {useOrganizerDirectoryController} from "./useOrganizerDirectoryController";
import {refreshOrganizerEvents} from "../api/organizerRecordsRepository";
import {maxEventLinks, parseEventLinks, useOrganizerOverviewController} from "./useOrganizerOverviewController";

vi.mock("../api/organizerRecordsRepository", async (importActual) => {
  const actual = await importActual<typeof import("../api/organizerRecordsRepository")>();
  return {...actual, refreshOrganizerEvents: vi.fn(actual.refreshOrganizerEvents)};
});
import {
  journeyStepCopy,
  cameFromLabel,
  creditToLabel,
  nextStepCopy,
  organizerClaimLabel,
  organizerPageLabel,
  organizerSubtitle,
  paymentsLabel,
  salesOwnerShortName,
  termsLabel,
  upcomingLabel,
} from "../model/organizerRecordLabels";

describe("useOrganizerDirectoryController", () => {
  it("shows real totals and narrows by chips", async () => {
    const {wrapper} = createQueryHarness();
    const {result} = renderHook(() => useOrganizerDirectoryController(),
      {wrapper});

    await waitFor(() => expect(result.current.loadState).toBe("ready"));
    expect(result.current.total).toBe(4);
    expect(result.current.views).toEqual(
      {all: 4, live: 3, unclaimed: 2, hidden: 0});
    expect(result.current.rows.map((row) => row.organizerId)).toEqual(
      ["moonmoth", "brindle", "sandbar-runners", "mumbai-padel-social"]);
    expect(result.current.rows[0].upcomingEventCount).toBe(2);

    act(() => result.current.toggleCity("in-mh-mumbai"));
    await waitFor(() => expect(result.current.total).toBe(3));
    // The city chips keep counting as if no city were picked.
    expect(result.current.facets?.cities.map((city) => city.count))
      .toEqual([3, 1]);

    act(() => result.current.toggleCity("in-mh-mumbai"));
    act(() => result.current.toggleMine());
    await waitFor(() => expect(result.current.total).toBe(2));
  });

  it("keeps what is on screen when a refresh fails", async () => {
    const {client, wrapper} = createQueryHarness();
    const {result} = renderHook(() => useOrganizerDirectoryController(), {wrapper});
    await waitFor(() => expect(result.current.loadState).toBe("ready"));
    await act(async () => {
      await Promise.allSettled(client.getQueryCache().getAll().map((query) =>
        query.fetch({...query.options, queryFn: () => Promise.reject(new Error("The connection dropped."))})));
      await new Promise((done) => setTimeout(done));
    });
    expect(result.current.loadState).toBe("ready");
  });

  it("keeps an organizer on screen when a refresh fails", async () => {
    const {client, wrapper} = createQueryHarness();
    const {result} = renderHook(() => useOrganizerOverviewController("moonmoth", {onError: vi.fn(), onNotice: vi.fn()}), {wrapper});
    await waitFor(() => expect(result.current.loadState).toBe("ready"));
    await act(async () => {
      await Promise.allSettled(client.getQueryCache().getAll().map((query) =>
        query.fetch({...query.options, queryFn: () => Promise.reject(new Error("The connection dropped."))})));
      await new Promise((done) => setTimeout(done));
    });
    expect(result.current.loadState).toBe("ready");
  });
});

describe("useOrganizerOverviewController", () => {
  it("loads an organizer's journey and next step", async () => {
    const {wrapper} = createQueryHarness();
    const {result} = renderHook(
      () => useOrganizerOverviewController("moonmoth", {onError: vi.fn(), onNotice: vi.fn()}), {wrapper});

    await waitFor(() => expect(result.current.loadState).toBe("ready"));
    expect(result.current.overview?.journey.map((step) => step.kind))
      .toEqual(["nominated", "listingBuilt", "approved", "listed"]);
    expect(result.current.overview?.nextStep).toBe("claim");
  });

  it("checks for new events and says what it is reading", async () => {
    const {wrapper} = createQueryHarness();
    const onError = vi.fn();
    const onNotice = vi.fn();
    const {result} = renderHook(
      () => useOrganizerOverviewController("moonmoth", {onError, onNotice}), {wrapper});
    await act(async () => { await result.current.checkForEvents(); });
    expect(onError).toHaveBeenCalledWith(null);
    expect(onNotice).toHaveBeenCalledWith(expect.stringContaining("Reading 1 page for new events."));
  });

  it("reads the pasted links, and a change of links starts a new request", async () => {
    const {wrapper} = createQueryHarness();
    const onError = vi.fn();
    const onNotice = vi.fn();
    const refresh = vi.mocked(refreshOrganizerEvents);
    refresh.mockClear();
    const {result} = renderHook(
      () => useOrganizerOverviewController("moonmoth", {onError, onNotice}), {wrapper});
    act(() => result.current.setEventLinks("https://moonmoth.example/a\nhttps://moonmoth.example/b https://moonmoth.example/a"));
    expect(result.current.eventLinksError).toBeNull();
    await act(async () => { await result.current.checkForEvents(); });
    expect(refresh.mock.calls[0][0].urls).toEqual(["https://moonmoth.example/a", "https://moonmoth.example/b"]);
    expect(onNotice).toHaveBeenCalledWith(expect.stringContaining("Reading 2 pages for new events."));

    act(() => result.current.setEventLinks("https://moonmoth.example/c"));
    await act(async () => { await result.current.checkForEvents(); });
    expect(refresh.mock.calls[1][0].urls).toEqual(["https://moonmoth.example/c"]);
    expect(refresh.mock.calls[1][0].requestId).not.toBe(refresh.mock.calls[0][0].requestId);
  });

  it("does not send links it cannot read, and says why", async () => {
    const {wrapper} = createQueryHarness();
    const onError = vi.fn();
    const refresh = vi.mocked(refreshOrganizerEvents);
    refresh.mockClear();
    const {result} = renderHook(
      () => useOrganizerOverviewController("moonmoth", {onError, onNotice: vi.fn()}), {wrapper});
    act(() => result.current.setEventLinks("moonmoth.example/events"));
    expect(result.current.eventLinksError).toBe("Each link must start with http:// or https://.");
    await act(async () => { await result.current.checkForEvents(); });
    expect(refresh).not.toHaveBeenCalled();
    expect(onError).toHaveBeenCalledWith("Each link must start with http:// or https://.");
  });

  it("parses pasted links the way the callable takes them", () => {
    expect(parseEventLinks("  ")).toEqual({urls: [], error: null});
    expect(parseEventLinks("http://a.example https://b.example").error).toBeNull();
    const tooMany = Array.from({length: maxEventLinks + 1}, (_, index) => `https://e${index}.example`).join("\n");
    expect(parseEventLinks(tooMany).error).toBe(`Paste at most ${maxEventLinks} links.`);
  });

  it("reports an organizer that is not there", async () => {
    const {wrapper} = createQueryHarness();
    const {result} = renderHook(
      () => useOrganizerOverviewController("missing", {onError: vi.fn(), onNotice: vi.fn()}), {wrapper});
    await waitFor(() => expect(result.current.loadState).toBe("error"));
    expect(result.current.loadError).toContain("not found");
  });
});

describe("organizer record labels", () => {
  it("says what the page, claim and terms are in words", () => {
    expect(organizerPageLabel("hiddenFromSearch")).toEqual(
      {text: "Published · hidden from search", tone: "warning"});
    expect(organizerClaimLabel({claimState: "claimed",
      claimedByName: "Meher"}).text).toBe("Claimed by Meher");
    expect(organizerSubtitle({cityLabel: "Mumbai",
      kindLabel: "Social nights"})).toBe("Mumbai · social nights");
    expect(termsLabel({source: "platform", rateBasisPoints: 500,
      capMinor: 1_000_000})).toBe("Platform: 5%, capped at ₹10,000 a month");
    expect(termsLabel({source: "unset", rateBasisPoints: null,
      capMinor: null})).toBe("Not set up yet");
    expect(salesOwnerShortName({uid: "r", name: "Riya Sharma"})).toBe("Riya");
    expect(salesOwnerShortName(null)).toBe("—");
    expect(upcomingLabel(0)).toBe("None");
    expect(upcomingLabel(3)).toBe("3 upcoming");
    expect(paymentsLabel({state: "connected", webhookVerified: true}).tone)
      .toBe("success");
    expect(paymentsLabel({state: "notConnected", webhookVerified: false}).text)
      .toBe("Payments not connected");
  });

  it("writes journey steps as sentences", () => {
    expect(journeyStepCopy({kind: "nominated", at: null,
      actorName: "Riya Sharma", detail: "https://luma.com/moonmoth"},
    "Moonmoth")).toEqual({title: "Riya Sharma nominated it",
      subtitle: "luma.com/moonmoth"});
    expect(journeyStepCopy({kind: "listingBuilt", at: null, actorName: null,
      detail: "3"}, "Moonmoth").subtitle).toBe("3 events found");
    expect(nextStepCopy("claim", "Riya")?.subtitle)
      .toBe("Send them the claim link, or Riya will on the follow-up");
    expect(nextStepCopy(null, null)).toBeNull();
  });

  it("says where an organizer came from and who earns credit", () => {
    const partner = {channel: "partner" as const, nominator: {uid: "n",
      name: "Neha Kulkarni", role: "partner" as const},
    firstPaidBookingAt: null};
    expect(cameFromLabel(partner)).toBe("Neha Kulkarni, partner");
    expect(creditToLabel(partner)).toBe("Neha Kulkarni, partner");
    const associate = {channel: "sales_associate" as const, nominator: {
      uid: "r", name: "Riya Sharma", role: "associate" as const},
    firstPaidBookingAt: null};
    expect(creditToLabel(associate)).toBe("No one");
    expect(cameFromLabel({channel: "imported", nominator: null,
      firstPaidBookingAt: null})).toBe(`${brand.name} found it`);
    expect(cameFromLabel(null)).toBe("Not recorded");
  });
});
