import {act, cleanup, renderHook, waitFor} from "@testing-library/react";
import {afterEach, beforeEach, describe, expect, it, vi} from "vitest";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import type {FoundingOffer, FoundingOffers} from "../api/foundingPlacesRepository";
import {endOfDayMillis, useFoundingPlacesController} from "./useFoundingPlacesController";

const repository = vi.hoisted(() => ({
  loadFoundingOffers: vi.fn(),
  replaceFoundingOffer: vi.fn(),
}));
vi.mock("../api/foundingPlacesRepository", () => repository);

const mumbai: FoundingOffer = {marketId: "in-mh-mumbai", citySlug: "mumbai",
  revision: 4, status: "open", cap: 50, takenCount: 12, placesLeft: 38,
  trialDays: 90, endsAtMillis: null, openedAtMillis: 1, lastPlaceAtMillis: null,
  reason: "Owner decision", updatedByUid: "owner", updatedAtMillis: 1};
const indore: FoundingOffer = {...mumbai, marketId: "in-mp-indore",
  citySlug: "indore", revision: 2};
const offers = (...list: FoundingOffer[]): FoundingOffers =>
  ({offers: list, defaultCap: 50, trialDays: 90});
const refusal = (code: string, message: string) =>
  Object.assign(new Error(message), {code: `functions/${code}`});

async function ready(canManage = true) {
  const onNotice = vi.fn();
  const hook = renderHook(() => useFoundingPlacesController({canManage, onNotice}),
    {wrapper: createQueryHarness().wrapper});
  if (canManage) await waitFor(() => expect(hook.result.current.loadState).toBe("ready"));
  return {...hook, onNotice};
}

describe("useFoundingPlacesController", () => {
  afterEach(cleanup);
  beforeEach(() => {
    Object.values(repository).forEach((mock) => mock.mockReset());
    repository.loadFoundingOffers.mockResolvedValue(offers(mumbai, indore));
    repository.replaceFoundingOffer.mockResolvedValue(offers(mumbai));
  });

  it("sorts open cities by name and offers only the others to open", async () => {
    const {result} = await ready();
    expect(result.current.offers.map((offer) => offer.marketId))
      .toEqual(["in-mp-indore", "in-mh-mumbai"]);
    expect(result.current.unopenedCities).toContain("in-mh-pune");
    expect(result.current.unopenedCities).not.toContain("in-mh-mumbai");
  });

  it("opens a city against revision 0", async () => {
    const {result, onNotice} = await ready();
    act(() => result.current.startOpen());
    expect(result.current.editor?.draft.places).toBe("50");
    act(() => result.current.setDraft({marketId: "in-mh-pune", places: "20",
      endDate: "2027-01-31", reason: "  Opening Pune  "}));
    await act(async () => { await result.current.save(); });
    expect(repository.replaceFoundingOffer.mock.calls[0]![0]).toEqual({
      marketId: "in-mh-pune", expectedRevision: 0, cap: 20,
      endsAtMillis: Date.parse("2027-01-31T23:59:59.999+05:30"),
      reason: "Opening Pune"});
    expect(result.current.editor).toBeNull();
    expect(onNotice).toHaveBeenCalledWith("Founding places in Pune saved.");
    await waitFor(() => expect(repository.loadFoundingOffers).toHaveBeenCalledTimes(2));
  });

  it("changes a city against the revision read and keeps an untouched end date exact", async () => {
    const endsAtMillis = Date.parse("2027-01-31T10:00:00+05:30");
    repository.loadFoundingOffers.mockResolvedValue(offers({...mumbai, endsAtMillis}));
    const {result} = await ready();
    act(() => result.current.startChange(result.current.offers[0]!));
    expect(result.current.editor?.draft.endDate).toBe("2027-01-31");
    act(() => result.current.setDraft({places: "60", reason: "More room"}));
    await act(async () => { await result.current.save(); });
    expect(repository.replaceFoundingOffer.mock.calls[0]![0]).toEqual({
      marketId: "in-mh-mumbai", expectedRevision: 4, cap: 60, endsAtMillis,
      reason: "More room"});
  });

  it("refuses fewer places than are taken, a bad number and a short reason before calling", async () => {
    const {result} = await ready();
    act(() => result.current.startChange(mumbai));
    act(() => result.current.setDraft({places: "11", reason: "Fewer"}));
    await act(async () => { await result.current.save(); });
    expect(result.current.editor?.problems.places)
      .toBe("12 places are already taken, so this can't be lower.");
    for (const places of ["0", "1001", "20.5", ""]) {
      act(() => result.current.setDraft({places, reason: "no"}));
      await act(async () => { await result.current.save(); });
      expect(result.current.editor?.problems).toEqual({
        places: "Enter a whole number from 1 to 1000.",
        reason: "Give a reason of 3 to 500 characters."});
    }
    expect(repository.replaceFoundingOffer).not.toHaveBeenCalled();
  });

  it("shows the server's message and starts again from the latest after someone else's change", async () => {
    repository.loadFoundingOffers.mockResolvedValueOnce(offers(mumbai))
      .mockResolvedValue(offers({...mumbai, revision: 5, cap: 80}));
    repository.replaceFoundingOffer.mockRejectedValueOnce(refusal("aborted",
      "This city's founding offer changed. Review it again."))
      .mockResolvedValue(offers(mumbai));
    const {result} = await ready();
    act(() => result.current.startChange(mumbai));
    act(() => result.current.setDraft({places: "60", reason: "More room"}));
    await act(async () => { await result.current.save(); });
    expect(result.current.editor).toMatchObject({
      saveError: "This city's founding offer changed. Review it again.",
      offer: {revision: 5}, draft: {places: "80", reason: "More room"}});
    act(() => result.current.setDraft({places: "90"}));
    await act(async () => { await result.current.save(); });
    expect(repository.replaceFoundingOffer.mock.calls[1]![0])
      .toMatchObject({expectedRevision: 5, cap: 90});
  });

  it("keeps the draft when the outcome is unknown", async () => {
    repository.replaceFoundingOffer.mockRejectedValue(refusal("internal", "internal"));
    const {result} = await ready();
    act(() => result.current.startChange(mumbai));
    act(() => result.current.setDraft({places: "60", reason: "More room"}));
    await act(async () => { await result.current.save(); });
    expect(result.current.editor?.saveError).toContain("did not confirm the change");
    expect(result.current.editor?.draft.places).toBe("60");
  });

  it("does not load for anyone but the Admin Owner", async () => {
    await ready(false);
    expect(repository.loadFoundingOffers).not.toHaveBeenCalled();
  });

  it("ends a day in the city's time zone, across clock changes", () => {
    expect(endOfDayMillis("2027-01-31", "Asia/Kathmandu"))
      .toBe(Date.parse("2027-01-31T23:59:59.999+05:45"));
    expect(endOfDayMillis("2027-03-14", "America/New_York"))
      .toBe(Date.parse("2027-03-14T23:59:59.999-04:00"));
    expect(endOfDayMillis("2027-03-13", "America/New_York"))
      .toBe(Date.parse("2027-03-13T23:59:59.999-05:00"));
    expect(endOfDayMillis("not-a-date", "Asia/Kolkata")).toBeNaN();
  });
});
