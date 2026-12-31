import {websiteCities} from "@content/markets";
import {foundingCitiesFrom, type FoundingPlaces} from "../../features/marketing/model/foundingPlaces";

/** A public counter as publicFoundingHostOffers holds it. */
export const foundingCounter = (slug: string, placesLeft: number, cap = 50, patch: Record<string, unknown> = {}) => ({
  schemaVersion: 1, marketId: websiteCities.find((city) => city.slug === slug)!.id, citySlug: slug,
  status: placesLeft > 0 ? "open" : "soldOut", cap, placesLeft, trialDays: 90, endsAtMillis: null, updatedAtMillis: 1, ...patch,
});

/** Every founding city part way through: most open, one with a single place, one full. */
export const foundingPlacesFixture: FoundingPlaces = {
  guess: "mumbai",
  cities: foundingCitiesFrom([
    foundingCounter("mumbai", 38), foundingCounter("delhi-ncr", 44), foundingCounter("bengaluru", 19, 25), foundingCounter("hyderabad", 25, 25),
    foundingCounter("chennai", 25, 25), foundingCounter("kolkata", 25, 25), foundingCounter("pune", 1, 25), foundingCounter("ahmedabad", 22, 25),
    foundingCounter("goa", 0, 10), foundingCounter("indore", 7, 10),
  ], 1),
};
