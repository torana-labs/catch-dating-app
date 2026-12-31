import {describe, expect, it} from "vitest";
import {websiteCities} from "@content/markets";
import {foundingCounter} from "../../../stories/fixtures/foundingPlaces";
import {foundingCitiesFrom, shownFoundingCity} from "./foundingPlaces";

const now = Date.UTC(2026, 11, 31);
const labelOf = (slug: string) => websiteCities.find((city) => city.slug === slug)!.label;

describe("foundingCitiesFrom", () => {
  it("lists each city's counter in catalog order, with its own free days", () => {
    const cities = foundingCitiesFrom([foundingCounter("goa", 4, 10, {trialDays: 60}), foundingCounter("mumbai", 38)], now);
    expect(cities).toEqual([
      {slug: "mumbai", label: labelOf("mumbai"), cap: 50, placesLeft: 38, trialDays: 90, open: true},
      {slug: "goa", label: labelOf("goa"), cap: 10, placesLeft: 4, trialDays: 60, open: true},
    ]);
  });

  it("keeps a full city, and drops one that is closed, past its deadline, unlisted or malformed", () => {
    expect(foundingCitiesFrom([foundingCounter("goa", 0, 10)], now)).toEqual([expect.objectContaining({slug: "goa", open: false})]);
    expect(foundingCitiesFrom([foundingCounter("goa", 4, 10, {status: "closed"})], now)).toEqual([]);
    // The counter still says open: it is only rewritten when a place is taken.
    expect(foundingCitiesFrom([foundingCounter("goa", 4, 10, {endsAtMillis: now})], now)).toEqual([]);
    expect(foundingCitiesFrom([foundingCounter("goa", 4, 10, {endsAtMillis: now + 1})], now)).toHaveLength(1);
    expect(foundingCitiesFrom([foundingCounter("goa", 4, 10, {marketId: "xx-nowhere"}), foundingCounter("goa", 4, 10, {placesLeft: "4"}),
      null, "goa"], now)).toEqual([]);
  });

  it("offers no place in a city where hosts can't sign up", () => {
    const closed = websiteCities.map((city) => ({...city, hostCreatable: false}));
    expect(foundingCitiesFrom([foundingCounter("goa", 4, 10)], now, closed)).toEqual([]);
  });
});

describe("shownFoundingCity", () => {
  const cities = foundingCitiesFrom([foundingCounter("mumbai", 38), foundingCounter("goa", 0, 10), foundingCounter("pune", 3, 25)], now);
  it("names the wanted city while it has places, else the first that has", () => {
    expect(shownFoundingCity(cities, "pune")?.slug).toBe("pune");
    expect(shownFoundingCity(cities, "goa")?.slug).toBe("mumbai");
    expect(shownFoundingCity(cities, null)?.slug).toBe("mumbai");
  });
  it("names none once every place is taken", () => {
    expect(shownFoundingCity(cities.filter((city) => city.slug === "goa"), "goa")).toBeNull();
    expect(shownFoundingCity([], "mumbai")).toBeNull();
  });
});
