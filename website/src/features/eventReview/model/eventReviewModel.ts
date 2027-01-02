import {monthDayYear, shortWeekday, time, zoneLabel} from "@catch/web-data/dates";
import {interpolateContent as fill} from "@content/interpolate";
import {eventReviewCopy as copy} from "../../../content/eventReview";
import {hostCities, websiteCountries} from "../../../content/markets";
import {formatMinorAmount} from "../../../content/markets/money";
import type {PlaceDetails} from "../../../shared/firebase/firebase";

type Data = Record<string, unknown>;

/** The event as its manager reviews it, from its hostEventSetupViews row. */
export interface ReviewedEvent {
  eventId: string;
  organizerId: string;
  revision: number;
  name: string;
  marketId: string;
  localDate: string;
  localStartTime: string;
  timezone: string;
  startTimeMillis: number;
  durationMinutes: number | null;
  activity: string | null;
  description: string | null;
  venueName: string | null;
  place: {name: string; address: string | null; notes: string | null} | null;
  terms: {capacity: number; priceMinor: number; currency: string; policy: string} | null;
  distanceKm: number | null;
  pace: string | null;
  linkOnly: boolean;
  soldElsewhere: boolean;
  published: boolean;
  canceled: boolean;
  /** What publishing still needs, by id, without the clock. */
  missing: string[];
}

export interface ReviewedOrganizer {
  organizerId: string;
  name: string;
  description: string;
  area: string;
  isOwner: boolean;
  isPublic: boolean;
  /** Brought over from another site and not yet confirmed as theirs. */
  unverified: boolean;
}

const data = (value: unknown): Data => value && typeof value === "object" && !Array.isArray(value) ? value as Data : {};
const text = (value: unknown): string | null => typeof value === "string" && value.trim() ? value : null;
const number = (value: unknown): number | null => typeof value === "number" && Number.isFinite(value) ? value : null;

const idPattern = /^[A-Za-z0-9_-]{1,180}$/u;

/** The event the agent's link names (?eventId=), or null. */
export function reviewEventId(search: string): string | null {
  const id = new URLSearchParams(search).get("eventId");
  return id && idPattern.test(id) ? id : null;
}

export function parseReviewedEvent(row: Data | null): ReviewedEvent | null {
  const summary = data(row?.summary);
  const eventId = text(summary.eventId);
  const organizerId = text(summary.organizerId);
  const revision = number(summary.setupRevision);
  const startTimeMillis = number(summary.startTimeMillis);
  if (!eventId || !organizerId || revision === null || startTimeMillis === null) return null;
  const details = data(summary.eventDetails);
  const end = number(details.endTimeMillis);
  const location = data(details.meetingLocation);
  const terms = data(details.admissionTerms);
  const settings = data(summary.eventSettings);
  const activity = text(data(details.eventFormat).activityKind);
  const covers = activity !== null && distanceActivities.has(activity);
  const {missing} = data(summary.publicationReadiness);
  return {
    eventId, organizerId, revision, startTimeMillis, activity,
    name: text(summary.name) ?? copy.title,
    marketId: text(data(summary.city).marketId) ?? "",
    localDate: text(summary.localDate) ?? "", localStartTime: text(summary.localStartTime) ?? "",
    timezone: text(summary.timezone) ?? "",
    durationMinutes: end === null ? null : Math.round((end - startTimeMillis) / 60_000),
    description: text(details.description),
    venueName: text(details.venueName),
    place: text(location.name) ? {name: text(location.name)!, address: text(location.address), notes: text(location.notes)} : null,
    terms: number(terms.capacityLimit) !== null && number(terms.priceInPaise) !== null && text(terms.currency) ?
      {capacity: number(terms.capacityLimit)!, priceMinor: number(terms.priceInPaise)!, currency: text(terms.currency)!,
        policy: text(terms.cancellationPolicyId) ?? ""} : null,
    // Setup stores 0 km at an easy pace for activities that cover no distance.
    distanceKm: covers ? number(details.distanceKm) : null,
    pace: covers ? text(details.pace) : null,
    linkOnly: settings.listing === "link",
    soldElsewhere: Boolean(settings.externalBooking),
    published: summary.publicationState === "published",
    canceled: summary.status === "cancelled",
    missing: Array.isArray(missing) ? missing.filter((item): item is string => typeof item === "string") : [],
  };
}

const distanceActivities: ReadonlySet<string> = new Set(["socialRun", "running", "walking", "cycling"]);

export function parseReviewedOrganizer(organizerId: string, uid: string, row: Data | null): ReviewedOrganizer | null {
  if (!row) return null;
  return {organizerId, name: text(row.name) ?? copy.organizerFallback, description: text(row.description) ?? "",
    area: text(row.area) ?? "", isOwner: (text(row.ownerUserId) ?? text(row.hostUserId)) === uid,
    isPublic: row.appVisibility === "discoverable", unverified: data(row.importProvenance).verification === "unverified"};
}

/** The hash a details save is fenced by, from the organizer's defaults view. */
export function setupDefaultsHash(row: Data | null): string | null {
  return text(data(row?.view).preferencesHash);
}

/** Whether website booking is open, and the revision its next change is fenced by. */
export function parseBooking(row: Data | null): {open: boolean; revision: number} {
  return {open: row?.publicRegistrationEnabled === true && row.publicRegistrationMode !== "closed",
    revision: number(row?.publicRegistrationRevision) ?? 0};
}

const ownSections: ReadonlySet<string> = new Set(["venue", "organizerVisibility", "plan"]);

/** What is still missing, but for the parts that say so in their own sections. */
export function stillNeeded(missing: readonly string[]): string[] {
  return missing.filter((id) => !ownSections.has(id))
    .map((id) => Object.hasOwn(copy.needs, id) ? copy.needs[id as "duration"] : copy.needs.contract);
}

/** What the event is priced in: its own currency, or its city's before it has a price. */
export function currencyOf({terms, marketId}: ReviewedEvent): string {
  const city = hostCities.find((item) => item.id === marketId);
  return terms?.currency ?? websiteCountries.find((item) => item.isoCode === city?.countryIsoCode.toUpperCase())?.currencyCode ?? "INR";
}

/** Up to two hours in minutes, and longer ones in hours. */
export function lengthText(minutes: number): string {
  const {details} = copy;
  const rest = minutes % 60;
  return minutes < 120 ? fill(details.minutes, {minutes}) : rest === 0 ? fill(details.hours, {hours: minutes / 60}) :
    fill(details.hoursAndMinutes, {hours: Math.floor(minutes / 60), minutes: rest});
}

export interface DetailRow {
  title: string;
  value: string;
}

export function detailRows(event: ReviewedEvent): DetailRow[] {
  const {details} = copy;
  const {terms} = event;
  const rows: DetailRow[] = [
    {title: details.when, value: [whenLabel(event),
      event.durationMinutes === null ? null : lengthText(event.durationMinutes)].filter(Boolean).join(" · ")},
    {title: details.activity, value: event.activity && Object.hasOwn(copy.activities, event.activity) ?
      copy.activities[event.activity as keyof typeof copy.activities] : details.missing},
    {title: details.price, value: !terms ? details.missing : terms.priceMinor === 0 ? details.free :
      formatMinorAmount(terms.priceMinor, terms.currency)},
    {title: details.places, value: terms ? String(terms.capacity) : details.missing},
  ];
  if (terms && terms.priceMinor > 0) {
    rows.push({title: details.refunds, value: Object.hasOwn(copy.refunds, terms.policy) ?
      copy.refunds[terms.policy as keyof typeof copy.refunds] : details.missing});
  }
  if (event.distanceKm !== null && event.pace && Object.hasOwn(copy.pace, event.pace)) {
    rows.push({title: details.distance, value: fill(details.distancePace, {km: event.distanceKm,
      pace: copy.pace[event.pace as keyof typeof copy.pace]})});
  }
  rows.push({title: details.description, value: event.description ?? details.missing});
  return rows;
}

/** The start where the event is, as "Sun 10 Jan 2027, 7:00 AM GMT+5:30". */
export function whenLabel({startTimeMillis, timezone, localDate, localStartTime}: ReviewedEvent): string {
  try {
    return `${shortWeekday(startTimeMillis, timezone)} ${monthDayYear(startTimeMillis, timezone)}, ` +
      `${time(startTimeMillis, timezone)} ${zoneLabel(startTimeMillis, timezone)}`;
  } catch {
    return `${localDate} ${localStartTime}`.trim();
  }
}

/** Where a place search looks first: the event's own city. */
export function searchArea(marketId: string): {countryIsoCode?: "IN" | "NP" | "AU" | "US"; latitude?: number; longitude?: number} {
  const city = hostCities.find((item) => item.id === marketId);
  if (!city) return {};
  const country = (["IN", "NP", "AU", "US"] as const).find((code) => code === city.countryIsoCode.toUpperCase());
  return {...(country ? {countryIsoCode: country} : {}), latitude: city.latitude, longitude: city.longitude};
}

/** A chosen place as the event stores it, keeping the arrival notes already there. */
export function meetingLocation(place: PlaceDetails, fallbackName: string, notes: string | null) {
  return {name: (place.displayName.trim() || fallbackName).slice(0, 240), address: place.formattedAddress.slice(0, 500) || null, placeId: place.placeId, latitude: place.latitude,
    longitude: place.longitude, notes};
}

/** Why a change was refused, from the callable's code and reason. */
export function refusal(error: unknown): {code: string; reason: string} {
  const {code, details} = (error ?? {}) as {code?: unknown; details?: unknown};
  return {code: typeof code === "string" ? code.replace(/^functions\//u, "") : "", reason: text(data(details).reason) ?? ""};
}
