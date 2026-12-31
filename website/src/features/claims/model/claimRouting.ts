import type {DirectoryOrganizer} from "../../organizers/model/types";

export type ClaimRouteLocation = Pick<Location, "pathname" | "search">;
export type ClaimUrlState =
  | "alreadyClaimed"
  | "claimUnavailable"
  | "pendingClaim"
  | "notFound"
  | null;

export interface ClaimRouteState {
  continuationId?: string;
  lookup: string | null;
  listing: DirectoryOrganizer | null;
  requestId: string | null;
  urlState: ClaimUrlState;
}

export const emptyClaimRouteState: ClaimRouteState = {
  lookup: null,
  listing: null,
  requestId: null,
  urlState: null,
};

export function claimRouteStateForLocation(
  location: ClaimRouteLocation,
  organizers: readonly DirectoryOrganizer[],
  routeListing: string | null | undefined = null
): ClaimRouteState {
  const lookup = getClaimListingLookupFromLocation(location, routeListing);
  const listing = getClaimListingForLookup(lookup, organizers);
  const requestId = getClaimRequestIdFromLocation(location);
  const continuationId = new URLSearchParams(location.search).get("continuation");
  return {
    ...(continuationId ? {continuationId} : {}),
    lookup,
    listing,
    requestId,
    urlState: claimUrlStateForListing(listing, lookup),
  };
}

/** The organizer a claim link names by its id, slug or page address. */
function getClaimListingForLookup(lookup: string | null, organizers: readonly DirectoryOrganizer[]) {
  if (!lookup) return null;
  return organizers.find((organizer) =>
    organizer.organizerId === lookup ||
    organizer.slug === lookup ||
    organizer.path === lookup ||
    organizer.legacyPaths.includes(lookup)
  ) ?? null;
}

export function getClaimListingLookupFromLocation(
  location: ClaimRouteLocation,
  routeListing: string | null | undefined = null
) {
  const params = new URLSearchParams(location.search);
  const idOrSlug = params.get("listing") ?? params.get("organizerId");
  const pathParts = location.pathname.split("/").filter(Boolean);
  const pathSlug = normalizedLookup(routeListing) ??
    (pathParts[0] === "claim" ? normalizedLookup(pathParts[1]) : null);
  return normalizedLookup(idOrSlug) ?? pathSlug;
}

export function getClaimRequestIdFromLocation(location: ClaimRouteLocation) {
  const params = new URLSearchParams(location.search);
  return normalizedLookup(params.get("requestId") ?? params.get("claimRequestId"));
}

/** What a page's claim status, decided on the server, means for a link to it. */
const urlStates: Record<DirectoryOrganizer["claimStatus"], ClaimUrlState> = {
  open: null,
  inReview: "pendingClaim",
  owned: "alreadyClaimed",
  closed: "claimUnavailable",
};

function claimUrlStateForListing(
  listing: DirectoryOrganizer | null,
  lookup: string | null
): ClaimUrlState {
  if (listing) return urlStates[listing.claimStatus];
  return lookup ? "notFound" : null;
}

function normalizedLookup(value: string | null | undefined) {
  const normalized = value?.trim();
  return normalized ? normalized : null;
}
