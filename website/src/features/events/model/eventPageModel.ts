import {catchFormatOf, type CatchFormat} from "@catch/web-ui";
import {eventPageCopy as copy} from "../../../content/events";
import {publicPageReviewCopy} from "../../../content/publicPages";
import {eventPageHeadings} from "../../../shared/pages/generated/publicPageLayout";
import {followHash} from "../../organizers/model/organizerPageView";
import {activityForKind} from "../../organizers/model/publicDiscovery";
import type {CalendarEvent} from "./eventCalendar";
import {MAX_CHECKOUT_PLACES} from "./checkoutPlaces";
import type {EventPublicPageDocument} from "../../organizers/model/types";
import {publicPageReview, type PublicPageReview} from "../../reviews/ui/PublicPageReviewRow";

/**
 * What one event page renders: the eventPublicPage read model without its
 * build stamps or today's organizer listing. Functions keep it to public
 * fields with the dating framing removed (CAT-247).
 */
export type EventPageData = Omit<EventPublicPageDocument, "builtAt" | "contentHash" | "listing">;
type CatchItem = Extract<EventPageData["item"], {source: "catch"}>;
type CatchEvent = CatchItem["event"];

export interface EventPageGoodToKnow {
  key: "included" | "bring" | "accessibility" | "cancellation" | "joining";
  label: string;
  body: string;
}

export interface EventPageStep {
  title: string;
  body?: string;
  marker: string;
  tag?: string;
}

export interface EventPageMoreEvent {
  href: string;
  title: string;
  /** The date tile, or null for an event in no known time zone. */
  date: {month: string; day: string} | null;
  detail: string;
  price: string;
  format: CatchFormat;
  /** "Tickets on Luma", when another site sells it; null for one booked here. */
  soldOn: string | null;
}

export type EventPageBooking =
  | {kind: "catch"; eventId: string}
  | {kind: "external"; url: string; label: string};

/** What the booking card says beside its start button. */
export interface EventBookingTerms {
  /** The places a guest can choose at the listed price; null where the event sells none here, hides its price or picks its guests. */
  sale: {unitAmountPaise: number; currency: string; maxPlaces: number} | null;
  /** The refund rule in one line, or null for an event with no paid terms. */
  refund: string | null;
}

/**
 * Every section's content, or null (an empty list) where the event has
 * nothing to show. Each fact has one home, as
 * contracts/catalogs/public_page_layout.json sets.
 */
export interface EventPageView {
  eventId: string;
  path: string;
  title: string;
  /** The activity ("Social run"), over the title. */
  kicker: string;
  /** The host, or their organizer, declared it women-led. */
  womenLed: boolean;
  /** The system format the heading, markers and date tiles take; games when the activity has none yet. */
  format: CatchFormat;
  photo: {url: string; alt: string} | null;
  /** Set once the event is cancelled or over: the page then leads with what comes next and takes no bookings. */
  status: {kind: "cancelled" | "ended"; title: string; body: string | null} | null;
  organizer: {name: string; path: string; logoUrl?: string; verified: boolean; rating: string | null};
  when: {value: string; note?: string};
  where: {value: string; note?: string};
  /** The organizer's words, a paragraph each; the first one leads. */
  description: string[];
  /** Coming on your own: a heading in the activity's words, and what the host does. */
  welcome: {heading: string; moments: Array<{title: string; body: string}>} | null;
  plan: {title: string; steps: EventPageStep[]} | null;
  /** The place again, where a guest looks for it on the day, with how to find the door. */
  gettingThere: {
    place: {value: string; note?: string};
    note: string | null;
    mapsHref: string;
    map: {latitude: number; longitude: number; alt: string} | null;
  };
  goodToKnow: EventPageGoodToKnow[];
  /** How many are going, or null where nobody is yet or the host hides it. */
  going: number | null;
  reviews: PublicPageReview[];
  /** What Unverified means, when a review here is marked so. */
  reviewsNote: string | null;
  more: EventPageMoreEvent[];
  /** Follow, on the organizer's page; the count shows once it says something. */
  follow: {href: string; label: string; followers: string | null};
  /** What the booking card and the phone's bar say. note: what an early-bird price does next. */
  price: {label: string; unit?: string; note?: string; places: string | null; when: string};
  booking: EventPageBooking;
  /** A Catch event's booking terms; null for one sold elsewhere. */
  terms: EventBookingTerms | null;
  /** The event for a booked guest's calendar; null without a start time. */
  calendar: CalendarEvent | null;
}

export function buildEventPageView(page: EventPageData, now: number = Date.now()): EventPageView {
  const {item, organizer} = page;
  const event = item.event;
  const catchEvent = item.source === "catch" ? item.event : null;
  const zone = validZone(event.timezone);
  const start = zone ? zonedParts(event.startTime, zone) : null;
  const end = zone && event.endTime ? zonedParts(event.endTime, zone) : null;
  const photo = catchEvent?.photoUrl?.trim();
  const status = statusFor(page, now);
  const format = catchFormatOf(event.activityKind) ?? "games";
  // The host's guest settings on a Catch event: tickets sold elsewhere, and a
  // price hidden until Catch registration opens.
  const sellsElsewhere = catchEvent?.externalBooking ?
    {url: catchEvent.externalBooking.url,
      label: copy.ticketPlatforms[catchEvent.externalBooking.provider] ?? copy.ticketPlatforms.generic} : null;
  const reviews = page.reviews.map((review, index) => publicPageReview(review, index));
  const welcome = (catchEvent?.catchExperienceActivities ?? []).map((activity) => copy.welcome[activity]);
  const booking: EventPageBooking = item.source === "external" ?
    {kind: "external", url: item.booking.url, label: item.booking.label} :
    sellsElsewhere ? {kind: "external", ...sellsElsewhere} : {kind: "catch", eventId: page.eventId};
  return {
    eventId: page.eventId,
    path: page.path,
    title: event.title,
    kicker: activityForKind(event.activityKind).label,
    womenLed: item.womenLed === true,
    format,
    photo: photo ? {url: photo, alt: copy.photoAlt(event.title)} : null,
    status,
    organizer: {
      name: organizer.name, path: organizer.path, logoUrl: organizer.logo.imageUrl, verified: organizer.verified,
      rating: organizer.rating !== null && organizer.reviewCount > 0 ?
        copy.rating(organizer.rating.toFixed(1), organizer.reviewCount) : null,
    },
    when: start ? {value: dayLabel(start), note: timeRange(start, end)} : {value: event.date},
    where: placeFact(event.location, catchEvent?.meetingLocation),
    description: event.summary.split(/\n\s*\n/u).map((part) => part.trim()).filter(Boolean),
    welcome: welcome.length ? {heading: eventPageHeadings.welcome[welcomeFor(event.activityKind)], moments: welcome} : null,
    plan: catchEvent ? planFor(catchEvent, start) : null,
    gettingThere: gettingThereFor(page),
    goodToKnow: goodToKnowFor(page),
    going: goingFor(page),
    reviews,
    reviewsNote: reviews.some((review) => !review.verified) ? publicPageReviewCopy.unverifiedNote : null,
    // The record lists the organizer's coming events, which can hold this one.
    more: page.moreEvents.filter((card) => card.eventId !== page.eventId).slice(0, moreEventsShown).map((card) => {
      const cardStart = zone ? zonedParts(card.startTime, zone) : null;
      return {
        href: card.path,
        title: card.title,
        date: cardStart ? {month: cardStart.month, day: cardStart.day} : null,
        detail: [cardStart ? `${cardStart.weekday}, ${clock(cardStart, true)}` : card.date, placeFact(card.location).value]
          .filter(Boolean).join(" · "),
        price: card.priceLabel,
        format: catchFormatOf(card.activityKind) ?? format,
        soldOn: card.booking.kind === "external" ? copy.ticketsOn(card.booking.label) : null,
      };
    }),
    follow: {
      href: `${organizer.path}${followHash}`,
      label: copy.follow.actionLabel(organizer.name),
      followers: organizer.followerCount >= followersWorthSaying ? copy.follow.followers(organizer.followerCount) : null,
    },
    price: {
      label: catchEvent?.priceHidden ? copy.priceHidden : event.priceLabel,
      ...(booking.kind === "catch" && !catchEvent?.priceHidden && (catchEvent?.amountPaise ?? 0) > 0 ?
        {unit: copy.perPlace} : {}),
      ...(booking.kind === "catch" && catchEvent?.priceRises ? {note: copy.priceRises} : {}),
      places: placesFor(page),
      when: start ? `${dayLabel(start)}, ${clock(start, true)}` : event.date,
    },
    booking,
    terms: catchEvent && booking.kind === "catch" ? {sale: saleFor(page, catchEvent), refund: refundFor(page)} : null,
    calendar: calendarFor(page),
  };
}

/** The listed price a guest multiplies by their places. Checkout still quotes the amount, such as a member's price. */
function saleFor({capacity}: EventPageData, event: CatchEvent): EventBookingTerms["sale"] {
  if (event.registrationMode !== "paid" || event.priceHidden || !event.amountPaise || !event.currency ||
    capacity.state === "full" || (event.admissionLabels ?? []).length) return null;
  const left = capacity.state === "external" ? null : capacity.spotsLeft;
  return {unitAmountPaise: event.amountPaise, currency: event.currency, maxPlaces: Math.max(1, Math.min(MAX_CHECKOUT_PLACES, left ?? MAX_CHECKOUT_PLACES))};
}

/** The cancellation policy's refund rule; null where the event has no paid terms, or is called off. */
function refundFor(page: EventPageData): string | null {
  const policy = page.item.source === "catch" ? page.item.event.cancellationPolicy : undefined;
  return policy && policy !== "notApplicable" && !page.cancelled ? copy.cancellation[policy] : null;
}

function calendarFor(page: EventPageData): CalendarEvent | null {
  const {event} = page.item;
  const startMillis = Date.parse(event.startTime);
  if (!Number.isFinite(startMillis)) return null;
  const endMillis = Date.parse(event.endTime ?? "");
  const meeting = page.item.source === "catch" ? page.item.event.meetingLocation : undefined;
  const location = meeting ? [meeting.name, meeting.address?.trim()].filter(Boolean).join(", ") : event.location.trim();
  return {eventId: page.eventId, title: event.title, startMillis, endMillis: Number.isFinite(endMillis) ? endMillis : null,
    location: location || null, timeZone: validZone(event.timezone)};
}

/** The app shows as many; the organizer's page has the rest. */
const moreEventsShown = 3;

/** Fewer followers than this says more about a new page than about the organizer. */
const followersWorthSaying = 25;

/**
 * What nobody does alone at this kind of event. The app picks the heading the
 * same way (_welcomeTitle in event_page_state.dart).
 */
function welcomeFor(activityKind: string): keyof typeof eventPageHeadings.welcome {
  const format = catchFormatOf(activityKind);
  if (format === "run") return "running";
  if (format === "courts") return "playing";
  return format === "dinner" || format === "games" ? "seated" : "other";
}

function statusFor(page: EventPageData, now: number): EventPageView["status"] {
  if (page.cancelled === true) return {kind: "cancelled", ...copy.status.cancelled};
  const {startTime, endTime} = page.item.event;
  const end = Date.parse(endTime ?? startTime);
  return Number.isFinite(end) && end < now ? {kind: "ended", title: copy.status.ended, body: null} : null;
}

/** "13 places left", "Full", or null where nobody counts them. */
function placesFor({capacity, item}: EventPageData): string | null {
  if (capacity.state === "external" || (item.source === "catch" && item.event.externalBooking)) return null;
  if (capacity.state === "full") return copy.full;
  return capacity.spotsLeft === null ? null : copy.placesLeft(capacity.spotsLeft);
}

function planFor(event: CatchEvent, start: ZonedParts | null): EventPageView["plan"] {
  const itinerary = event.itinerary ?? [];
  if (!itinerary.length) return null;
  const startMillis = Date.parse(event.startTime);
  return {
    title: start ? eventPageHeadings.plan[partOfDay(start.hour24)] : copy.planUndated,
    steps: itinerary.map((step) => {
      const at = start && Number.isFinite(startMillis) ?
        zonedParts(new Date(startMillis + step.offsetMinutes * 60_000).toISOString(), start.zone) : null;
      const distance = step.routeDistanceMeters ? kilometers(step.routeDistanceMeters) : null;
      return {
        title: step.title,
        ...(step.description?.trim() ? {body: step.description} : {}),
        marker: at ? clock(at, false) : copy.offset(step.offsetMinutes),
        ...(distance ? {tag: copy.distance(distance)} : {}),
      };
    }),
  };
}

function gettingThereFor(page: EventPageData): EventPageView["gettingThere"] {
  const {item} = page;
  const meeting = item.source === "catch" ? item.event.meetingLocation : undefined;
  const details = item.event.locationDetails?.trim();
  const place = meeting ? [meeting.name, meeting.address?.trim()].filter(Boolean).join(", ") : item.event.location;
  const note = meeting?.notes?.trim() || details ||
    (item.source === "external" ? copy.gettingThere.externalNote(item.booking.label) : null);
  return {
    place: placeFact(item.event.location, meeting),
    note,
    mapsHref: meeting ? mapsHref(`${meeting.latitude},${meeting.longitude}`, meeting.placeId) : mapsHref(item.event.location),
    map: meeting ? {latitude: meeting.latitude, longitude: meeting.longitude, alt: copy.gettingThere.mapAlt(place)} : null,
  };
}

function goodToKnowFor(page: EventPageData): EventPageGoodToKnow[] {
  const event = page.item.event;
  const refund = refundFor(page);
  const included = page.item.source === "catch" ? page.item.event.included?.trim() : undefined;
  const joining = page.item.source === "catch" ? (page.item.event.admissionLabels ?? []).map((label) => copy.joining[label]) : [];
  const items: Array<EventPageGoodToKnow | null> = [
    included ? {key: "included", label: copy.goodToKnow.included, body: included} : null,
    event.requirements?.trim() ? {key: "bring", label: copy.goodToKnow.bring, body: event.requirements.trim()} : null,
    event.accessibility?.trim() ? {key: "accessibility", label: copy.goodToKnow.accessibility, body: event.accessibility.trim()} : null,
    // A free event has no paid cancellation terms to state, and a called-off one refunds everyone.
    refund ? {key: "cancellation", label: copy.goodToKnow.cancellation, body: refund} : null,
    joining.length ? {key: "joining", label: copy.goodToKnow.joining, body: joining.join(" ")} : null,
  ];
  return items.filter((entry): entry is EventPageGoodToKnow => entry !== null);
}

function goingFor(page: EventPageData): number | null {
  const {capacity, item} = page;
  // The host can hide who else is going, and nobody booked yet is nothing to show.
  if (item.source === "catch" && item.event.showGuestList === false) return null;
  return capacity.state === "external" ? null : capacity.bookedCount || null;
}

/** A place name and its area, from the meeting point or the first part of the location. */
function placeFact(location: string, meeting?: {name: string; address?: string | null}): {value: string; note?: string} {
  const meetingName = meeting?.name.trim();
  const address = meeting?.address?.trim();
  if (meetingName && address && address !== meetingName) return {value: meetingName, note: address};
  if (meetingName && meetingName !== location.trim()) return {value: meetingName, note: location};
  const [name, ...rest] = location.split(",").map((part) => part.trim()).filter(Boolean);
  return rest.length ? {value: name, note: rest.join(", ")} : {value: location};
}

function mapsHref(query: string, placeId?: string | null): string {
  const params = new URLSearchParams({api: "1", query});
  if (placeId) params.set("query_place_id", placeId);
  return `https://www.google.com/maps/search/?${params.toString()}`;
}

interface ZonedParts {
  zone: string;
  weekday: string;
  day: string;
  month: string;
  hour24: number;
  hour: string;
  minute: string;
  period: string;
  dateKey: string;
}

function validZone(zone: string | undefined): string | null {
  if (!zone) return null;
  try {
    new Intl.DateTimeFormat("en-US", {timeZone: zone});
    return zone;
  } catch {
    return null;
  }
}

// Assembled from parts so server and browser render the same characters.
function zonedParts(iso: string, zone: string): ZonedParts | null {
  const millis = Date.parse(iso);
  if (!Number.isFinite(millis)) return null;
  const parts = Object.fromEntries(new Intl.DateTimeFormat("en-US", {
    timeZone: zone, weekday: "short", day: "numeric", month: "short", year: "numeric",
    hour: "numeric", minute: "2-digit", hourCycle: "h23",
  }).formatToParts(new Date(millis)).map((part) => [part.type, part.value]));
  const hour24 = Number(parts.hour) % 24;
  return {
    zone, weekday: parts.weekday, day: parts.day, month: parts.month, hour24,
    hour: String(hour24 % 12 || 12), minute: parts.minute, period: hour24 < 12 ? "AM" : "PM",
    dateKey: `${parts.year}-${parts.month}-${parts.day}`,
  };
}

/** "Sun 23 Nov" */
function dayLabel(parts: ZonedParts): string {
  return `${parts.weekday} ${parts.day} ${parts.month}`;
}

/** "5:45 AM", or "5:45" without the period. */
function clock(parts: ZonedParts, withPeriod: boolean): string {
  return withPeriod ? `${parts.hour}:${parts.minute} ${parts.period}` : `${parts.hour}:${parts.minute}`;
}

/** "5:45 to 8:30 AM", "11:00 AM to 1:00 PM", or the start alone. */
function timeRange(start: ZonedParts, end: ZonedParts | null): string {
  if (!end) return clock(start, true);
  if (end.dateKey !== start.dateKey) return copy.timeRange(clock(start, true), `${dayLabel(end)}, ${clock(end, true)}`);
  return copy.timeRange(clock(start, start.period !== end.period), clock(end, true));
}

function partOfDay(hour: number): "morning" | "afternoon" | "evening" {
  return hour < 12 ? "morning" : hour < 17 ? "afternoon" : "evening";
}

function kilometers(metres: number): string {
  const value = metres / 1000;
  return Number.isInteger(value) ? String(value) : value.toFixed(1);
}

