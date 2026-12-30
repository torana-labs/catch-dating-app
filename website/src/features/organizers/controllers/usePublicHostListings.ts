import {createContext, useContext} from "react";
import type {OrganizerPageRecord} from "../model/organizerPage";
import {hostListings} from "../model/data";
import type {DirectoryOrganizer, HostListing} from "../model/types";

/** The published records the current page was drawn from, as its provider last read them. */
export const publicEventListingsContext = createContext<{listings: readonly HostListing[]; readAt?: number;
  organizerPage?: OrganizerPageRecord | null; directory?: readonly DirectoryOrganizer[]}>({
  listings: hostListings as readonly HostListing[],
});

export function usePublicHostListings() {
  return useContext(publicEventListingsContext);
}
