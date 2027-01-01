import {websiteCities} from "@content/markets";
import type {MarketCity} from "@content/markets/types";

/** One city's founding-host places, from its public counter. */
export interface FoundingCity {
  readonly slug: string;
  readonly label: string;
  readonly cap: number;
  readonly placesLeft: number;
  /** Free days a founding host gets in this city. */
  readonly trialDays: number;
  /** Places are left and the deadline, if any, has not passed. */
  readonly open: boolean;
}

/** What a host page is given: every city with a counter, in catalog order, and the visitor's city as the network suggests it. */
export interface FoundingPlaces {
  readonly cities: readonly FoundingCity[];
  readonly guess: string | null;
}

export const noFoundingPlaces: FoundingPlaces = {cities: [], guess: null};

const wholeNumber = (value: unknown): value is number => Number.isSafeInteger(value) && (value as number) >= 0;

function foundingCity(value: unknown, cities: readonly MarketCity[], now: number): (FoundingCity & {marketId: string}) | null {
  if (value === null || typeof value !== "object") return null;
  const {marketId, status, cap, placesLeft, trialDays, endsAtMillis = null} = value as Record<string, unknown>;
  const city = cities.find((item) => item.id === marketId);
  // A place is only worth offering where a host can sign up.
  if (!city?.hostCreatable || !wholeNumber(cap) || !wholeNumber(placesLeft) || !wholeNumber(trialDays) || cap === 0) return null;
  // The counter's status is worked out when it is written, so a passed deadline is checked here too.
  const inTime = endsAtMillis === null || (typeof endsAtMillis === "number" && endsAtMillis > now);
  // A closed offer is over; only an open or a sold-out city is worth listing.
  if (!inTime || (status !== "open" && status !== "soldOut")) return null;
  return {marketId: city.id, slug: city.slug, label: city.label, cap, placesLeft, trialDays, open: status === "open" && placesLeft > 0};
}

/** The public counters (publicFoundingHostOffers) as listed cities, in catalog order; anything malformed is left out. */
export function foundingCitiesFrom(counters: readonly unknown[], now: number, cities: readonly MarketCity[] = websiteCities): FoundingCity[] {
  const found = counters.flatMap((counter) => foundingCity(counter, cities, now) ?? []);
  return cities.flatMap((city) => {
    const match = found.find((item) => item.marketId === city.id);
    if (!match) return [];
    const {marketId: _marketId, ...places} = match;
    return [places];
  });
}

/**
 * The city the strip names: the wanted city while it has places, else the
 * first city that has. Null when no city has any, and the strip stays away.
 */
export function shownFoundingCity(cities: readonly FoundingCity[], wanted: string | null): FoundingCity | null {
  const open = cities.filter((city) => city.open);
  return open.find((city) => city.slug === wanted) ?? open[0] ?? null;
}
