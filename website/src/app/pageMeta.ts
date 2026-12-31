import type {HostListing} from "../features/organizers/model/types";
import type {EventDetailRecord} from "../features/events/model/eventDetailModel";
import metaContent from "../content/meta.json";
import {interpolateContent} from "../content/interpolate";
import {validatedWebsiteMeta} from "../content/metaContract";
import type {PublishedLegalPageKey} from "../content/types";
import {websiteCities} from "../content/markets";
import type {MarketCity} from "../content/markets/types";
import {explorePageCopy} from "../content/explorePage";
import type {PlaybookPageDocument} from "../content/playbook/playbookContract";

export type PageKey =
  | "sales_demo"
  | "home"
  | "visitor_discovery"
  | "cities"
  | "host"
  | "weddings"
  | "organizers"
  | "listing"
  | "event_detail"
  | "event_runtime"
  | "event_assistance"
  | "event_offer"
  | "event_booking"
  | "event_rehearsal"
  | "event_judging"
  | "event_screen"
  | "event_invite"
  | "household_rsvp"
  | "programme_link"
  | "account"
  | "host_home"
  | "host_billing"
  | "host_agents"
  | "host_drafts"
  | "event_review"
  | "agent_connect"
  | "walkthrough_manage"
  | "app_memberships"
  | "membership_checkout"
  | "link_unavailable"
  | "public_form"
  | "claim"
  | "listing_requests"
  | "privacy"
  | "terms"
  | "help"
  | "account_deletion"
  | "refunds"
  | "contact"
  | "not_found"
  | "playbook"
  | "discovery";

export interface PageMeta {
  title: string;
  description: string;
  canonicalPath: string;
  twitterDescription: string;
  robots?: string;
}

const websiteMeta = validatedWebsiteMeta(metaContent);

export function isLegalPageKey(page: PageKey): page is PublishedLegalPageKey {
  return page === "privacy" || page === "terms" || page === "help" || page === "account_deletion" ||
    page === "refunds" || page === "contact";
}

export const pageMeta: Record<Exclude<PageKey, "listing" | "event_detail" | "playbook" | "discovery">, PageMeta> =
  websiteMeta.routes;

/**
 * A playbook page's metadata, from the meta block in its own content file.
 * `noindex` is the owner's approval flag: until a page's PR sets it false,
 * the page is noindex and stays out of the sitemap.
 */
export function pageMetaForPlaybook(page: PlaybookPageDocument, canonicalPath: string): PageMeta {
  return {
    title: page.meta.title,
    description: page.meta.description,
    twitterDescription: page.meta.socialDescription ?? page.meta.description,
    canonicalPath,
    ...(page.meta.noindex ? {robots: "noindex, follow"} : {}),
  };
}

/** The listing request form and its two draft policies share one page key, each with its own metadata. */
export function pageMetaForListingRequestsPath(pathname: string): PageMeta | null {
  const path = pathname.replace(/\/+$/, "") + "/";
  return path === "/listings/policy/" ? websiteMeta.routes.listing_policy :
    path === "/listings/notice-and-takedown/" ? websiteMeta.routes.takedown_policy : null;
}

/** The weddings pages under the landing share its page key, each with its own metadata. */
export function pageMetaForWeddingsPath(pathname: string): PageMeta | null {
  const path = pathname.replace(/\/+$/, "") + "/";
  const {weddings_apply, weddings_guests, weddings_transport, weddings_on_the_day, weddings_privacy, weddings_sample} = websiteMeta.routes;
  return [weddings_apply, weddings_guests, weddings_transport, weddings_on_the_day, weddings_privacy, weddings_sample]
    .find((meta) => meta.canonicalPath === path) ?? null;
}

export function pageMetaForListing(listing: HostListing): PageMeta {
  return {
    title: interpolateContent(websiteMeta.listing.titleTemplate, {
      name: listing.name,
      city: listing.city,
    }),
    description: listing.description,
    canonicalPath: listing.path,
    twitterDescription: listing.sourceSummary,
    robots: listing.indexing,
  };
}

export function pageMetaForEvent(event: EventDetailRecord): PageMeta {
  const description = event.summary || event.listing.description;
  return {
    title: interpolateContent(websiteMeta.event.titleTemplate, {
      title: event.title,
      city: event.city,
    }),
    description,
    canonicalPath: event.path,
    twitterDescription: event.supply === "external"
      ? interpolateContent(websiteMeta.event.externalTwitterTemplate, {
        title: event.title,
        source: event.sourceLabel,
      })
      : interpolateContent(websiteMeta.event.catchTwitterTemplate, {
        title: event.title,
        organizer: event.listing.name,
      }),
    robots: event.listing.indexing,
  };
}

/** The market city a city page path names, such as /mumbai/. */
export function cityForPath(pathname: string): MarketCity | null {
  const slug = /^\/([a-z0-9-]+)\/?$/u.exec(pathname)?.[1];
  return websiteCities.find((city) => city.slug === slug) ?? null;
}

/**
 * A city page is Explore's city state at its own URL. A city that has not
 * opened stays out of search until CAT-181 decides on discovery indexing.
 */
export function pageMetaForCity(city: MarketCity): PageMeta {
  const fill = (template: string) => interpolateContent(template, {city: city.label});
  return {
    title: fill(explorePageCopy.meta.title),
    description: fill(explorePageCopy.meta.description),
    twitterDescription: fill(explorePageCopy.meta.twitterDescription),
    canonicalPath: `/${city.slug}/`,
    ...(city.status === "live" ? {} : {robots: "noindex, follow"}),
  };
}
