import {generatedHostCities, generatedWebsiteCities, generatedWebsiteCountries} from "./generated/catalog";
import {inMarket} from "./in";
import type {HostCity, MarketCity} from "./types";
import type {CatchPhoneCountryCode} from "@catch/web-ui/phone";

export const activeMarket = inMarket;

/**
 * The country a phone number typed without a dialling code is read in, for
 * the one mobile number check (@catch/web-ui/phone). phoneCountry.test.ts
 * holds it to a country the check knows.
 */
export const activePhoneCountry = activeMarket.countryCode as CatchPhoneCountryCode;

/** Every city the website lists, in every country, in catalog order. */
export const websiteCities: readonly MarketCity[] = generatedWebsiteCities;

/** Every city a host can set up in, by name, whether or not guests can find it yet. */
export const hostCities: readonly HostCity[] = generatedHostCities;

/** The countries in the market catalog, in catalog order. */
export const websiteCountries = generatedWebsiteCountries;

/** A country's name from its ISO code, or the code itself. */
export function countryName(isoCode: string): string {
  return websiteCountries.find((country) => country.isoCode === isoCode)?.name ?? isoCode;
}

export const activeEventLiveCities = activeMarket.cities.filter(
  (city) => city.status === "live"
);

export const activeFeaturedCity = activeMarket.cities.find(
  (city) => city.id === activeMarket.featuredCityId
)!;
