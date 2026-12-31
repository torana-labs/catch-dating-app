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
} as const;
