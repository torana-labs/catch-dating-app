import type {HostListing} from "./types";
import {organizerPolicyForListing} from "./organizerPolicy";

export function isPubliclyReadableListing(listing: HostListing) {
  return organizerPolicyForListing(listing).isPubliclyReadable;
}

export function isPublicApiEnabled(listing: HostListing) {
  return listing.publicApi.state === "enabled";
}
