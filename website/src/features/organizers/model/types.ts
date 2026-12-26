import type {WebsiteHostListingProjection} from "../../../../../functions/src/shared/generated/websiteHostListingProjection";
/** One public event page's read model (eventPublicPage/{eventId}); the event page renders it (CAT-252). */
export type {EventPublicPageDocument} from "../../../../../functions/src/shared/generated/eventPublicPageDocument";

export type {OrganizerPublicPageDocument} from "../../../../../functions/src/shared/generated/organizerPublicPageDocument";

/** One city's public organizers in brief (organizerDirectory/{citySlug}), for the claim search and the sitemap. */
type DirectoryEntry = import("../../../../../functions/src/shared/generated/organizerDirectoryDocument").OrganizerDirectoryDocument["organizers"][number];
/** An organizer as the claim search lists it. */
export type DirectoryOrganizer = Omit<DirectoryEntry, "eventPaths" | "indexed">;

export type HostListing = WebsiteHostListingProjection;
export type HostListingReview = HostListing["reviews"][number];
export type HostListingCatchEvent = NonNullable<HostListing["catchEvents"]>[number];
export type HostListingExternalEvent = NonNullable<HostListing["externalEvents"]>[number];

export interface HostListingRoute {
  listing: HostListing;
  isLegacyPath: boolean;
}
