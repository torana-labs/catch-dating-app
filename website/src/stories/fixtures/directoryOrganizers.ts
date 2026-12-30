import type {DirectoryOrganizer, HostListing} from "../../features/organizers/model/types";

/** A demo listing as the claim search lists it. The real entry is built by functions/src/surfaces/website/cityPlans. */
export function directoryOrganizerOf(
  listing: HostListing, claimStatus: DirectoryOrganizer["claimStatus"] = "open"
): DirectoryOrganizer {
  return {
    organizerId: listing.id, slug: listing.slug, path: listing.path, legacyPaths: listing.legacyPaths ?? [],
    name: listing.name, category: listing.category, city: listing.city, region: listing.region,
    formats: listing.formats, claimStatus,
  };
}
