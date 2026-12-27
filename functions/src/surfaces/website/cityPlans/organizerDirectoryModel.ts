import type {OrganizerDirectoryDocument} from
  "../../../platform/generated/organizerDirectoryDocument";
import type {
  OrganizerPublicPageDocument,
} from "../../../platform/generated/organizerPublicPageDocument";
import type {CityMarket} from "./cityPlansModel";

/**
 * Assembles one city's organizer directory: every public organizer page in
 * it, cut down to what the claim search and the sitemap need. Pure. The pages
 * already passed every publication rule, so the directory adds none, and
 * Settings → Discovery does not apply: an organizer nobody browses to yet can
 * still find and claim its page.
 */
export type OrganizerDirectory = Omit<OrganizerDirectoryDocument, "builtAt">;
export type DirectoryOrganizer = OrganizerDirectory["organizers"][number];

/** The fields of an organizer page the directory reads. */
export type DirectoryPage = Pick<OrganizerPublicPageDocument,
  "organizerId" | "path" | "legacyPaths" | "identity" | "claim"> & {
    upcomingEvents: readonly {path: string}[];
    pastMoments: readonly {path: string}[];
    listing: Pick<OrganizerPublicPageDocument["listing"], "slug"> & {
      authority: Pick<OrganizerPublicPageDocument["listing"]["authority"],
        "ownershipState" | "indexStatus">;
    };
  };

export function buildOrganizerDirectory(
  market: CityMarket, pages: readonly DirectoryPage[]
): OrganizerDirectory {
  return {
    schemaVersion: 1,
    citySlug: market.slug,
    organizers: pages
      .filter((page) => page.identity.citySlug === market.slug)
      .map(directoryOrganizer)
      .sort((a, b) => a.organizerId < b.organizerId ? -1 :
        a.organizerId > b.organizerId ? 1 : 0),
  };
}

function directoryOrganizer(page: DirectoryPage): DirectoryOrganizer {
  const {identity} = page;
  const indexed = identity.indexing === "index, follow" &&
    ["indexReady", "indexed"].includes(page.listing.authority.indexStatus);
  return {
    organizerId: page.organizerId,
    slug: page.listing.slug,
    path: page.path,
    legacyPaths: [...page.legacyPaths],
    name: identity.name,
    category: identity.category,
    city: identity.city,
    region: identity.region,
    formats: [...identity.formats],
    claimStatus: claimStatus(page),
    indexed,
    eventPaths: indexed ? eventPaths(page) : [],
  };
}

/** An event id two listed events share has no page of its own to point at. */
function eventPaths(page: DirectoryPage): string[] {
  const paths = [...page.upcomingEvents, ...page.pastMoments]
    .map((event) => event.path);
  return paths.filter((path) =>
    paths.indexOf(path) === paths.lastIndexOf(path));
}

/**
 * Whether the page can still be claimed. A claim being checked comes first:
 * the person who asked may still prove it with a code.
 */
function claimStatus(page: DirectoryPage): DirectoryOrganizer["claimStatus"] {
  const {state, claimable} = page.claim;
  const {ownershipState} = page.listing.authority;
  if (state === "claimPending") return "inReview";
  if (state === "claimed" || state === "verified" ||
      ["claimed", "transferred", "userCreated"].includes(ownershipState)) {
    return "owned";
  }
  return claimable && ownershipState === "programmatic" ? "open" : "closed";
}
