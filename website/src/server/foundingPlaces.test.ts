// @vitest-environment node
import {describe, expect, it, vi} from "vitest";
vi.mock("server-only", () => ({}));
import {websiteCities} from "../content/markets";
import {isCachedPublicPage} from "../app/next/publicPageCache";
import {FOUNDING_PLACES_DEADLINE_MS, foundingPlacesFor, readFoundingCounters} from "./foundingPlaces";
import type {PublicReader} from "./repositories/publicReader";

const foundingCounter = (slug: string, placesLeft: number, cap = 50) => ({schemaVersion: 1, citySlug: slug, status: "open", cap, placesLeft,
  marketId: websiteCities.find((city) => city.slug === slug)!.id, trialDays: 90, endsAtMillis: null, updatedAtMillis: 1});
const pune = websiteCities.find((city) => city.slug === "pune")!;
const nearPune = new Headers({"cf-ipcountry": "IN", "cf-iplatitude": String(pune.latitude), "cf-iplongitude": String(pune.longitude)});

describe("founding places for a host page", () => {
  it("reads the public counters once, bounded", async () => {
    const get = vi.fn(async () => ({size: 1, docs: [{id: "in-mh-pune", data: () => foundingCounter("pune", 4, 25)}]}));
    const limit = vi.fn(() => ({get}));
    const collection = vi.fn(() => ({limit}));
    expect(await readFoundingCounters({collection} as unknown as PublicReader)).toEqual([foundingCounter("pune", 4, 25)]);
    expect(collection).toHaveBeenCalledWith("publicFoundingHostOffers");
    expect(limit).toHaveBeenCalledWith(100);
    expect(get).toHaveBeenCalledOnce();
  });

  it("gives every city's places and the city the network suggests", async () => {
    const places = await foundingPlacesFor(nearPune, async () => [foundingCounter("mumbai", 50), foundingCounter("pune", 4, 25)], 1);
    expect(places.guess).toBe("pune");
    expect(places.cities.map((city) => [city.slug, city.placesLeft])).toEqual([["mumbai", 50], ["pune", 4]]);
  });

  it("makes no offer, and never fails the page, when the counters can't be read in time", async () => {
    expect(await foundingPlacesFor(nearPune, async () => {throw new Error("down");}, 1)).toEqual({cities: [], guess: null});
    vi.useFakeTimers();
    try {
      const slow = foundingPlacesFor(nearPune, () => new Promise(() => undefined), 1);
      await vi.advanceTimersByTimeAsync(FOUNDING_PLACES_DEADLINE_MS);
      expect(await slow).toEqual({cities: [], guess: null});
    } finally {vi.useRealTimers();}
  });

  it("is drawn only on pages no cache keeps, because it depends on where the visitor is", () => {
    expect(isCachedPublicPage("host")).toBe(false);
    expect(isCachedPublicPage("playbook")).toBe(false);
  });
});
