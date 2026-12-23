import {catchAvatarInitialsOf, catchFormatAccentOf, catchFormatOf, type CatchMonogramGround, type CatchFormat, type CatchIconName} from "@catch/web-ui";
import {organizerPageCopy as copy, unclaimedListingCopy as unclaimed} from "../../content/organizerPage";
import {listingRequestCopy, listingRequestHref} from "../../content/listingRequest";
import type {OrganizerPageEvent, OrganizerPageRecord, OrganizerPageReview} from "./organizerPage";
import {brand} from "@catch/brand";

/** `claimed` is the organiser's own page; `generated` is built from public pages before a claim. */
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
  ground: CatchMonogramGround;
  /** The system format the event's date tile and marker take, when its activity has one. */
  format?: CatchFormat;
  /** "6:30 AM · Carter Road jetty" */
  detail: string;
  /** The card's coloured line: "Sun 2 Nov · 6:30 AM". */
  cardLabel: string;
  /** The card's poster, in display type, when the event has no photo: "Sun 2 Nov". */
  posterLabel: string;
  /** Where it meets, as the card's detail line. */
  place: string;
  /** A Catch event's photo; imported events have none. */
  photoUrl: string | null;
  /** The card's foot after the price: places left and where it is sold. */
  availability: string;
  sourceLabel: string;
  sourceAccent: Accent;
  price: string;
  note: string;
  action: string;
  actionPrimary: boolean;
  /** The event carries the women-led label and the organiser, whose label the page already shows, does not. */
  womenLed: boolean;
}

export interface OrganizerNextUpView extends OrganizerEventView {
  label: string;
  when: string;
  meta: string;
  nextAction: string;
}

export interface OrganizerLinkView {
  key: string;
  href: string;
  title: string;
  subtitle?: string;
  pinned: boolean;
  /** An owner link with the social role: a profile, drawn as a round icon rather than a tile. */
  social: boolean;
  /** The CatchLegacyIcon role for where the link goes. */
  icon: CatchIconName;
  /** Owner links count as link clicks against their id (CAT-254). */
  analytics: {eventName: "contactClick" | "outboundClick"; source: string} | {eventName: "linkClick"; source: string; linkId: string};
}

export interface OrganizerMomentView {
  key: string;
  /** Left out for a photo the host uploaded, which has no caption. */
  title?: string;
  caption?: string;
  figure?: string;
  imageUrl?: string;
  imageAlt?: string;
  ground: CatchMonogramGround;
  placeholder?: boolean;
}

export interface OrganizerReviewView {
  key: string;
  name: string;
  initials: string;
  ground: CatchMonogramGround;
  meta: string;
  rating: number;
  ratingLabel: string;
  verified: boolean;
  body: string;
  reply?: {author: string; text: string; verb: string};
  note?: string;
}

export interface OrganizerPageView {
  kind: OrganizerPageKind;
  organizerId: string;
  name: string;
  shareUrl: string;
  header: {
    coverUrl: string | null;
    coverAlt?: string;
    /** The logo the host uploaded; without one the header shows the monogram. */
    logoUrl: string | null;
    accent: Accent;
    /** The organiser's most common format: the logo square, the cover placeholder and the figures. */
    format: CatchFormat;
    monogram: string;
    monogramGround: CatchMonogramGround;
    verified: boolean;
    /** An unclaimed page's label: unclaimed and not affiliated with the brand. */
    tag?: string;
    /**
     * An unclaimed page's actions beside its tag: claim it (while a claim can
     * start) and report or remove it on the listing request form.
     */
    tagActions?: {
      claim: {label: string; href: string} | null;
      report: {label: string; semanticsLabel: string; href: string};
    };
    /** Labels under the name, such as women-led. */
    labels: string[];
    headline: string;
    /** What they are and where: "Run club · Bandra West, Mumbai". */
    kicker: string;
    meta: string;
    stats: {label: string; value: string}[];
  };
  nextUp: OrganizerNextUpView | null;
  links: OrganizerLinkView[];
  /** Owner links given the social role, drawn as the rail's round profile icons. */
  socials: OrganizerLinkView[];
  events: {note: string; rows: OrganizerEventView[]};
  moments: {title: string; tiles: OrganizerMomentView[]};
  reviews: {
    readable: boolean;
    /**
     * Anyone may post a review, marked unverified: an unclaimed page whose
     * reviews are readable, once one of its events has passed (supply rule
     * R7). A claimed page takes reviews only from people who attended.
     */
    writable: boolean;
    /** The average of verified reviews only; null until one is verified. */
    average: string | null;
    /** The verified count the average is paired with. */
    countLabel: string;
    /**
     * Said instead of a rating while there is none: the rating averages
     * verified reviews only, so until one exists the page says why.
     */
    unrated: string | null;
    distribution: {stars: 1 | 2 | 3 | 4 | 5; count: number; label: string}[];
    policy: string;
    items: OrganizerReviewView[];
  };
  about: {
    text: string;
    formats: string[];
    facts: {label: string; value: string}[];
    host: {name: string; role: string; initials: string} | null;
  };
  claim: null | {
    href: string | null;
    pending: boolean;
    /** Asking for the page to come down: the listing request form with this organiser filled in. */
    removeHref: string;
  };
  /** An unclaimed page's link opens the listing request form with this organiser filled in. */
  footer: {line: string; link: string; href: string};
  /**
   * Report or remove this listing: the listing request form with this
   * organiser filled in. A claimed page shows it at its foot; an unclaimed
   * one beside its tag, where the footer link opens the same form.
   */
  report: {label: string; href: string};
}

const defaultZone = "Asia/Kolkata";
const siteOrigin = brand.web.origin;
// Sources that describe how a listing was seeded, not a page a visitor can open.
const internalSourceTypes = new Set(["user_supplied", "embedded_event_data", "catch_demo"]);
// Review notes from listing intake that are not facts about the organiser.
const internalFactLabels = new Set(["claim state", "indexing", "city evidence", "location target"]);
const reviewGrounds: readonly CatchMonogramGround[] = ["pink", "indigo", "mint", "yellow", "coral"];
const reviewLimit = 6;
const factLimit = 6;

export function organizerPageKind(record: OrganizerPageRecord): OrganizerPageKind {
  const owned = record.identity.verified || record.claim.state === "claimed" || record.claim.state === "verified" ||
    record.profile.listingVariant === "appCreatedOrganizer";
  return owned ? "claimed" : "generated";
}

/** Everything the organiser page shows, worked out once from its record at the read time. */
export function organizerPageView(record: OrganizerPageRecord, readAt: number): OrganizerPageView {
  const kind = organizerPageKind(record);
  const generated = kind === "generated";
  const allEvents = [...record.upcomingEvents, ...record.pastMoments];
  const accent = organizerAccent(record, allEvents);
  const pageFormat = organizerFormat(record, allEvents);
  const sourceNames = publicSourceNames(record);
  const rows = record.upcomingEvents.map((item, index) => eventView(item, index, kind, accent, record.womenLed));
  const allLinks = linksOf(record, readAt);
  const average = averageOf(record);
  const reviewCount = record.reviewSummary.count;
  const verifiedCount = record.reviewSummary.verifiedCount;
  // The host's first photo is the cover, as in the app; an event's photo stands in until they add one.
  const hostCover = record.identity.photos?.[0]?.url ?? null;
  const coverEvent = hostCover ? undefined : allEvents.find((item) => item.source === "catch" && item.event.photoUrl?.trim());
  const pastCount = record.pastMoments.length;
  const writable = record.reviewSummary.readState === "enabled" &&
    record.capabilities.supply.reviewPolicy === "after_event_end" && pastCount > 0;
  const titles = new Map(allEvents.map((item) => [item.eventId, item.event.title]));
  const reportHref = listingRequestHref({kind: "organizer", id: record.organizerId});
  const claimHref = record.claim.claimable && record.claim.state === "unclaimed" ? claimHrefOf(record) : null;

  const stats = [
    // The rating averages verified reviews only, so it is paired with their count.
    ...(record.reviewSummary.readState === "enabled" && verifiedCount > 0 && average ?
      [{value: average, label: `from ${verifiedCount} reviews`}] : []),
    ...(record.followerCount > 0 ? [{
      value: record.followerCount.toLocaleString("en-IN"),
      label: generated ? copy.stats.waiting : copy.stats.followers(record.followerCount),
    }] : []),
    // Every past event counts as a night hosted, imported ones as well as Catch ones; the read model keeps the latest 24.
    ...(!generated && pastCount > 0 ? [{value: pastCount >= 24 ? "24+" : String(pastCount), label: pastCount === 1 ? "event hosted" : "events hosted"}] : []),
  ];

  return {
    kind,
    organizerId: record.organizerId,
    name: record.identity.name,
    shareUrl: `${siteOrigin}${record.path}`,
    header: {
      coverUrl: hostCover ?? (coverEvent?.source === "catch" ? coverEvent.event.photoUrl ?? null : null),
      coverAlt: coverEvent ? coverEvent.event.title : undefined,
      logoUrl: record.identity.logo.imageUrl ?? null,
      accent,
      format: pageFormat,
      monogram: record.identity.logo.text || catchAvatarInitialsOf(record.identity.name),
      // The hero sets more of the logo below the cover than the board's rail did, so a generated page's logo takes paper, not white on white.
      monogramGround: generated ? "paper" : accent,
      verified: record.identity.verified,
      ...(generated ? {
        tag: copy.generatedTag,
        tagActions: {
          claim: claimHref ? {label: unclaimed.claimAction, href: claimHref} : null,
          report: {label: unclaimed.reportAction, semanticsLabel: unclaimed.reportActionLabel, href: reportHref},
        },
      } : {}),
      labels: record.womenLed ? [copy.labels.womenLed] : [],
      headline: record.identity.headline,
      kicker: [record.identity.category, placeOf(record)].filter(Boolean).join(" · "),
      meta: [placeOf(record), generated ? copy.summarisedFrom(sourceNames) : null].filter(Boolean).join(" · "),
      stats,
    },
    nextUp: rows[0] ? nextUpView(rows[0], record.upcomingEvents[0], readAt) : null,
    links: allLinks.filter((link) => !link.social),
    socials: allLinks.filter((link) => link.social),
    events: {
      note: generated ? copy.eventsNote.generated(eventSourceNames(record)) :
        copy.eventsNote.claimed(upcomingSourceNames(record), record.upcomingEvents.some((item) => item.source === "catch")),
      rows,
    },
    moments: {title: generated ? copy.momentsTitle.generated : copy.momentsTitle.claimed, tiles: momentsOf(record, kind)},
    reviews: {
      readable: record.reviewSummary.readState === "enabled",
      writable,
      average: verifiedCount > 0 ? average : null,
      countLabel: copy.verifiedCount(verifiedCount),
      unrated: verifiedCount > 0 ? null : reviewCount > 0 ? copy.unrated(reviewCount) : copy.noRating,
      distribution: ([5, 4, 3, 2, 1] as const).map((stars) => {
        const count = record.reviewSummary.distribution[String(stars) as "1"];
        return {stars, count, label: copy.starsRow(stars, count)};
      }),
      policy: !generated ? copy.reviewPolicy.claimed :
        writable ? copy.reviewPolicy.generated : copy.reviewPolicy.generatedBeforeEvent,
      items: record.latestReviews.slice(0, reviewLimit).map((review, index) =>
        reviewView(review, index, titles, generated ? record.identity.name : null, readAt)),
    },
    about: {
      text: record.identity.description,
      formats: record.identity.formats.filter((format) => format.trim()),
      facts: [...record.profile.facts, ...usualFacts(record)]
        .filter((fact) => !internalFactLabels.has(fact.label.trim().toLowerCase()))
        // The place is over the name and Instagram is among the links.
        .filter((fact) => !["location", "instagram"].includes(fact.label.trim().toLowerCase()))
        .filter((fact) => record.reviewSummary.readState === "enabled" || !/(?:rating|review)/iu.test(`${fact.label} ${fact.value}`))
        .slice(0, factLimit),
      host: record.profile.host ? {
        name: record.profile.host.name,
        role: record.profile.host.role,
        initials: catchAvatarInitialsOf(record.profile.host.name),
      } : null,
    },
    claim: generated ? {href: claimHref, pending: record.claim.state === "claimPending", removeHref: reportHref} : null,
    footer: generated ?
      {line: copy.footer.generated(sourceNames), link: copy.footer.generatedLink, href: reportHref} :
      {line: copy.footer.claimed, link: copy.footer.claimedLink, href: "/host/"},
    report: {label: listingRequestCopy.reportLink, href: reportHref},
  };
}

/**
 * The claim flow on /claim/. Listings still carry an in-page `#claim` anchor
 * from the old profile; until they point into /claim/ (CAT-256), link by id.
 */
function claimHrefOf(record: OrganizerPageRecord): string {
  return record.claim.href.startsWith("/claim/") ? record.claim.href :
    `/claim/?listing=${encodeURIComponent(record.organizerId)}`;
}

function eventView(item: OrganizerPageEvent, index: number, kind: OrganizerPageKind, accent: Accent,
  organizerWomenLed: boolean): OrganizerEventView {
  const zone = item.event.timezone ?? defaultZone;
  const start = new Date(item.event.startTime);
  const date = {
    dateTime: dayKey(start, zone),
    day: format(start, zone, {day: "numeric"}),
    month: format(start, zone, {month: "short"}),
    weekday: format(start, zone, {weekday: "short"}),
  };
  const time = format(start, zone, {hour: "numeric", minute: "2-digit", hour12: true});
  const detail = [time, item.event.location].filter(Boolean).join(" · ");
  const day = `${date.weekday} ${date.day} ${date.month}`;
  const shared = {key: `${item.source}-${item.eventId}`, eventId: item.eventId, source: item.source, title: item.event.title,
    date, detail, cardLabel: `${day} · ${time}`, posterLabel: day, place: item.event.location,
    price: item.event.priceLabel, womenLed: item.womenLed === true && !organizerWomenLed, ...formatOf(item.event.activityKind)};
  if (item.source === "external") {
    const free = /^(free|₹\s*0)$/iu.test(item.event.priceLabel.trim());
    const note = free ? copy.registerOn(item.booking.label) : copy.ticketsOn(item.booking.label);
    return {...shared, href: item.booking.url, ground: kind === "generated" ? "paper" : "indigo",
      sourceLabel: item.booking.label, sourceAccent: "indigo", photoUrl: null, note, availability: note,
      action: copy.tickets, actionPrimary: false};
  }
  const {event, booking} = item;
  const capacity = event.capacityLimit > 0;
  const bookable = event.registrationMode !== "closed" && (!capacity || booking.spotsLeft > 0);
  const note = !capacity || event.registrationMode === "closed" ? "" : booking.spotsLeft > 0 ? copy.placesLeftShort(booking.spotsLeft) :
    event.waitlistAvailable ? copy.waitlist : copy.full;
  return {...shared, href: booking.path,
    ground: kind === "generated" ? "paper" : index === 0 ? catchFormatAccentOf(event.activityKind) ?? accent : "paper",
    sourceLabel: copy.onCatch, sourceAccent: "coral", note, photoUrl: event.photoUrl?.trim() || null,
    availability: [note, copy.onCatch].filter(Boolean).join(" · "),
    action: bookable ? copy.book : copy.details, actionPrimary: bookable};
}

function nextUpView(row: OrganizerEventView, item: OrganizerPageEvent, readAt: number): OrganizerNextUpView {
  const zone = item.event.timezone ?? defaultZone;
  const start = new Date(item.event.startTime);
  const days = Math.round((Date.parse(dayKey(start, zone)) - Date.parse(dayKey(new Date(readAt), zone))) / 86_400_000);
  const when = `${row.date.weekday} ${row.date.day} ${row.date.month}, ${format(start, zone, {hour: "numeric", minute: "2-digit", hour12: true})}`;
  return {
    ...row,
    label: copy.nextUp(copy.countdown(days)),
    when: [when, item.event.location.split(",")[0]?.trim()].filter(Boolean).join(" · "),
    meta: [row.price, nextUpNote(row, item)].filter(Boolean).join(" · "),
    nextAction: row.source === "external" ? copy.getTickets : row.action,
  };
}

/** The next event spells out its places ("11 places left"); the calendar rows keep the short form. */
function nextUpNote(row: OrganizerEventView, item: OrganizerPageEvent): string {
  if (item.source !== "catch" || !row.note) return row.note;
  return item.booking.spotsLeft > 0 && row.note === copy.placesLeftShort(item.booking.spotsLeft) ?
    copy.spotsLeft(item.booking.spotsLeft) : row.note;
}

function linksOf(record: OrganizerPageRecord, readAt: number): OrganizerLinkView[] {
  const owner = record.links
    .filter((link) => !link.showUntil || Date.parse(link.showUntil) >= readAt)
    .map((link): OrganizerLinkView => ({
      key: link.id,
      href: link.url,
      title: link.label,
      subtitle: link.subtitle ?? hostOf(link.url),
      pinned: link.pinned,
      social: link.icon === "social" && !link.pinned,
      icon: link.icon ? ownerLinkIconFor(link.icon, link.url) : iconFor(link.url),
      analytics: {eventName: "linkClick", source: "organizer_page", linkId: link.id},
    }))
    .sort((a, b) => Number(b.pinned) - Number(a.pinned));
  if (owner.length) return owner;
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
      pinned: false,
      social: false,
      icon: iconFor(href),
      analytics: {eventName: source.type === "socialProfile" ? "contactClick" : "outboundClick", source: `source_${source.type}`},
    }];
  });
}

function figuresOf(record: OrganizerPageRecord, kind: OrganizerPageKind = organizerPageKind(record)): OrganizerMomentView[] {
  const all = [...record.upcomingEvents, ...record.pastMoments];
  const stats: OrganizerMomentView[] = [];
  const zoneOf = (item: OrganizerPageEvent) => item.event.timezone ?? defaultZone;
  // A generated page counts what it found; a claimed page counts what it has hosted.
  const counted = kind === "generated" ? all : record.pastMoments;
  if (counted.length) {
    const earliest = [...counted].sort((a, b) => Date.parse(a.event.startTime) - Date.parse(b.event.startTime))[0];
    const external = counted.every((item) => item.source === "external") ? eventSourceNames(record) : [];
    stats.push({key: "count", figure: kind === "claimed" && counted.length >= 24 ? "24+" : String(counted.length),
      title: external.length === 1 ? copy.moments.eventsOn(external[0]) : copy.moments.events,
      caption: copy.moments.since(format(new Date(earliest.event.startTime), zoneOf(earliest), {month: "long", year: "numeric"})),
      ground: kind === "generated" ? "paper" : "yellow"});
  }
  const turnout = record.pastMoments.flatMap((item) => item.source === "catch" && item.event.checkedInCount > 0 ?
    [item.event.checkedInCount] : []);
  if (turnout.length) {
    stats.push({key: "turnout", figure: String(Math.round(turnout.reduce((sum, count) => sum + count, 0) / turnout.length)),
      title: copy.moments.average, caption: copy.moments.averageNote, ground: "mint"});
  }
  if (all.length >= 2) {
    const day = mostCommon(all.map((item) => format(new Date(item.event.startTime), zoneOf(item), {weekday: "short"})));
    const time = mostCommon(all.map((item) =>
      format(new Date(item.event.startTime), zoneOf(item), {hour: "numeric", minute: "2-digit", hour12: true})));
    if (day) stats.push({key: "day", figure: day, title: copy.moments.usualDay, caption: time ? copy.moments.starts(time) : undefined, ground: "paper"});
  }
  const prices = all.map((item) => priceOf(item.event.priceLabel)).filter((price): price is number => price !== null);
  if (prices.length >= 2) {
    const low = Math.min(...prices);
    const high = Math.max(...prices);
    const free = prices.filter((price) => price === 0).length * 2 > prices.length;
    stats.push({key: "price", figure: low === high ? priceLabel(low) : `₹${low}–${high.toLocaleString("en-IN")}`,
      title: copy.moments.usualPrice, caption: free ? copy.moments.mostlyFree : undefined, ground: "paper"});
  }
  return stats;
}

function momentsOf(record: OrganizerPageRecord, kind: OrganizerPageKind): OrganizerMomentView[] {
  if (kind === "generated") return [];
  const zoneOf = (item: OrganizerPageEvent) => item.event.timezone ?? defaultZone;
  // The first photo is already the page's cover, so the section shows the rest.
  const hostPhotos = (record.identity.photos ?? []).slice(1).map((photo, index): OrganizerMomentView => ({
    key: `host-photo-${index}`, imageUrl: photo.thumbnailUrl ?? photo.url,
    imageAlt: copy.moments.hostPhotoAlt(record.identity.name, index + 2), ground: "ink"}));
  const eventPhotos = record.pastMoments.flatMap((item): OrganizerMomentView[] => {
    if (item.source !== "catch" || !item.event.photoUrl?.trim()) return [];
    const zone = zoneOf(item);
    return [{key: `photo-${item.eventId}`, title: copy.moments.photoTitle(item.event.title, format(new Date(item.event.startTime), zone, {month: "long"})),
      caption: item.event.checkedInCount > 0 ? copy.moments.went(item.event.checkedInCount) : item.event.location,
      imageUrl: item.event.photoUrl, imageAlt: item.event.title, ground: "ink"}];
  });
  // Every photo the organizer uploaded shows; past events' photos only complete a row.
  const all = [...hostPhotos, ...eventPhotos].slice(0, Math.max(8, hostPhotos.length));
  return eventPhotos.length && all.length > 2 && all.length % 2 ? all.slice(0, -1) : all;
}

/** What their events are usually like, for whatever the page's own facts leave out. */
function usualFacts(record: OrganizerPageRecord): {label: string; value: string}[] {
  const said = record.profile.facts.some((fact) => fact.label.trim().toLowerCase() === "when");
  const figures = new Map(figuresOf(record).map((figure) => [figure.key, figure]));
  const day = figures.get("day");
  const turnout = figures.get("turnout");
  const price = figures.get("price");
  const days: Record<string, string> = {Mon: "Mondays", Tue: "Tuesdays", Wed: "Wednesdays", Thu: "Thursdays", Fri: "Fridays", Sat: "Saturdays", Sun: "Sundays"};
  return [
    ...(day?.figure && !said ? [{label: "When", value: `Mostly ${days[day.figure] ?? day.figure}, ${day.caption?.replace(" starts", "") ?? ""}`.replace(/, $/u, "")}] : []),
    ...(turnout?.figure ? [{label: "How many come", value: `About ${turnout.figure}`}] : []),
    ...(price?.figure ? [{label: "Usual price", value: price.caption && !/^free$/iu.test(price.figure) ? `${price.figure.replace("₹0–", "Free to ₹")}, ${price.caption}` : price.figure}] : []),
  ];
}

function reviewView(review: OrganizerPageReview, index: number, titles: ReadonlyMap<string, string>,
  unclaimedName: string | null, readAt: number): OrganizerReviewView {
  const name = review.isAnonymous ? copy.anonymous : review.reviewerName;
  const event = review.eventId ? titles.get(review.eventId) : undefined;
  return {
    key: review.id ?? `review-${index}`,
    name,
    initials: catchAvatarInitialsOf(name),
    ground: reviewGrounds[[...name].reduce((sum, letter) => sum + (letter.codePointAt(0) ?? 0), 0) % reviewGrounds.length],
    meta: [event, relativeTime(Date.parse(review.createdAt), readAt)].filter(Boolean).join(" · "),
    rating: review.rating,
    ratingLabel: copy.ratingLabel(review.rating),
    verified: review.verificationStatus === "verified",
    body: review.comment,
    ...(review.ownerResponse ? {reply: {author: review.ownerResponse.hostName, text: review.ownerResponse.message, verb: copy.replied}} :
      unclaimedName ? {note: copy.cannotReply(unclaimedName)} : {}),
  };
}

/** The canonical score: the read model averages verified reviews only, and never the unverified ones. */
function averageOf(record: OrganizerPageRecord): string | null {
  const {rating} = record.reviewSummary;
  return rating !== null && Number.isFinite(rating) ? rating.toFixed(1) : null;
}

// The read model names the activity the organiser hosts most; pages built before it did fall back to their events.
function organizerAccent({identity}: OrganizerPageRecord, events: readonly OrganizerPageEvent[]): Accent {
  const named = identity.activityKind ? catchFormatAccentOf(identity.activityKind) : null;
  if (named) return named;
  const accents = events.flatMap((item) => catchFormatAccentOf(item.event.activityKind) ?? []);
  return (mostCommon(accents) as Accent | null) ?? "coral";
}

function organizerFormat({identity}: OrganizerPageRecord, events: readonly OrganizerPageEvent[]): CatchFormat {
  return (identity.activityKind ? catchFormatOf(identity.activityKind) : null) ??
    mostCommon(events.flatMap((item) => catchFormatOf(item.event.activityKind) ?? [])) ?? "games";
}

function formatOf(activityKind: string): {format?: CatchFormat} {
  const format = catchFormatOf(activityKind);
  return format ? {format} : {};
}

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

/** The other sites where the coming events are sold, for the calendar's note. */
function upcomingSourceNames(record: OrganizerPageRecord): string[] {
  return [...new Set(record.upcomingEvents.flatMap((item) => item.source === "external" ? [item.booking.label] : []))];
}

function eventSourceNames(record: OrganizerPageRecord): string[] {
  return [...new Set([...record.upcomingEvents, ...record.pastMoments]
    .flatMap((item) => item.source === "external" ? [item.booking.label] : []))];
}

/** The CatchLegacyIcon for each role an owner can give a link (CAT-254). */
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

const priceLabel = (amount: number) => (amount === 0 ? "Free" : `₹${amount.toLocaleString("en-IN")}`);

function mostCommon<T>(values: readonly T[]): T | null {
  const counts = new Map<T, number>();
  for (const value of values) counts.set(value, (counts.get(value) ?? 0) + 1);
  let best: T | null = null;
  for (const [value, count] of counts) if (best === null || count > (counts.get(best) ?? 0)) best = value;
  return best;
}

function relativeTime(at: number, readAt: number): string {
  if (!Number.isFinite(at)) return "";
  const days = Math.max(0, Math.floor((readAt - at) / 86_400_000));
  if (days < 1) return "today";
  if (days < 7) return days === 1 ? "yesterday" : `${days} days ago`;
  if (days < 30) return Math.floor(days / 7) === 1 ? "1 week ago" : `${Math.floor(days / 7)} weeks ago`;
  if (days < 365) return Math.floor(days / 30) === 1 ? "1 month ago" : `${Math.floor(days / 30)} months ago`;
  return Math.floor(days / 365) === 1 ? "1 year ago" : `${Math.floor(days / 365)} years ago`;
}

/** Day-first dates ("Sun 2 Nov") and 12-hour times ("6:30 AM"), in the event's zone. */
function format(date: Date, timeZone: string, options: Intl.DateTimeFormatOptions): string {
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
