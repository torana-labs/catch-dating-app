import * as admin from "firebase-admin";
import type {ProgramTravelLegDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {nextRevision} from "../../../platform/access/programAuthority";
import {normalizeFlightNumber} from "../transport/flightIdentity";

/**
 * One household-submitted travel block, mirroring the optional `travel`
 * entries on submitProgramHouseholdRsvpCallablePayload. The generated
 * payload type lands with the contract regen; this interface is the
 * domain-local shape so the write path can be tested independently.
 */
export interface RsvpTravelBlockInput {
  guestId: string;
  kind: "inbound" | "outbound" | "ground";
  flightNumber?: string | null;
  carrierCode?: string | null;
  originIata?: string | null;
  destinationIata?: string | null;
  scheduledArrivalAtMillis?: number | null;
  pickupPointId?: string | null;
  destinationHotelId?: string | null;
  destinationLabel?: string | null;
  passengers?: number | null;
  luggageUnits?: number | null;
}

export interface RsvpTravelLegContext {
  programId: string;
  organizerId: string;
  householdId: string;
  now: FirebaseFirestore.Timestamp;
}

/**
 * The id of a journey a household enters first: one per (household, guest,
 * journey kind). When the guest already has a journey, [findGuestJourney]
 * says which one the reply updates instead.
 */
export function rsvpTravelLegId(
  householdId: string,
  guestId: string,
  kind: RsvpTravelBlockInput["kind"],
): string {
  return `rsvp_${householdId}_${guestId}_${kind}`;
}

/** Last block wins per (guestId, kind) inside a single submit. */
export function dedupeTravelBlocks(
  blocks: readonly RsvpTravelBlockInput[] | null | undefined,
): Map<string, RsvpTravelBlockInput> {
  const deduped = new Map<string, RsvpTravelBlockInput>();
  for (const block of blocks ?? []) {
    deduped.set(`${block.guestId}:${block.kind}`, block);
  }
  return deduped;
}

export type RsvpTravelBlockRejection =
  | "missingDestination"
  | "arrivalRequired";

/**
 * Cheap shape checks beyond the payload schema: every leg needs a
 * destination the transport desk can route to, and a scheduled time so
 * dispatch can anchor it. Returns a stable reason or null.
 */
export function rsvpTravelBlockRejection(
  block: RsvpTravelBlockInput,
): RsvpTravelBlockRejection | null {
  if (!block.destinationHotelId && !block.destinationLabel?.trim()) {
    return "missingDestination";
  }
  if (block.scheduledArrivalAtMillis == null) {
    return "arrivalRequired";
  }
  return null;
}

export interface GuestJourney {
  id: string;
  doc: ProgramTravelLegDocument;
}

const SAME_JOURNEY_MILLIS = 12 * 60 * 60 * 1000;

const departed = (leg: ProgramTravelLegDocument) =>
  leg.readiness === "dispatched" || leg.readiness === "arrived";

/** How far apart the two times are, or null when the leg has none. */
function millisApart(block: RsvpTravelBlockInput,
  leg: ProgramTravelLegDocument): number | null {
  const at = leg.scheduledArrivalAt?.toMillis();
  return at === undefined || block.scheduledArrivalAtMillis == null ? null :
    Math.abs(at - block.scheduledArrivalAtMillis);
}

function sameFlight(block: RsvpTravelBlockInput,
  leg: ProgramTravelLegDocument): boolean {
  return !!block.flightNumber && !!leg.flightNumber &&
    normalizeFlightNumber(block.flightNumber) ===
      normalizeFlightNumber(leg.flightNumber);
}

/** Nothing the guest wrote says this is another trip than [leg]. */
function sameJourney(block: RsvpTravelBlockInput,
  leg: ProgramTravelLegDocument): boolean {
  return (!block.flightNumber || !leg.flightNumber ||
      sameFlight(block, leg)) &&
    (millisApart(block, leg) ?? 0) <= SAME_JOURNEY_MILLIS;
}

/**
 * The journey a household's block is about, or null when it is a new one.
 * The guest's own entry comes first. Otherwise it is the organizer's: the one
 * on the same flight, or the nearest in time. A journey that already left only
 * counts when the block describes that same trip.
 */
export function findGuestJourney(
  block: RsvpTravelBlockInput,
  journeys: readonly GuestJourney[],
): GuestJourney | null {
  const candidates = journeys.filter(({doc}) =>
    doc.guestId === block.guestId && doc.kind === block.kind &&
    (doc.source === "formResponse" || !departed(doc) ||
      sameJourney(block, doc)));
  const rank = ({doc}: GuestJourney) => [
    doc.source === "formResponse" ? 0 : 1,
    departed(doc) ? 1 : 0,
    sameFlight(block, doc) ? 0 : 1,
    millisApart(block, doc) ?? Number.MAX_SAFE_INTEGER,
  ];
  return [...candidates].sort((a, b) => {
    const [left, right] = [rank(a), rank(b)];
    const at = left.findIndex((value, index) => value !== right[index]);
    return at < 0 ? a.id.localeCompare(b.id) : left[at] - right[at];
  })[0] ?? null;
}

/**
 * Build the stored leg document for a household block. Planner-owned
 * enrichment (provider fields, party membership, curb observations,
 * vehicle requirements) always survives a household resubmit; the block
 * only owns itinerary fields. New legs default to 1 seat, no luggage,
 * and `formResponse` provenance.
 *
 * The guest never saw a journey the organizer entered, so what they leave out
 * of their first reply keeps the organizer's value unless it is another trip.
 * From then on the journey is theirs, and the reply page shows it to them. A
 * shared car keeps its pickup point and destination: everyone in it must
 * share them.
 */
export function buildRsvpTravelLegDoc(
  block: RsvpTravelBlockInput,
  ctx: RsvpTravelLegContext,
  existing?: ProgramTravelLegDocument,
): ProgramTravelLegDocument {
  const organizers = existing && existing.source !== "formResponse" ?
    existing : undefined;
  const unseen = organizers && sameJourney(block, organizers) ?
    organizers : undefined;
  const route = existing?.partyId ? existing : {
    // Pickup points are ops routing a household form cannot express;
    // keep a planner assignment unless the block names one.
    pickupPointId: block.pickupPointId ?? existing?.pickupPointId ?? null,
    destinationHotelId: block.destinationHotelId ?? null,
    destinationLabel: block.destinationLabel ?? null,
  };
  return {
    programId: ctx.programId,
    organizerId: ctx.organizerId,
    guestId: block.guestId,
    partyId: existing?.partyId ?? null,
    kind: block.kind,
    flightNumber: block.flightNumber ?? unseen?.flightNumber ?? null,
    carrierCode: block.carrierCode ?? unseen?.carrierCode ?? null,
    originIata: block.originIata ?? unseen?.originIata ?? null,
    destinationIata: block.destinationIata ?? unseen?.destinationIata ?? null,
    scheduledArrivalAt: block.scheduledArrivalAtMillis == null ? null :
      admin.firestore.Timestamp.fromMillis(block.scheduledArrivalAtMillis),
    estimatedArrivalAt: existing?.estimatedArrivalAt ?? null,
    actualArrivalAt: existing?.actualArrivalAt ?? null,
    flightStatus: existing?.flightStatus ??
      (block.flightNumber ? "scheduled" : "unknown"),
    flightInstanceId: existing?.flightInstanceId ?? null,
    international: existing?.international ?? null,
    pickupPointId: route.pickupPointId,
    destinationHotelId: route.destinationHotelId,
    destinationLabel: route.destinationLabel,
    readiness: existing?.readiness ?? "expected",
    readyAt: existing?.readyAt ?? null,
    claimedByUid: existing?.claimedByUid ?? null,
    claimedAt: existing?.claimedAt ?? null,
    manualCurbAt: existing?.manualCurbAt ?? null,
    manualCurbNote: existing?.manualCurbNote ?? null,
    passengers: block.passengers ?? organizers?.passengers ?? 1,
    luggageUnits: block.luggageUnits ?? organizers?.luggageUnits ?? 0,
    requiredCapabilities: existing?.requiredCapabilities ?? [],
    dedicatedVehicle: existing?.dedicatedVehicle ?? false,
    source: "formResponse",
    createdAt: existing?.createdAt ?? ctx.now,
    updatedAt: ctx.now,
    revision: nextRevision(existing?.revision ?? 0, ctx.now),
    arrivalTerminal: existing?.arrivalTerminal ?? null,
    flightRefreshedAt: existing?.flightRefreshedAt ?? null,
    flightNextRefreshAt: existing?.flightNextRefreshAt ?? null,
    flightAlertSubscriptionId: existing?.flightAlertSubscriptionId ?? null,
    flightProviderUpdatedAt: existing?.flightProviderUpdatedAt ?? null,
    flightAlertFlightNumber: existing?.flightAlertFlightNumber ?? null,
    flightAlertLease: existing?.flightAlertLease ?? null,
  };
}
