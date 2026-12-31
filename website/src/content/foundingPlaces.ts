import {brand} from "./brand.ts";

/**
 * Words for the live founding-host places: the strip above a host page's
 * header, and every city's places on /pricing/. The numbers and the free days
 * come from the public counters at render time; none is ever written here.
 */
export const foundingPlacesCopy = {
  strip: {
    label: "Founding host places",
    lead: "Founding hosts in",
    body: `get {days}\u00a0days without ${brand.name} fees instead of {trialDays}.`,
    bodyAlone: `get {days}\u00a0days without ${brand.name} fees.`,
    left: "{count} of {cap} places left",
    change: "change city",
    cities: "Founding places by city",
    close: "Close",
    action: "Claim a place",
  },
  city: {
    open: "{count} places open",
    openOne: "1 place open",
    full: "All taken",
  },
  table: {
    label: "Founding places by city",
    city: "City",
    places: "Places open",
    placesOf: "{count} of {cap}",
    days: "Free days",
  },
} as const;
