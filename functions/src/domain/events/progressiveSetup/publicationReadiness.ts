import {currencyFor} from "../../../platform/locations/marketConfig";
import {assertValidEventItinerary} from "../event_itinerary";
import {HttpsError} from "firebase-functions/v2/https";
import type {EventDocument, OrganizerDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {validateEventDocument} from
  "../../../platform/generated/validators/eventDocument";
import {isEventPolicyTerms, isEventTimeRange, isRuntimeVenueEvent,
  requireConfiguredEvent} from "../configuredEvent";
import {eventDiscoveryProjection} from "../eventDiscoveryProjection";
import {initialPolicyFromTerms} from "../eventPolicy";

export const publicationRequirementIds = ["futureActive", "organizerVisibility",
  "duration", "venue", "format", "description", "admissionTerms",
  "distancePace", "contract"] as const;
export type PublicationRequirement = typeof publicationRequirementIds[number];

/** Visibility changes close registration and invalidate stale enables. */
export function publicationRegistrationPatch(event: EventDocument):
  Partial<EventDocument> {
  const revision = event.publicRegistrationRevision ?? 0;
  if (!Number.isSafeInteger(revision) || revision < 0 ||
      revision >= Number.MAX_SAFE_INTEGER) {
    throw new HttpsError("failed-precondition",
      "Event registration needs review.");
  }
  return {publicRegistrationEnabled: false, publicRegistrationMode: "closed",
    publicRegistrationRevision: revision + 1};
}

/** Placeholder admission for an event whose tickets are sold elsewhere and
 * which never set Catch terms: the published contract needs capacity and a
 * price, and Catch registration stays closed while externalBooking is set.
 */
export function externalBookingTermsPatch(event: EventDocument):
  Partial<EventDocument> {
  if (event.externalBooking === undefined || isEventPolicyTerms(event)) {
    return {};
  }
  const terms = {capacityLimit: 1000, priceInPaise: 0,
    currency: currencyFor({currency: event.currency,
      marketId: event.eventMarketId ??
        event.discoveryMarketId}),
    constraints: event.constraints ?? {minAge: 0, maxAge: 99,
      maxMen: null, maxWomen: null}};
  return {...terms,
    eventPolicy: initialPolicyFromTerms({...event, ...terms} as EventDocument)};
}

/** The provenance a Catch-sold progressive event gets at first publish.
 * Stopgap until the declared event kind lands (#2576): without it the app
 * and the booking callables refuse Catch booking. Tickets sold elsewhere get
 * none, so booking stays on the event's own page.
 */
export function catchNativeOriginPatch(event: EventDocument):
  Partial<EventDocument> {
  if (event.eventOrigin !== undefined || event.externalBooking !== undefined) {
    return {};
  }
  return {eventOrigin: {mode: "catchNative", bookingAuthority: "catch",
    rosterAuthority: "catchProjection", provider: "catch",
    externalEventId: null, externalEventUrl: null,
    sourceExternalEventId: null, adapterVersion: null, connectedAt: null,
    connectedBy: null}};
}

/** Same candidate projection and validation for manager preview and commit. */
export function preparePublishedEventPatch(params: {
  event: EventDocument;
  organizer: OrganizerDocument;
  nowMillis: number;
  timestampFromMillis: (value: number) => FirebaseFirestore.Timestamp;
}): Partial<EventDocument> {
  const {organizer, nowMillis, timestampFromMillis} = params;
  const external = externalBookingTermsPatch(params.event);
  const event = {...params.event, ...external} as EventDocument;
  if (!Number.isSafeInteger(nowMillis) || event.status !== "active" ||
      !Number.isFinite(event.startTime?.toMillis?.()) ||
      event.startTime.toMillis() <= nowMillis ||
      organizer.appVisibility !== "discoverable") {
    throw new HttpsError("failed-precondition",
      "Publishing needs a future active event and visible organizer.");
  }
  const configured = requireConfiguredEvent({
    ...event, description: event.description ?? "",
  });
  assertValidEventItinerary({itinerary: configured.itinerary,
    startTimeMillis: configured.startTime.toMillis(),
    endTimeMillis: configured.endTime.toMillis(),
    eventFormat: configured.eventFormat});
  const patch: Partial<EventDocument> = {
    ...external,
    ...catchNativeOriginPatch(event),
    ...publicationRegistrationPatch(event),
    ...(event.description === undefined ? {description: ""} : {}),
    ...eventDiscoveryProjection({event: configured,
      organizerLocationMarketId: event.eventMarketId}),
    ...(event.firstPublishedAt === undefined ?
      {firstPublishedAt: timestampFromMillis(nowMillis)} : {}),
  };
  if (!validateEventDocument({...event, ...patch,
    publicationState: "published", publicRegistrationEnabled: false,
    publicRegistrationMode: "closed"})) {
    throw new HttpsError("failed-precondition",
      "Complete the event details and admission terms before publishing.");
  }
  return patch;
}

/** Current readiness is advisory: commit rechecks authority and schedule. */
export function eventPublicationReadiness(params:
  Parameters<typeof preparePublishedEventPatch>[0]
): {canPublish: boolean; missing: PublicationRequirement[]} {
  const {event, organizer, nowMillis} = params;
  if (event.publicationState === "published") {
    return {canPublish: false, missing: []};
  }
  const missing: PublicationRequirement[] = [];
  if (event.status !== "active" ||
      !Number.isFinite(event.startTime?.toMillis?.()) ||
      event.startTime.toMillis() <= nowMillis) missing.push("futureActive");
  if (organizer.appVisibility !== "discoverable") {
    missing.push("organizerVisibility");
  }
  if (!isEventTimeRange(event)) missing.push("duration");
  if (!event.meetingLocation || !event.meetingPoint) missing.push("venue");
  if (!event.eventFormat) missing.push("format");
  // Tickets sold elsewhere need no Catch admission terms.
  if (!isEventPolicyTerms(event) && event.externalBooking === undefined) {
    missing.push("admissionTerms");
  }
  if (event.distanceKm === undefined || event.pace === undefined) {
    missing.push("distancePace");
  }
  if (missing.length > 0) return {canPublish: false, missing};
  try {
    preparePublishedEventPatch(params);
    if (!isRuntimeVenueEvent(event)) {
      return {canPublish: false,
        missing: ["venue"]};
    }
    return {canPublish: true, missing: []};
  } catch (error) {
    if (!(error instanceof HttpsError) ||
        !["failed-precondition", "invalid-argument"].includes(error.code)) {
      throw error;
    }
    return {canPublish: false, missing: ["contract"]};
  }
}
