import {catchAvatarInitialsOf, catchFormatAccentOf, catchFormatOf, type CatchFormat, type CatchIconName, type CatchMonogramGround} from "@catch/web-ui";
import {brand} from "@catch/brand";
import {listingRequestCopy, listingRequestHref} from "../../../content/listingRequest";
import {publicPageReviewCopy} from "../../../content/publicPages";
import {organizerPageCopy as copy, unclaimedListingCopy as unclaimed} from "../../../content/organizerPage";
import {organizerPageHeadings as headings} from "../../../shared/pages/generated/publicPageLayout";
import {publicPageReview, type PublicPageReview} from "../../reviews/ui/PublicPageReviewRow";
import type {OrganizerPageEvent, OrganizerPageRecord} from "./organizerPage";
import {linkedVideoOf, type LinkedVideo} from "./linkedVideo";

/** `claimed` is the organizer's own page; `generated` is built from public pages before a claim. */
export type OrganizerPageKind = "claimed" | "generated";
type Accent = Exclude<CatchMonogramGround, "white" | "paper" | "ink">;

export interface OrganizerEventView {
  key: string;
  eventId: string;
  source: OrganizerPageEvent["source"];
  /** Catch events open their event page; imported events open where they are sold. */
  href: string;
  title: string;
  date: {dateTime: string; day: string; month: string; weekday: string};
  /** The system format the event's date tile takes, when its activity has one. */
  format?: CatchFormat;
  /** "6:30 AM · Carter Road jetty" */
  detail: string;
  price: string;
  /** "Full" or "Waitlist open", in place of the price; null while there are places. */
  status: string | null;
  /** "31 places left"; null when the page has no number to give, or none are left. */
  places: string | null;
  /** What the row's button says: Book, Get tickets, or Details when there is nothing to book. */
  action: string;
  /** The site that sells an imported event; null for one booked here. */
  soldOn: string | null;
  /** The event carries the women-led label and the organizer, whose label the page already shows, does not. */
  womenLed: boolean;
}

export interface OrganizerNextUpView extends OrganizerEventView {
  /** "Next up · in 2 days" */
  label: string;
  when: string;
  /** The price, then the places left or where it is sold. */
  meta: string;
}

export interface OrganizerLinkView {
  key: string;
  href: string;
  title: string;
  subtitle?: string;
  icon: CatchIconName;
  /** The one the host pinned, drawn as a tile in the page's format color; a page has at most one. */
  pinned?: CatchFormat;
  /** Owner links count as link clicks against their id (CAT-254). */
  analytics: {eventName: "contactClick" | "outboundClick"; source: string} | {eventName: "linkClick"; source: string; linkId: string};
}

/** The first of their links that opens one video, played on the page. */
export interface OrganizerVideoView extends LinkedVideo {
  link: OrganizerLinkView;
  /** Their cover, until someone presses play. */
  stillUrl: string | null;
}

export interface OrganizerPhotoView {
  key: string;
  imageUrl: string;
  imageAlt: string;
  /** Left out for a photo the host uploaded, which has no caption. */
  title?: string;
  caption?: string;
}

export interface OrganizerFactView {
  label: string;
  value: string;
}

export interface OrganizerPageView {
  kind: OrganizerPageKind;
  organizerId: string;
  name: string;
  shareUrl: string;
  header: {
    coverUrl: string | null;
    coverAlt?: string;
    /** The logo the host uploaded; without one the header shows none. */
    logoUrl: string | null;
    /** Stands in for a logo that fails to load. */
    monogram: string;
    /** The cover's color when there is no photo. */
    accent: Accent;
    verified: boolean;
    /** An unclaimed page's label: unclaimed and not affiliated with the brand. */
    tag?: string;
    /**
     * An unclaimed page's actions beside its tag: claim it (while a claim can
     * start) and report or remove it on the listing request form.
     */
    tagActions?: {
      claim: {label: string; href: string} | null;
      report: {label: string; href: string};
    };
    /** Labels under the name, such as women-led. */
    labels: string[];
    /** One line about them; null when the listing's only repeats the name. */
    headline: string | null;
    /** What they are and where: "Run club · Bandra West, Mumbai". */
    kicker: string;
    stats: {label: string; value: string}[];
  };
  nextUp: OrganizerNextUpView | null;
  /** The dates after the next one. */
  moreDates: OrganizerEventView[];
  /** Every coming event, for the owner's panel. */
  upcoming: OrganizerEventView[];
  /** The links they chose, pinned first; until they choose any, the public pages the listing came from. */
  links: OrganizerLinkView[];
  /** Drawn above the links, which then leave it out. */
  video: OrganizerVideoView | null;
  /** Short notes from the team, pinned first. */
  notes: {key: string; when: string; body: string; pinned: boolean}[];
  photos: OrganizerPhotoView[];
  reviews: {
    readable: boolean;
    /**
     * Anyone may post a review, marked unverified: an unclaimed page whose
     * reviews are readable, once one of its events has passed (supply rule
     * R7). A claimed page takes reviews only from people who attended.
     */
    writable: boolean;
    items: PublicPageReview[];
    /** How many published reviews gave each number of stars, most stars first; null while there are too few to compare. */
    stars: {rows: {label: string; value: number}[]; note: string} | null;
    /** What Unverified means, when a review here is marked so. */
    note: string | null;
  };
  about: {
    text: string;
    facts: OrganizerFactView[];
    host: {name: string; role: string; initials: string} | null;
  };
  /** The way to claim an unclaimed page, or that a claim is being reviewed; nothing when neither is so. */
  claim: null | {href: string | null; pending: boolean};
  /** Who made the page. A claimed one also links to making your own; an unclaimed one offers the report at its top. */
  credits: {line: string; actions: {label: string; href: string; tone: "accent" | "neutral"}[]};
}

const defaultZone = "Asia/Kolkata";
/** "6:30 AM" */
const clock: Intl.DateTimeFormatOptions = {hour: "numeric", minute: "2-digit", hour12: true};
const siteOrigin = brand.web.origin;
// Sources that describe how a listing was seeded, not a page a visitor can open.
const internalSourceTypes = new Set(["user_supplied", "embedded_event_data", "catch_demo"]);
// Review notes from listing intake that are not facts about the organizer.
const internalFactLabels = new Set(["claim state", "indexing", "city evidence", "location target"]);
// The place is over the name and Instagram is among the links.
const factsSaidElsewhere = new Set(["location", "instagram"]);
const reviewLimit = 3;
const factLimit = 6;
/** Fewer reviews than this are read one by one, not as bars. */
const starCountsFrom = 5;
/** The read model keeps this many past events. */
const pastEventLimit = 24;

export function organizerPageKind(record: OrganizerPageRecord): OrganizerPageKind {
  const owned = record.identity.verified || record.claim.state === "claimed" || record.claim.state === "verified" ||
    record.profile.listingVariant === "appCreatedOrganizer";
  return owned ? "claimed" : "generated";
}

/** Ends a link that arrives to follow: the Follow button on an organizer's own web address uses it. */
export const followHash = "#follow";

/** Everything the organizer page shows, worked out once from its record at the read time. */
export function organizerPageView(record: OrganizerPageRecord, readAt: number): OrganizerPageView {
  const kind = organizerPageKind(record);
  const generated = kind === "generated";
  const allEvents = [...record.upcomingEvents, ...record.pastMoments];
  const upcoming = record.upcomingEvents.map((item) => eventView(item, record.womenLed));
  const readable = record.reviewSummary.readState === "enabled";
  // The host's first photo is the cover, as in the app; an event's photo stands in until they add one.
  const hostCover = record.identity.photos?.[0]?.url ?? null;
  const coverEvent = hostCover ? undefined : allEvents.find((item) => item.source === "catch" && item.event.photoUrl?.trim());
  const eventCover = coverEvent?.source === "catch" ? coverEvent.event.photoUrl?.trim() || null : null;
  const titles = new Map(allEvents.map((item) => [item.eventId, item.event.title]));
  const reviews = readable ? record.latestReviews.slice(0, reviewLimit).map((review, index) =>
    publicPageReview(review, index, review.eventId ? titles.get(review.eventId) : undefined)) : [];
  const reportHref = listingRequestHref({kind: "organizer", id: record.organizerId});
  const claimPending = record.claim.state === "claimPending";
  const claimHref = record.claim.claimable && record.claim.state === "unclaimed" ? claimHrefOf(record) : null;

  const accent = organizerAccent(record, allEvents);
  const links = linksOf(record, readAt, formatOfAccent(accent));
  // A listing nobody has claimed only links out.
  const videoLink = generated ? undefined : links.find((link) => linkedVideoOf(link.href));
  const video = videoLink && linkedVideoOf(videoLink.href);

  return {
    kind,
    organizerId: record.organizerId,
    name: record.identity.name,
    shareUrl: `${siteOrigin}${record.path}`,
    header: {
      coverUrl: hostCover ?? eventCover,
      coverAlt: coverEvent ? coverEvent.event.title : undefined,
      logoUrl: record.identity.logo.imageUrl ?? null,
      monogram: record.identity.logo.text || catchAvatarInitialsOf(record.identity.name),
      accent,
      verified: record.identity.verified,
      ...(generated ? {
        tag: unclaimed.tag,
        tagActions: {
          claim: claimHref ? {label: unclaimed.claimAction, href: claimHref} : null,
          report: {label: unclaimed.reportActionLabel, href: reportHref},
        },
      } : {}),
      labels: record.womenLed ? [copy.labels.womenLed] : [],
      headline: ownLineOf(record),
      kicker: [record.identity.category, placeOf(record)].filter(Boolean).join(" · "),
      stats: statsOf(record, generated),
    },
    nextUp: upcoming[0] ? nextUpView(upcoming[0], record.upcomingEvents[0], readAt) : null,
    moreDates: upcoming.slice(1),
    upcoming,
    links: links.filter((link) => link !== videoLink),
    video: videoLink && video ? {...video, link: videoLink, stillUrl: hostCover ?? eventCover} : null,
    notes: record.notes.map((note) => ({key: note.id, body: note.text, pinned: note.pinned,
      when: formatDate(new Date(note.createdAt), defaultZone, {day: "numeric", month: "short"})})),
    photos: generated ? [] : photosOf(record, hostCover ?? eventCover),
    reviews: {
      readable,
      writable: readable && record.capabilities.supply.reviewPolicy === "after_event_end" && record.pastMoments.length > 0,
      items: reviews,
      stars: readable ? starsOf(record) : null,
      note: reviews.some((review) => !review.verified) ? publicPageReviewCopy.unverifiedNote : null,
    },
    about: {
      text: record.identity.description,
      facts: factsOf(record, readable),
      host: record.profile.host ? {
        name: record.profile.host.name,
        role: record.profile.host.role,
        initials: catchAvatarInitialsOf(record.profile.host.name),
      } : null,
    },
    claim: generated && (claimHref || claimPending) ? {href: claimHref, pending: claimPending} : null,
    credits: generated ? {line: copy.credits.generated(publicSourceNames(record)), actions: []} : {
      line: copy.credits.claimed,
      actions: [
        {label: copy.credits.makeOne, href: "/host/", tone: "accent"},
        {label: listingRequestCopy.reportLink, href: reportHref, tone: "neutral"},
      ],
    },
  };
}

/** The bars count every published review, so they say how they differ from the score under the name. */
function starsOf({reviewSummary: {count, distribution, rating, verifiedCount}}: OrganizerPageRecord): OrganizerPageView["reviews"]["stars"] {
  if (count < starCountsFrom) return null;
  const rows = ([5, 4, 3, 2, 1] as const).map((stars) => ({label: copy.starCounts.row(stars), value: distribution[`${stars}`]}));
  if (rows.every((row) => row.value === 0)) return null;
  return {rows, note: copy.starCounts.note(count, verifiedCount > 0 && verifiedCount !== count && rating !== null)};
}

/** A headline that says more than the heading over it: one written for a listing is "<name> in <city>". */
function ownLineOf({identity}: OrganizerPageRecord): string | null {
  const line = identity.headline.trim();
  return line && !line.toLowerCase().includes(identity.name.trim().toLowerCase()) ? line : null;
}

/** One line of numbers, each only when there is data behind it. */
function statsOf(record: OrganizerPageRecord, generated: boolean): OrganizerPageView["header"]["stats"] {
  const {rating, readState, verifiedCount} = record.reviewSummary;
  const hosted = record.pastMoments.length;
  return [
    // The rating averages verified reviews only, so it is paired with their count.
    ...(readState === "enabled" && verifiedCount > 0 && rating !== null && Number.isFinite(rating) ?
      [{value: rating.toFixed(1), label: copy.stats.reviews(verifiedCount)}] : []),
    ...(record.followerCount > 0 ? [{
      value: record.followerCount.toLocaleString("en-IN"),
      label: generated ? copy.stats.waiting : copy.stats.followers(record.followerCount),
    }] : []),
    // Imported past events count as well as Catch ones.
    ...(!generated && hosted > 0 ?
      [{value: hosted >= pastEventLimit ? `${pastEventLimit}+` : String(hosted), label: copy.stats.hosted(hosted)}] : []),
  ];
}

/**
 * The claim flow on /claim/. Listings still carry an in-page `#claim` anchor
 * from the old profile; until they point into /claim/ (CAT-256), link by id.
 */
function claimHrefOf(record: OrganizerPageRecord): string {
  return record.claim.href.startsWith("/claim/") ? record.claim.href :
    `/claim/?listing=${encodeURIComponent(record.organizerId)}`;
}

function eventView(item: OrganizerPageEvent, organizerWomenLed: boolean): OrganizerEventView {
  const zone = item.event.timezone ?? defaultZone;
  const start = new Date(item.event.startTime);
  const format = catchFormatOf(item.event.activityKind);
  const places = item.source === "catch" ? placesOf(item) : null;
  const bookable = item.source === "catch" && item.event.registrationMode !== "closed" && places !== 0;
  return {
    key: `${item.source}-${item.eventId}`,
    eventId: item.eventId,
    source: item.source,
    href: item.source === "external" ? item.booking.url : item.booking.path,
    title: item.event.title,
    date: {
      dateTime: dayKey(start, zone),
      day: formatDate(start, zone, {day: "numeric"}),
      month: formatDate(start, zone, {month: "short"}),
      weekday: formatDate(start, zone, {weekday: "short"}),
    },
    ...(format ? {format} : {}),
    detail: [formatDate(start, zone, clock), item.event.location].filter(Boolean).join(" · "),
    price: item.event.priceLabel,
    status: item.source === "catch" && places === 0 ? item.event.waitlistAvailable ? copy.waitlist : copy.full : null,
    places: places ? copy.spotsLeft(places) : null,
    action: item.source === "external" ? copy.getTickets : bookable ? copy.book : copy.details,
    soldOn: item.source === "external" ? item.booking.label : null,
    womenLed: item.womenLed === true && !organizerWomenLed,
  };
}

/** Places left on an event that counts them and is open; null when the page has no number to give. */
function placesOf(item: Extract<OrganizerPageEvent, {source: "catch"}>): number | null {
  return item.event.capacityLimit > 0 && item.event.registrationMode !== "closed" ? item.booking.spotsLeft : null;
}

function nextUpView(row: OrganizerEventView, item: OrganizerPageEvent, readAt: number): OrganizerNextUpView {
  const zone = item.event.timezone ?? defaultZone;
  const start = new Date(item.event.startTime);
  const days = Math.round((Date.parse(dayKey(start, zone)) - Date.parse(dayKey(new Date(readAt), zone))) / 86_400_000);
  const when = `${row.date.weekday} ${row.date.day} ${row.date.month}, ${formatDate(start, zone, clock)}`;
  const shared = {...row, label: [headings.nextUp.next, copy.countdown(days)].join(" · "),
    when: [when, item.event.location.split(",")[0]?.trim()].filter(Boolean).join(" · ")};
  if (item.source === "external") {
    const sold = priceOf(row.price) === 0 ? copy.registerOn(item.booking.label) : copy.ticketsOn(item.booking.label);
    return {...shared, meta: `${row.price} · ${sold}`};
  }
  return {...shared, meta: [row.price, row.status ?? row.places].filter(Boolean).join(" · ")};
}

function linksOf(record: OrganizerPageRecord, readAt: number, format: CatchFormat): OrganizerLinkView[] {
  const own = record.links
    .filter((link) => !link.showUntil || Date.parse(link.showUntil) >= readAt)
    .sort((a, b) => Number(b.pinned) - Number(a.pinned))
    .map((link, index): OrganizerLinkView => ({
      key: link.id,
      href: link.url,
      title: link.label,
      subtitle: link.subtitle ?? hostOf(link.url),
      icon: link.icon ? ownerLinkIconFor(link.icon, link.url) : iconFor(link.url),
      // Pinned links lead; only the first is a tile, or none of them stands out.
      ...(link.pinned && index === 0 ? {pinned: format} : {}),
      analytics: {eventName: "linkClick", source: "organizer_page", linkId: link.id},
    }));
  const links = own.length ? own : sourceLinksOf(record);
  const handle = record.identity.instagramHandle?.replace(/^@/u, "");
  if (!handle || links.some((link) => /(?:^|\.)instagram\./u.test(hostOf(link.href)))) return links;
  return [...links, {key: "instagram", href: `https://www.instagram.com/${encodeURIComponent(handle)}/`, title: copy.instagram,
    subtitle: `@${handle}`, icon: "photo", analytics: {eventName: "contactClick", source: "source_socialProfile"}}];
}

/** The public pages a listing was built from, for a page with no links of its own. */
function sourceLinksOf(record: OrganizerPageRecord): OrganizerLinkView[] {
  const seen = new Set<string>();
  return record.profile.sources.flatMap((source, index): OrganizerLinkView[] => {
    const href = source.href?.trim();
    if (!href || !href.startsWith("https://") || internalSourceTypes.has(source.type) || seen.has(href)) return [];
    seen.add(href);
    return [{
      key: `source-${index}`,
      href,
      title: source.label,
      subtitle: hostOf(href),
      icon: iconFor(href),
      analytics: {eventName: source.type === "socialProfile" ? "contactClick" : "outboundClick", source: `source_${source.type}`},
    }];
  });
}

/**
 * Their photos after the cover, then past events' photos to fill a row; the
 * event photo standing in for the cover does not show again. The app has the
 * same rule (OrganizerPage.moments).
 */
function photosOf(record: OrganizerPageRecord, coverUrl: string | null): OrganizerPhotoView[] {
  // No photo shows twice: events in a series often share one.
  const shown = new Set([coverUrl, ...(record.identity.photos ?? []).map((photo) => photo.url)]);
  const own = (record.identity.photos ?? []).slice(1).map((photo, index): OrganizerPhotoView => ({
    key: `host-photo-${index}`,
    imageUrl: photo.thumbnailUrl ?? photo.url,
    imageAlt: copy.photos.alt(record.identity.name, index + 2),
  }));
  const events = record.pastMoments.flatMap((item): OrganizerPhotoView[] => {
    const imageUrl = item.source === "catch" ? item.event.photoUrl?.trim() : null;
    if (item.source !== "catch" || !imageUrl || shown.has(imageUrl)) return [];
    shown.add(imageUrl);
    const month = formatDate(new Date(item.event.startTime), item.event.timezone ?? defaultZone, {month: "long"});
    return [{
      key: `photo-${item.eventId}`,
      imageUrl,
      imageAlt: item.event.title,
      title: copy.photos.title(item.event.title, month),
      caption: item.event.checkedInCount > 0 ? copy.photos.went(item.event.checkedInCount) : item.event.location,
    }];
  });
  // Every photo the organizer uploaded shows; past events' photos only complete a row.
  const all = [...own, ...events].slice(0, Math.max(8, own.length));
  return all.length > own.length && all.length > 2 && all.length % 2 ? all.slice(0, -1) : all;
}

/** The rows of About: what they do, their own facts, then what their events are usually like. */
function factsOf(record: OrganizerPageRecord, reviewsReadable: boolean): OrganizerFactView[] {
  const formats = record.identity.formats.filter((format) => format.trim());
  const own = record.profile.facts.filter(({label, value}) => {
    const key = label.trim().toLowerCase();
    return !internalFactLabels.has(key) && !factsSaidElsewhere.has(key) &&
      (reviewsReadable || !/(?:rating|review)/iu.test(`${label} ${value}`));
  });
  return [
    ...(formats.length ? [{label: copy.facts.formats, value: formats.join(", ")}] : []),
    ...[...own, ...habitsOf(record)].slice(0, factLimit).map(({label, value}) => ({label, value})),
  ];
}

/**
 * What their events are usually like, once enough events agree. The app works
 * it out the same way (OrganizerPageHabits in catch_organizers).
 */
function habitsOf(record: OrganizerPageRecord): OrganizerFactView[] {
  const all = [...record.upcomingEvents, ...record.pastMoments];
  const starts = all.length < 2 ? [] : all.map((item) => ({at: new Date(item.event.startTime), zone: item.event.timezone ?? defaultZone}));
  const day = mostCommon(starts.map(({at, zone}) => formatDate(at, zone, {weekday: "long"})));
  const time = mostCommon(starts.map(({at, zone}) => formatDate(at, zone, clock)));
  const whenSaid = record.profile.facts.some((fact) => fact.label.trim().toLowerCase() === "when");
  const came = record.pastMoments.flatMap((item) => item.source === "catch" && item.event.checkedInCount > 0 ?
    [item.event.checkedInCount] : []);
  const prices = all.map((item) => priceOf(item.event.priceLabel)).filter((price): price is number => price !== null);
  const [low, high] = [Math.min(...prices), Math.max(...prices)];
  const mostlyFree = prices.filter((price) => price === 0).length * 2 > prices.length;
  return [
    ...(day && time && !whenSaid ? [{label: copy.facts.when, value: copy.facts.mostly(day, time)}] : []),
    ...(came.length ? [{label: copy.facts.turnout,
      value: copy.facts.about(Math.round(came.reduce((sum, count) => sum + count, 0) / came.length))}] : []),
    ...(prices.length >= 2 ? [{label: copy.facts.price, value: copy.facts.priceRange(low, high, mostlyFree)}] : []),
  ];
}

// The read model names the activity the organizer hosts most; pages built before it did fall back to their events,
// and an organizer with no events that have a color takes the one its category or formats describe.
function organizerAccent({identity}: OrganizerPageRecord, events: readonly OrganizerPageEvent[]): Accent {
  const named = identity.activityKind ? catchFormatAccentOf(identity.activityKind) : null;
  if (named) return named;
  const accents = events.flatMap((item) => catchFormatAccentOf(item.event.activityKind) ?? []);
  const text = [identity.category, ...identity.formats].join(" ").toLowerCase();
  const described = activityWords.find(([pattern]) => pattern.test(text))?.[1];
  return (mostCommon(accents) as Accent | null) ?? (described ? catchFormatAccentOf(described) : null) ?? "coral";
}

/** The format each accent belongs to, for a tile on the page's own color. */
const accentFormats: Partial<Record<Accent, CatchFormat>> =
  {coral: "run", pink: "dinner", yellow: "games", mint: "courts", magenta: "nightsOut"};
const formatOfAccent = (accent: Accent): CatchFormat => accentFormats[accent] ?? "run";

/** Words that name an activity in a category or format, for the activities that have a color. */
const activityWords: ReadonlyArray<readonly [RegExp, string]> = [
  [/dinner|supper|\btable(?! tennis)/u, "dinner"],
  [/quiz|trivia/u, "pubQuiz"],
  [/crawl/u, "barCrawl"],
  [/pickle/u, "pickleball"],
  [/padel/u, "padel"],
  [/tennis/u, "tennis"],
  [/badminton/u, "badminton"],
  [/\brun/u, "socialRun"],
];

function placeOf(record: OrganizerPageRecord): string {
  const {area, city} = record.identity;
  if (area) return `${area}, ${city}`;
  const location = record.profile.facts.find((fact) => fact.label.trim().toLowerCase() === "location")?.value;
  return location?.trim() || city;
}

/** Named public pages the generated page was built from, such as Luma and Instagram. */
function publicSourceNames(record: OrganizerPageRecord): string[] {
  const hosts = [
    ...record.profile.sources.map((source) => source.href ?? ""),
    ...record.profile.facts.map((fact) => `${fact.label} ${fact.value}`),
    ...[...record.upcomingEvents, ...record.pastMoments].map((item) => item.source === "external" ? item.booking.url : ""),
  ].join(" ").toLowerCase();
  return [["Luma", /\bluma\b|lu\.ma/u], ["Instagram", /instagram/u]].flatMap(([name, pattern]) =>
    (pattern as RegExp).test(hosts) ? [name as string] : []);
}

/** The icon for each role an owner can give a link (CAT-254). */
const ownerLinkIcons = {
  community: "chat",
  social: "photo",
  tickets: "ticket",
  calendar: "event",
  shop: "pricing",
  partner: "partner",
  video: "play",
  route: "route",
  website: "web",
  link: "link",
} as const satisfies Record<NonNullable<OrganizerPageRecord["links"][number]["icon"]>, CatchIconName>;

/** A social profile shows its platform's glyph where the address names one; every other role keeps the role's icon. */
function ownerLinkIconFor(role: keyof typeof ownerLinkIcons, url: string): CatchIconName {
  const glyph = role === "social" ? iconFor(url) : "link";
  return glyph === "link" ? ownerLinkIcons[role] : glyph;
}

function iconFor(url: string): CatchIconName {
  if (url.startsWith("mailto:")) return "email";
  if (url.startsWith("tel:")) return "phone";
  const host = hostOf(url);
  if (/whatsapp|wa\.me|telegram|t\.me/u.test(host)) return "chat";
  if (/instagram/u.test(host)) return "photo";
  if (/strava/u.test(host)) return "route";
  if (/youtube|youtu\.be|vimeo/u.test(host)) return "play";
  if (/luma|lu\.ma|calendar/u.test(host)) return "event";
  if (/ticket|insider|district|bookmyshow|allevents|meetup/u.test(host)) return "ticket";
  return "link";
}

function hostOf(url: string): string {
  try {
    const parsed = new URL(url);
    const path = parsed.pathname.replace(/\/+$/u, "");
    return `${parsed.hostname.replace(/^www\./u, "")}${path.length > 1 && path.length < 32 ? path : ""}`;
  } catch {
    return "";
  }
}

function priceOf(label: string): number | null {
  if (/^free$/iu.test(label.trim())) return 0;
  const match = /₹\s*([\d,]+)/u.exec(label);
  return match ? Number(match[1].replaceAll(",", "")) : null;
}

function mostCommon<T>(values: readonly T[]): T | null {
  const counts = new Map<T, number>();
  for (const value of values) counts.set(value, (counts.get(value) ?? 0) + 1);
  let best: T | null = null;
  for (const [value, count] of counts) if (best === null || count > (counts.get(best) ?? 0)) best = value;
  return best;
}

/** Day-first dates ("Sun 2 Nov") and 12-hour times ("6:30 AM"), in the event's zone. */
function formatDate(date: Date, timeZone: string, options: Intl.DateTimeFormatOptions): string {
  const locale = options.hour ? "en-US" : "en-GB";
  try {
    return new Intl.DateTimeFormat(locale, {...options, timeZone}).format(date);
  } catch {
    return new Intl.DateTimeFormat(locale, {...options, timeZone: defaultZone}).format(date);
  }
}

/** The calendar day in the event's zone, as YYYY-MM-DD. */
function dayKey(date: Date, timeZone: string): string {
  let parts: Intl.DateTimeFormatPart[];
  try {
    parts = new Intl.DateTimeFormat("en-CA", {year: "numeric", month: "2-digit", day: "2-digit", timeZone}).formatToParts(date);
  } catch {
    parts = new Intl.DateTimeFormat("en-CA", {year: "numeric", month: "2-digit", day: "2-digit", timeZone: defaultZone}).formatToParts(date);
  }
  const part = (type: string) => parts.find((item) => item.type === type)?.value ?? "";
  return `${part("year")}-${part("month")}-${part("day")}`;
}
