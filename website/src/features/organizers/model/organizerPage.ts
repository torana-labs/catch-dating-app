import type {
  HostListing,
  OrganizerPublicPageDocument,
} from "./types";

type PageDocument = OrganizerPublicPageDocument;
export type OrganizerPageEvent = PageDocument["upcomingEvents"][number];
export type OrganizerPageReview = PageDocument["latestReviews"][number];
/** An owner link; `showUntil` is an ISO time once it leaves the server. */
export type OrganizerPageLink = Omit<PageDocument["links"][number], "showUntil"> & {showUntil: string | null};

/** A note; `createdAt` is an ISO time once it leaves the server. */
export type OrganizerPageNote = Omit<NonNullable<PageDocument["notes"]>[number], "createdAt"> & {createdAt: string};

/**
 * What the organiser page renders: the `organizerPublicPage` read model's
 * sections, plus the facts, sources and host that only its listing payload
 * carries so far. Pages are built ahead of the read, so a reader moves events
 * that have since ended from upcoming to past (`atReadTime`).
 */
export interface OrganizerPageRecord {
  organizerId: string;
  path: string;
  identity: PageDocument["identity"];
  links: OrganizerPageLink[];
  /** The team's notes, pinned first. */
  notes: OrganizerPageNote[];
  upcomingEvents: OrganizerPageEvent[];
  pastMoments: OrganizerPageEvent[];
  reviewSummary: PageDocument["reviewSummary"];
  latestReviews: OrganizerPageReview[];
  followerCount: number;
  claim: PageDocument["claim"];
  capabilities: PageDocument["capabilities"];
  profile: Pick<HostListing, "listingVariant" | "facts" | "sources" | "host">;
  /** The organiser's resolved women-led label; pages built before the field existed read as false. */
  womenLed: boolean;
  /** The advertising-tag projection (#2063); null, also for pages built before it, keeps every tag off. */
  tracking: NonNullable<PageDocument["tracking"]> | null;
}

const pastLimit = 24;

/** The server's copy of a read-model document, safe to hand to the client. */
export function organizerPageRecord(page: PageDocument, readAt: number): OrganizerPageRecord {
  const {listing} = page;
  return atReadTime({
    organizerId: page.organizerId,
    path: page.path,
    identity: page.identity,
    links: page.links.map((link) => ({...link, showUntil: link.showUntil ? isoTime(link.showUntil) : null})),
    notes: (page.notes ?? []).map((note) => ({...note, createdAt: isoTime(note.createdAt)})),
    upcomingEvents: page.upcomingEvents,
    pastMoments: page.pastMoments,
    reviewSummary: page.reviewSummary,
    latestReviews: page.latestReviews,
    followerCount: page.followerCount,
    claim: page.claim,
    capabilities: page.capabilities,
    profile: {listingVariant: listing.listingVariant, facts: listing.facts, sources: listing.sources,
      ...(listing.host ? {host: listing.host} : {})},
    womenLed: page.womenLed === true,
    tracking: page.tracking ?? null,
  }, readAt);
}

/** Upcoming soonest first and past most recent first, split at the read time. */
export function atReadTime(record: OrganizerPageRecord, readAt: number): OrganizerPageRecord {
  const all = [...record.upcomingEvents, ...record.pastMoments];
  const upcoming = all.filter((item) => isUpcoming(item, readAt)).sort((a, b) => startOf(a) - startOf(b));
  const past = all.filter((item) => !isUpcoming(item, readAt)).sort((a, b) => startOf(b) - startOf(a));
  return {...record, upcomingEvents: upcoming, pastMoments: past.slice(0, pastLimit)};
}

function isUpcoming(item: OrganizerPageEvent, readAt: number) {
  const end = Date.parse(item.event.endTime ?? item.event.startTime);
  const open = !Number.isFinite(end) || end >= readAt;
  return item.source === "catch" ? item.event.timeline === "upcoming" && open : open;
}

const startOf = (item: OrganizerPageEvent) => Date.parse(item.event.startTime) || 0;
function isoTime(value: {_seconds: number; _nanoseconds: number}) {
  return new Date(value._seconds * 1000 + Math.floor(value._nanoseconds / 1e6)).toISOString();
}
