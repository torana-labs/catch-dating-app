import {
  validateCityPlansDocument,
  validateEventPublicPageDocument,
  validateOrganizerDirectoryDocument,
  validateOrganizerPublicPageDocument,
} from "../../../../tool/contracts/generated/schema_contract_validators.mjs";
import type {CityPlansDocument} from "../../../../functions/src/platform/generated/cityPlansDocument";
import type {EventPublicPageDocument} from "../../../../functions/src/platform/generated/eventPublicPageDocument";
import type {OrganizerDirectoryDocument} from "../../../../functions/src/platform/generated/organizerDirectoryDocument";
import type {OrganizerPublicPageDocument} from "../../../../functions/src/platform/generated/organizerPublicPageDocument";
import type {
  HostListing,
  HostListingCatchEvent,
  HostListingExternalEvent,
} from "../../features/organizers/model/types";
import {organizerPath, publicDocumentId} from "../publicReadPolicy";
import {readPaged, type PublicDocument, type PublicReader} from "./publicReader";

/**
 * Functions maintain one read-model document per public organizer and event
 * page (functions/src/surfaces/website/publicPages) and decide publication and suppression
 * there, so a page view reads one document and the catalog reads one per
 * organizer. A page whose document does not exist reads nothing else here.
 */
type PageEvent = OrganizerPublicPageDocument["upcomingEvents"][number];

export interface OrganizerPageRead {
  page: OrganizerPublicPageDocument;
  isLegacyPath: boolean;
}

function validOrganizerPage(doc: PublicDocument | undefined): OrganizerPublicPageDocument | null {
  const data = doc?.data();
  return doc && publicDocumentId(doc.id) && validateOrganizerPublicPageDocument(data) &&
    (data as OrganizerPublicPageDocument).organizerId === doc.id &&
    organizerPath((data as OrganizerPublicPageDocument).path) ?
    data as OrganizerPublicPageDocument : null;
}

/**
 * The catalog reads organizer pages 400 at a time, and fails rather than
 * truncate past 2,000. Only a home page city without a plans document reads
 * it; the claim search and the sitemap read the organizer directory.
 */
const catalogRead = {pageSize: 400, bound: 2_000};

/**
 * Every public organizer page, in organizer id order. Pages that claim one
 * path are all withheld rather than guessed between, as a page view withholds
 * them.
 */
export async function listOrganizerPages(db: PublicReader): Promise<OrganizerPublicPageDocument[]> {
  const pages = (await readPaged(db.collection("organizerPublicPage"), catalogRead))
    .flatMap((doc) => {
      const page = validOrganizerPage(doc);
      return page ? [page] : [];
    });
  const paths = countOf(pages.map((page) => page.path));
  return pages.filter((page) => paths.get(page.path) === 1);
}

/** A canonical path wins; otherwise one unambiguous legacy alias resolves. */
export async function findOrganizerPage(db: PublicReader, pathname: string): Promise<OrganizerPageRead | null> {
  const path = pathname.endsWith("/") ? pathname : `${pathname}/`;
  const pages = db.collection("organizerPublicPage");
  const canonical = await pages.where("path", "==", path).limit(2).get();
  if (canonical.size > 1) return null;
  if (canonical.size === 1) {
    const page = validOrganizerPage(canonical.docs[0]);
    return page && page.path === path ? {page, isLegacyPath: false} : null;
  }
  const aliases = await pages.where("legacyPaths", "array-contains", path).limit(2).get();
  const page = aliases.size === 1 ? validOrganizerPage(aliases.docs[0]) : null;
  return page && page.legacyPaths.includes(path) ? {page, isLegacyPath: true} : null;
}

/**
 * The organizer page served on this address of the organizer's own. The
 * server names the address on the page only while it is live, so a suspended
 * or removed one finds nothing. Two pages naming one address are both
 * withheld rather than guessed between.
 */
export async function findOrganizerPageByHostname(db: PublicReader, hostname: string): Promise<OrganizerPublicPageDocument | null> {
  const found = await db.collection("organizerPublicPage").where("customDomain.hostname", "==", hostname).limit(2).get();
  const page = found.size === 1 ? validOrganizerPage(found.docs[0]) : null;
  return page?.customDomain?.hostname === hostname && page.customDomain.origin === `https://${hostname}` ? page : null;
}

/**
 * The paths of every organizer page that has an address of its own. Ordering
 * by the field reads only the pages that carry it.
 */
export async function listOwnDomainOrganizerPaths(db: PublicReader): Promise<string[]> {
  const pages = await readPaged(db.collection("organizerPublicPage").orderBy("customDomain.hostname", "asc"), catalogRead);
  return pages.flatMap((doc) => {
    const page = validOrganizerPage(doc);
    return page?.customDomain ? [page.path] : [];
  });
}

/**
 * The public address of an organizer known by its record id, or null when it
 * has no public page. Its id is never its address: slugs are readable and can change.
 */
export async function findOrganizerPathById(db: PublicReader, organizerId: string): Promise<string | null> {
  if (!publicDocumentId(organizerId)) return null;
  const snapshot = await db.collection("organizerPublicPage").doc(organizerId).get();
  return snapshot.exists ? validOrganizerPage(snapshot)?.path ?? null : null;
}

export async function findEventPage(db: PublicReader, eventId: string): Promise<EventPublicPageDocument | null> {
  if (!publicDocumentId(eventId)) return null;
  const snapshot = await db.collection("eventPublicPage").doc(eventId).get();
  const data = snapshot.exists ? snapshot.data() : null;
  return validateEventPublicPageDocument(data) && (data as EventPublicPageDocument).eventId === eventId &&
    (data as EventPublicPageDocument).item.eventId === eventId ? data as EventPublicPageDocument : null;
}

/** A city's plans read model (functions/src/surfaces/website/cityPlans), or null when it has none. */
export async function findCityPlans(db: PublicReader, citySlug: string): Promise<CityPlansDocument | null> {
  if (!/^[a-z0-9]+(?:-[a-z0-9]+)*$/.test(citySlug)) return null;
  const snapshot = await db.collection("cityPlans").doc(citySlug).get();
  const data = snapshot.exists ? snapshot.data() : null;
  return validateCityPlansDocument(data) && (data as CityPlansDocument).citySlug === citySlug ?
    data as CityPlansDocument : null;
}

/**
 * Every public organizer in these cities, in brief: one document per city
 * (functions/src/surfaces/website/cityPlans). A city whose list is missing or invalid fails the
 * read, because a search that quietly leaves out a city tells an organizer
 * their page does not exist. A path or an event two organizers claim is
 * withheld, as its page is.
 */
export async function listOrganizerDirectory(
  db: PublicReader, citySlugs: readonly string[]
): Promise<OrganizerDirectoryDocument["organizers"]> {
  const cities = await Promise.all(citySlugs.map(async (citySlug) => {
    const snapshot = await db.collection("organizerDirectory").doc(citySlug).get();
    const data = snapshot.exists ? snapshot.data() : null;
    if (!validateOrganizerDirectoryDocument(data) || (data as OrganizerDirectoryDocument).citySlug !== citySlug) {
      throw new Error("ORGANIZER_DIRECTORY_UNAVAILABLE");
    }
    return (data as OrganizerDirectoryDocument).organizers;
  }));
  const organizers = cities.flat();
  const paths = countOf(organizers.map((organizer) => organizer.path));
  const events = countOf(organizers.flatMap((organizer) => organizer.eventPaths));
  return organizers.filter((organizer) => paths.get(organizer.path) === 1)
    .map((organizer) => ({...organizer, eventPaths: organizer.eventPaths.filter((path) => events.get(path) === 1)}));
}

function countOf(values: readonly string[]): Map<string, number> {
  const counts = new Map<string, number>();
  for (const value of values) counts.set(value, (counts.get(value) ?? 0) + 1);
  return counts;
}

type CityPlan = CityPlansDocument["plans"][number];

/**
 * Cities are built ahead of the read, so plans that have ended since drop out
 * and the counts follow. The status stays as built: a city never flips to
 * launching soon between hourly builds because tonight's plans ended.
 */
export function cityPlansAt(city: CityPlansDocument, readAt: number): CityPlansDocument {
  const ended = (plan: CityPlan) => {
    const end = Date.parse(plan.endTime ?? plan.startTime);
    return Number.isFinite(end) && end < readAt;
  };
  const gone = city.plans.filter(ended);
  if (!gone.length) return city;
  const formatCounts = {...city.formatCounts};
  for (const plan of gone) formatCounts[plan.format] = Math.max(0, formatCounts[plan.format] - 1);
  const goneIds = new Set(gone.map(plan => plan.eventId));
  const touched = new Set(gone.map(plan => plan.organizer.organizerId));
  const plans = city.plans.filter(plan => !goneIds.has(plan.eventId));
  return {
    ...city,
    planCount: Math.max(0, city.planCount - gone.length),
    formatCounts,
    plans,
    organizers: city.organizers.map(organizer => {
      if (!touched.has(organizer.organizerId)) return organizer;
      const own = plans.filter(plan => plan.organizer.organizerId === organizer.organizerId);
      const next = own[0];
      return {...organizer, upcomingPlanCount: own.length, nextPlan: next ? {eventId: next.eventId,
        path: next.path, title: next.title, startTime: next.startTime, date: next.date} : null};
    }),
  };
}

/** Pages are built ahead of the read, so an event that has since ended reads as past. */
function catchEventAt(event: HostListingCatchEvent, readAt: number): HostListingCatchEvent {
  const end = Date.parse(event.endTime ?? event.startTime);
  return {...event, timeline: Number.isFinite(end) && end < readAt ? "past" : event.timeline};
}

function byId<T extends {id: string}>(events: T[]): T[] {
  return events.sort((a, b) => (a.id < b.id ? -1 : a.id > b.id ? 1 : 0));
}

function withPageEvents(listing: HostListing, items: readonly PageEvent[], readAt: number): HostListing {
  const catchEvents = byId(items.flatMap((item) => item.source === "catch" ?
    [catchEventAt(item.event as HostListingCatchEvent, readAt)] : []));
  const externalEvents = byId(items.flatMap((item) => item.source === "external" ?
    [item.event as HostListingExternalEvent] : []));
  return {...listing, catchEvents, ...(externalEvents.length ? {externalEvents} : {})};
}

/** One catalog entry: the organizer's listing with its listed events, without reviews. */
export function organizerCatalogListing(page: OrganizerPublicPageDocument, readAt: number): HostListing {
  const {reviewReadState: _reviewReadState, ...listing} = page.listing as HostListing;
  return withPageEvents({...listing, reviews: []}, [...page.upcomingEvents, ...page.pastMoments], readAt);
}

/** Today's organizer page: its listing with events and reviews, then the recommendation rail. */
export function organizerPageListings(page: OrganizerPublicPageDocument, readAt: number): HostListing[] {
  const listing = withPageEvents(page.listing as HostListing, [...page.upcomingEvents, ...page.pastMoments], readAt);
  return [{...listing, reviews: page.latestReviews}, ...page.recommendedOrganizers as HostListing[]];
}

/** Today's event page: the organizer listing with this one event and its reviews. */
export function eventPageListing(page: EventPublicPageDocument, readAt: number): HostListing {
  return withPageEvents(page.listing as HostListing, [page.item], readAt);
}
