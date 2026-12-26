import {useEffect, useMemo, useRef, useState} from "react";
import {trackCatchAcquisitionEvent} from "../../../shared/analytics/analytics";
import {usePublicHostListings} from "../../organizers/controllers/usePublicEventListingsController";
import type {DirectoryOrganizer} from "../../organizers/model/types";
import {emptyClaimRouteState, type ClaimRouteState} from "../model/claimRouting";

const noOrganizers: readonly DirectoryOrganizer[] = [];

/**
 * Finding the page to claim. A link from an organiser page arrives with the
 * listing chosen; otherwise the organiser searches for it. Claiming the chosen
 * listing is `useInstantClaimController`'s job.
 */
export function useClaimFlowController(routeState: ClaimRouteState = emptyClaimRouteState) {
  const {directory = noOrganizers} = usePublicHostListings();
  const previousDirectory = useRef(directory);
  const preselectedListing = routeState.listing;
  const claimStarted = useRef(false);
  const [listing, setListing] = useState<DirectoryOrganizer | null>(preselectedListing);
  const [query, setQueryState] = useState(preselectedListing?.name ?? "");

  const searchResults = useMemo(() => {
    const normalized = query.trim().toLowerCase();
    const claimable = directory.filter((item) => item.claimStatus === "open");
    if (normalized.length <= 1) return claimable.slice(0, 5);
    return claimable
      .filter((item) =>
        [
          item.name,
          item.category,
          item.city,
          item.region,
          ...item.formats,
        ].join(" ").toLowerCase().includes(normalized)
      )
      .slice(0, 8);
  }, [query, directory]);

  useEffect(() => {
    if (previousDirectory.current === directory) return;
    previousDirectory.current = directory;
    setListing(current => current ? directory.find(item => item.organizerId === current.organizerId &&
      canStillBeClaimed(item)) ?? null : null);
  }, [directory]);

  function markClaimStarted() {
    if (claimStarted.current) return;
    claimStarted.current = true;
    trackCatchAcquisitionEvent({name: "acquisition_start", form: "claim"});
  }

  function selectListing(nextListing: DirectoryOrganizer) {
    markClaimStarted();
    setListing(nextListing);
    setQueryState(nextListing.name);
  }

  function clearListing() {
    setListing(null);
  }

  function setQuery(nextQuery: string) {
    markClaimStarted();
    setQueryState(nextQuery);
  }

  return {
    activeRequestId: routeState.requestId,
    claimLookup: routeState.lookup,
    claimUrlState: routeState.urlState,
    clearListing,
    listing,
    listingFromLink: Boolean(preselectedListing),
    markClaimStarted,
    query,
    searchResults,
    selectListing,
    setQuery,
  };
}

/** A pending review doesn't stop the organiser proving it with a code. */
function canStillBeClaimed({claimStatus}: DirectoryOrganizer) {
  return claimStatus === "open" || claimStatus === "inReview";
}

export type ClaimFlowController = ReturnType<typeof useClaimFlowController>;
