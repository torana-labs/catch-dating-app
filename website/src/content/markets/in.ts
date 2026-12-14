import {generatedWebsiteCities, generatedWebsiteCountries} from "./generated/catalog.ts";
import type {MarketPack} from "./types";
import {brand} from "../brand.ts";

const india = generatedWebsiteCountries.find((country) => country.isoCode === "IN")!;

export const inMarket = {
  id: "in",
  countryCode: india.isoCode,
  dialCode: india.dialCode,
  appStoreCountryCodes: india.appStoreCountryCodes,
  locale: india.locale,
  currencyCode: india.currencyCode,
  currencySymbol: india.currencySymbol,
  // Cities and country facts come from contracts/catalogs/markets.json via
  // the generated catalog; edit the catalog, never this list.
  cities: generatedWebsiteCities.filter((city) => city.countryIsoCode === india.isoCode),
  featuredCityId: india.defaultMarketId,
  otherCityOptionLabel: "Other",
  heroEyebrowTemplate: "LIVE IN {cities}",
  heroTicketLabelTemplate: "THIS WEEK IN {city}",
  downloadBodyTemplate:
    "Download the app to see this week's events in {cities}. More cities soon.",
  comparisonColumns: [
    brand.name,
    "Luma",
    "Eventbrite",
    "District",
    "BookMyShow",
    "Instagram + WhatsApp",
    "Forms + sheets",
  ],
  exampleEvent: {
    name: "Sunday Table Club",
    venue: "Lantern Lane Cafe",
    cityId: india.defaultMarketId,
    timezone: "Asia/Kolkata",
    currencyCode: "INR",
  },
} satisfies MarketPack;
