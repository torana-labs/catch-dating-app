import {websiteCities} from "../../content/markets";
import {generatedWebsiteCountries} from "../../content/markets/generated/catalog";
import {generatedPaymentProviders} from "../../shared/payments/generated/paymentsCatalog";
import {matchesJsonSchema} from "../../shared/contracts/jsonSchema";
import {publicEventDisplaySchemas as displaySchemas} from "../../shared/contracts/generated/publicEventDisplaySchemas";
import type {HostListing} from "../../features/organizers/model/types";

type PublicCatchEvent = NonNullable<HostListing["catchEvents"]>[number];
export interface LivePublicCatchEvent {
  organizerId: string;
  event: PublicCatchEvent;
}
/** Whether a payment provider serves the currency's market. Functions own this rule (functions/src/platform/payments/paymentMarkets.ts). */
function opensOrganizerCheckout(currency: string) {
  const countries = generatedWebsiteCountries.filter((country) => country.currencyCode === currency).map((country) => country.isoCode as string);
  return Object.values(generatedPaymentProviders).some((provider) => provider.countries.some((country) => countries.includes(country)));
}

/** Explicit public participation declarations only; rotations is dating framing, so it is never public (CAT-247). */
function publicExperienceActivities(value: unknown): Array<"introductions" | "sharedActivities"> {
  if (!Array.isArray(value) || value.length < 1 || value.length > 3 || new Set(value).size !== value.length ||
    !value.every(item => item === "introductions" || item === "sharedActivities" || item === "rotations")) return [];
  return value.filter((item): item is "introductions" | "sharedActivities" => item !== "rotations");
}

const activityTitles: Record<string, string> = {
  socialRun: "Social run", pickleball: "Pickleball social", padel: "Padel social",
  tennis: "Tennis social", badminton: "Badminton social", pubQuiz: "Pub quiz",
  dinner: "Dinner social", barCrawl: "Bar crawl", singlesMixer: "Singles mixer",
  openActivity: "Hosted event",
};
const record = (value: unknown): Record<string, unknown> | null =>
  value !== null && typeof value === "object" && !Array.isArray(value)
    ? value as Record<string, unknown> : null;
const count = (value: unknown): value is number => Number.isSafeInteger(value) && Number(value) >= 0;
const text = (value: unknown): string => typeof value === "string" ? value : "";
function millis(value: unknown): number | null {
  const timestamp = record(value);
  if (typeof timestamp?.toMillis !== "function") return null;
  try {
    const result: unknown = timestamp.toMillis();
    return typeof result === "number" && Number.isFinite(result) ? result : null;
  } catch { return null; }
}

/** A bounded display projection. Booking rechecks live terms on the server. */
export function projectLivePublicCatchEvent(id: string, raw: unknown,
  now = Date.now()): LivePublicCatchEvent | null {
  const data = record(raw);
  // Filter before reading rich fields: a private draft need not have them.
  if (!data || data.publicationState !== "published" || data.status !== "active") return null;
  const organizerId = text(data.organizerId);
  if (!/^[A-Za-z0-9][A-Za-z0-9_-]{0,179}$/u.test(id) ||
      !/^[A-Za-z0-9][A-Za-z0-9_-]{0,179}$/u.test(organizerId) ||
      data.organizerId && data.organizerId !== data.organizerId) return null;
  const start = millis(data.startTime);
  const end = millis(data.endTime);
  const venue = record(data.meetingLocation);
  const location = text(venue?.name || data.meetingPoint);
  const format = record(data.eventFormat);
  const activityKind = text(format?.activityKind);
  const currency = text(data.currency);
  // The public copy (#1666) leaves out a price hidden until booking opens.
  const price = count(data.priceInPaise) ? data.priceInPaise :
    data.priceHiddenUntilBookingOpens === true ? 0 : null;
  if (start === null || (data.endTime != null && (end === null || end <= start)) || !location ||
      !activityKind || !count(data.capacityLimit) || data.capacityLimit < 1 ||
      !count(data.bookedCount) || price === null ||
      price > 100_000_000 || !/^[A-Z]{3}$/u.test(currency)) return null;
  const timezone = text(data.eventTimezone) || "Asia/Kolkata";
  const city = websiteCities.find((item) => item.id === data.eventMarketId)?.label;
  const policy = record(data.eventPolicy);
  const admission = record(policy?.admission);
  const pricing = record(policy?.pricing);
  const constraints = record(data.constraints);
  const hasValues = (value: unknown) => Object.keys(record(value) ?? {}).length > 0;
  const restricted = (data.crossPathsPairHeldCount ?? 0) !== 0 ||
    (data.crossPathsPairConfirmedCount ?? 0) !== 0 ||
    Object.values(record(data.crossPathsPairHeldCohortCounts) ?? {}).some((value) => value !== 0) ||
    constraints?.maxMen != null || constraints?.maxWomen != null ||
    Boolean(policy && (!admission || !pricing || pricing.basePriceInPaise !== price ||
      admission.format !== "open" || admission.inviteRequired || admission.membershipRequired ||
      admission.manualApprovalRequired || record(admission.privateAccessPolicy)?.mode !== "none" ||
      record(admission.crossPathsPairInventory)?.enabled || admission.balancedRatioPolicy != null ||
      hasValues(admission.cohortCapacityLimits) || hasValues(pricing.cohortAdjustmentsInPaise) ||
      Array.isArray(pricing.demandPricingRules) && pricing.demandPricingRules.length > 0));
  const mode = !restricted && data.publicRegistrationEnabled === true
    ? data.publicRegistrationMode ?? "free" : "closed";
  if (mode !== "closed" && mode !== "free" && mode !== "paid") return null;
  // Paid mode is the server's: it is set only with a ready payment route.
  // The page still checks the currency's market has a checkout provider.
  if (mode === "free" && price !== 0 ||
      mode === "paid" && (price < 100 || !opensOrganizerCheckout(currency))) {
    return null;
  }
  const priceHidden = data.priceHiddenUntilBookingOpens === true &&
    mode === "closed";
  try {
    const dates = new Intl.DateTimeFormat("en-IN", {
      timeZone: timezone, dateStyle: "medium", timeStyle: "short",
    });
    return {organizerId, event: {
      id, role: "Hosted event", title: text(data.name).trim() || text(format?.customActivityLabel).trim() ||
        activityTitles[activityKind] || "Hosted event",
      activityKind, timeline: (end ?? start) >= now ? "upcoming" : "past",
      startTime: new Date(start).toISOString(), endTime: end === null ? null : new Date(end).toISOString(),
      timezone, date: end === null ? dates.format(start) : dates.formatRange(start, end),
      ...(city ? {city} : {}),
      location, locationDetails: text(venue?.notes || data.locationDetails),
      summary: text(data.description), capacityLimit: data.capacityLimit,
      photoUrl: publicPhotoUrl(data),
      ...(publicExperienceActivities(data.catchExperienceActivities).length ? {catchExperienceActivities: publicExperienceActivities(data.catchExperienceActivities)} : {}),
      ...(matchesJsonSchema(data.meetingLocation, displaySchemas.meetingLocation)
        ? {meetingLocation: data.meetingLocation as PublicCatchEvent["meetingLocation"]} : {}),
      // The host's "Guests see the plan" switch covers the running order too.
      ...(data.planVisibleToGuests !== false && matchesJsonSchema(data.itinerary, displaySchemas.itinerary)
        ? {itinerary: data.itinerary as PublicCatchEvent["itinerary"]} : {}),
      ...publicGuestDetails(data, format, admission, constraints),
      ...publicGuestSettings(data, mode),
      registrationAccess: restricted ? "restricted" : mode === "closed" ? "app" : "open",
      bookedCount: data.bookedCount,
      checkedInCount: count(data.checkedInCount) ? data.checkedInCount : 0,
      waitlistedCount: count(data.waitlistedCount) ? data.waitlistedCount : 0,
      publicRegistrationEnabled: mode !== "closed", registrationMode: mode,
      // A price the host hides until booking opens never reaches the page.
      amountPaise: priceHidden ? 0 : price, currency,
      priceLabel: priceHidden ? "" : price === 0 ? "Free" :
        new Intl.NumberFormat("en-IN", {style: "currency", currency,
          maximumFractionDigits: price % 100 === 0 ? 0 : 2})
          .format(price / 100),
    }};
  } catch {
    return null;
  }
}

/** Published artwork uses the ordered gallery, then the legacy cover. Never project storage metadata. */
function publicPhotoUrl(data: Record<string, unknown>): string | null {
  const gallery = Array.isArray(data.eventPhotos) ? data.eventPhotos.map(record) : [];
  const withheldUrls = new Set(gallery.filter((photo) => photo?.moderation &&
    record(photo.moderation)?.status !== "approved").map((photo) => photo?.url));
  const photos = gallery.filter((photo): photo is Record<string, unknown> => Boolean(photo &&
      count(photo.position) && (!photo.moderation || record(photo.moderation)?.status === "approved")))
    .sort((a, b) => Number(a.position) - Number(b.position));
  for (const candidate of [...photos.map((photo) => photo.url), data.photoUrl]) {
    if (withheldUrls.has(candidate) || typeof candidate !== "string" || !matchesJsonSchema(candidate, displaySchemas.photoUrl)) continue;
    try { const url = new URL(candidate); if (url.protocol === "https:" && !url.username && !url.password) return url.href; } catch { /* Omit malformed optional media. */ }
  }
  return null;
}

/** Only the explicitly public guest-note namespace is read from format extensions. */
function publicGuestDetails(data: Record<string, unknown>, format: Record<string, unknown> | null,
  admission: Record<string, unknown> | null, constraints: Record<string, unknown> | null): Partial<PublicCatchEvent> {
  const notes = record(record(format?.activityDetails)?.publicDetails);
  const bounded = (value: unknown) => typeof value === "string" && value.trim().length <= 2000 ? value.trim() : "";
  const min = constraints?.minAge;
  const max = constraints?.maxAge;
  const age = count(min) && count(max) && min <= max && max <= 120
    ? min > 0 && max < 99 ? `Ages ${min}–${max}.` : min > 0 ? `Ages ${min} and over.` : max < 99 ? `Ages ${max} and under.` : "" : "";
  const requirements = [age, bounded(notes?.requirements)].filter(Boolean).join(" ");
  const labels: NonNullable<PublicCatchEvent["admissionLabels"]> = [];
  if (admission?.manualApprovalRequired || admission?.format === "manualApproval") labels.push("approval");
  if (admission?.inviteRequired || admission?.format === "inviteOnly" || record(admission?.privateAccessPolicy)?.mode === "inviteCode") labels.push("invitation");
  if (admission?.membershipRequired || admission?.format === "membersOnly") labels.push("membership");
  const waitlist = record(admission?.waitlistPolicy)?.mode;
  const cancellation = record(record(data.eventPolicy)?.cancellation)?.policyId;
  return {
    ...(requirements ? {requirements} : {}),
    ...(bounded(notes?.accessibility) ? {accessibility: bounded(notes?.accessibility)} : {}),
    ...(bounded(notes?.included) ? {included: bounded(notes?.included)} : {}),
    ...(labels.length ? {admissionLabels: labels} : {}),
    ...(["disabled", "rankedOffer", "broadcastFirstComeFirstServed", "manualReview"].includes(String(waitlist))
      ? {waitlistAvailable: waitlist !== "disabled"} : {}),
    ...(["notApplicable", "flexible", "standard", "strict"].includes(String(cancellation))
      ? {cancellationPolicy: cancellation as PublicCatchEvent["cancellationPolicy"]} : {}),
  };
}

const externalProviders = new Set(["generic", "luma", "eventbrite", "partiful", "posh",
  "bookmyshow", "district", "sortmyscene", "airbnb"]);

/** The host's guest settings: hidden guest list, price hidden until Catch
 * registration opens, and tickets sold elsewhere. Each is left out at its
 * default, so events without them project as before. */
function publicGuestSettings(data: Record<string, unknown>, mode: string): Partial<PublicCatchEvent> {
  const booking = record(data.externalBooking);
  const provider = text(booking?.provider);
  const url = text(booking?.url);
  let external: PublicCatchEvent["externalBooking"] | undefined;
  if (externalProviders.has(provider) && url.startsWith("https://") && url.length <= 2048) {
    try {
      const parsed = new URL(url);
      if (parsed.protocol === "https:" && !parsed.username && !parsed.password) {
        external = {provider: provider as NonNullable<PublicCatchEvent["externalBooking"]>["provider"], url};
      }
    } catch { /* Omit a malformed ticket link. */ }
  }
  return {
    ...(data.showGuestList === false ? {showGuestList: false as const} : {}),
    ...(data.priceHiddenUntilBookingOpens === true && mode === "closed" ? {priceHidden: true as const} : {}),
    ...(external ? {externalBooking: external} : {}),
  };
}
