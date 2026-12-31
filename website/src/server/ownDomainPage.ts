import "server-only";
import type {Metadata} from "next";
import {cache} from "react";
import {pageMetaForListing} from "../app/pageMeta";
import {organizerPageRecord, type OrganizerPageRecord} from "../features/organizers/model/organizerPage";
import {getHostListingRouteForPath} from "../features/organizers/model/routing";
import type {HostListing} from "../features/organizers/model/types";
import {organizerCanonicalUrl} from "../features/ownDomain/model/mainSite";
import {generatedPreviewCardFor, generatedPreviewCardImage} from "./generatedPreviewCards";
import {previewCardImage} from "./previewCards";
import {publicReader} from "./publicCatalog";
import {productionIndexing} from "./publicEnvironment";
import {findOrganizerPageByHostname, organizerPageListings} from "./repositories/publicPageRepository";
import {withinReadDeadline, type PublicReader} from "./repositories/publicReader";

/**
 * An organizer's page on their own web address. The edge Worker
 * (infra/custom-domain-worker) asks for `/site/<hostname>`. The hostname only
 * looks up a public record, so anyone may ask: it grants nothing, and the
 * request's own Host is never read.
 */
const sitePath = /^\/site\/([^/]+)\/?$/u;
/** The shape contracts/shared/custom_domain_common.schema.json servedHostname allows. */
const servedHostname = /^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.){2,}[a-z]{2,63}$/u;

export function isServedHostname(value: string): boolean {
  return value.length <= 253 && servedHostname.test(value) && !/(?:^|\.)xn--/u.test(value);
}

/** The hostname a `/site/` path names, null when it is not one we could serve, undefined for any other path. */
export function ownDomainHostname(pathname: string): string | null | undefined {
  const named = sitePath.exec(pathname)?.[1];
  return named === undefined ? undefined : isServedHostname(named) ? named : null;
}

export interface OwnDomainPage {
  page: OrganizerPageRecord;
  listing: HostListing;
  /** `https://<hostname>`, the address this page is served on. */
  origin: string;
  readAt: number;
}

export async function assembleOwnDomainPage(db: PublicReader, hostname: string, readAt: number): Promise<OwnDomainPage | null> {
  if (!isServedHostname(hostname)) return null;
  const found = await withinReadDeadline(findOrganizerPageByHostname(db, hostname));
  if (!found?.customDomain) return null;
  // The same rule that decides whether the page on the main site opens.
  const listing = getHostListingRouteForPath(found.path, organizerPageListings(found, readAt))?.listing;
  return listing ? {page: organizerPageRecord(found, readAt), listing, origin: found.customDomain.origin, readAt} : null;
}

/** One read per render; nothing is remembered between requests, so a suspension shows at the next read. */
export const readOwnDomainPage = cache(async (hostname: string) =>
  isServedHostname(hostname) ? assembleOwnDomainPage(await publicReader(), hostname, Date.now()) : null);

export function ownDomainMetadata({listing, origin}: OwnDomainPage): Metadata {
  const meta = pageMetaForListing(listing);
  const url = organizerCanonicalUrl(listing.path, origin);
  const card = generatedPreviewCardFor({listingRoute: {listing, isLegacyPath: false}, event: null});
  const image = card ? generatedPreviewCardImage(card) : previewCardImage("default");
  return {title: meta.title, description: meta.description, alternates: {canonical: url},
    // The site's web app manifest belongs to the main site and cannot load from another address.
    manifest: null,
    robots: productionIndexing() ? meta.robots ?? "index, follow" : "noindex, follow",
    openGraph: {title: meta.title, description: meta.description, url, type: "website", images: [image]},
    twitter: {card: "summary_large_image", title: meta.title, description: meta.twitterDescription, images: [image]}};
}
