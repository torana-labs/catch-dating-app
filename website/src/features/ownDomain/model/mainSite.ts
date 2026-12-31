import {brand} from "@catch/brand";

/**
 * A link as it must read on an organizer's own address, where only their one
 * page exists: our own paths open on the main site, and an address that is
 * already whole stays exactly as written.
 */
export function mainSiteHref(href: string): string {
  return /^[a-z][a-z0-9+.-]*:/iu.test(href) ? href : new URL(href, `${brand.web.origin}/`).href;
}

export const onMainSite = <T extends {href: string}>(link: T): T => ({...link, href: mainSiteHref(link.href)});

/** The address search engines should keep for an organizer page: the organizer's own while it is live. */
export function organizerCanonicalUrl(path: string, ownOrigin?: string | null): string {
  return ownOrigin ? `${ownOrigin}/` : `${brand.web.origin}${path}`;
}
