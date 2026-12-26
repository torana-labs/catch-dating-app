import {brand} from "./brand.ts";

export const organizerListingCopy = {
  badges: {
    crawledUnclaimed: {compact: "Unclaimed", label: "Unclaimed listing"},
    sourceBacked: {compact: "Source-backed", label: "Source-backed listing"},
    claimPending: {compact: "In review", label: "Claim under review"},
    claimedUnverified: {compact: "Claimed", label: "Claimed"},
    firstParty: {compact: brand.name, label: `${brand.name} organizer`},
    ownerVerified: {compact: "Verified", label: "Owner verified"},
    suppressed: {compact: "Unavailable", label: "Listing unavailable"},
    unknown: {compact: "Unknown", label: "Status unavailable"},
  },
  claims: {
    runtimeUnavailable: "Claim submission needs the website Firebase/App Check config.",
  },
  detail: {
    aboutTitle: (name: string) => `About ${name}`,
    /** Public summary for a listing whose owner has not written one. */
    sourcedSummary: (name: string, category: string, city: string) => {
      const kind = category.charAt(0).toLowerCase() + category.slice(1);
      // Some labels name one ("Supper club") and some the kind ("Run clubs").
      return `${name} is listed under ${kind} in ${city}. This profile is built from public sources and hasn’t been confirmed by the organizer yet.`;
    },
    shareAction: "Share",
  },
} as const;
