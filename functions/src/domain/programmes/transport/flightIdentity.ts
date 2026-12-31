import type {ProgramTravelLegDocument} from
  "../../../platform/generated/firestoreAdminTypes";

export type TravelLegFlightStatus = ProgramTravelLegDocument["flightStatus"];

export interface FlightStatusSnapshot {
  flightNumber: string | null;
  originIata: string | null;
  destinationIata: string | null;
  status: TravelLegFlightStatus;
  scheduledArrivalMillis: number | null;
  estimatedArrivalMillis: number | null;
  actualArrivalMillis: number | null;
  arrivalTerminal: string | null;
  baggageBelt: string | null;
  providerUpdatedAtMillis: number | null;
}

/** A flight number is not an ATC call sign or a person identity. */
export function normalizeFlightNumber(value: string): string {
  return value.replace(/[\s-]+/g, "").toUpperCase();
}

/** Planner-owned identity also fences guest/program changes during polling. */
export function flightIdentity(leg: ProgramTravelLegDocument): string {
  return [leg.programId, leg.guestId, leg.kind,
    flightInstanceKey(leg)].join("|");
}

export function flightInstanceKey(leg: ProgramTravelLegDocument): string {
  return [normalizeFlightNumber(leg.flightNumber ?? ""),
    leg.originIata ?? "", leg.destinationIata ?? "",
    leg.scheduledArrivalAt?.toMillis() ?? ""].join("|");
}

interface PlannedFlight {
  flightNumber: string;
  originIata: string | null;
  destinationIata: string;
  scheduledArrivalMillis: number;
}

/**
 * Whether a provider record is this flight. A diverted record may already
 * name the airport it is heading to instead, so only then the destination is
 * left out; the number, origin and scheduled arrival still have to agree.
 */
export function snapshotMatches(planned: PlannedFlight,
  snapshot: FlightStatusSnapshot): boolean {
  return snapshot.flightNumber ===
      normalizeFlightNumber(planned.flightNumber) &&
    (snapshot.destinationIata === planned.destinationIata ||
      snapshot.status === "diverted") &&
    (!planned.originIata || snapshot.originIata === planned.originIata) &&
    snapshot.scheduledArrivalMillis === planned.scheduledArrivalMillis;
}

export function snapshotMatchesLeg(leg: ProgramTravelLegDocument,
  snapshot: FlightStatusSnapshot): boolean {
  return !!leg.flightNumber && !!leg.destinationIata &&
    leg.scheduledArrivalAt != null && snapshotMatches({
    flightNumber: leg.flightNumber, originIata: leg.originIata,
    destinationIata: leg.destinationIata,
    scheduledArrivalMillis: leg.scheduledArrivalAt.toMillis()}, snapshot);
}

/**
 * The one record to use when several match. A provider may list a diverted
 * flight and its onward leg separately, and the diversion must not be lost
 * between them. Any other tie is reviewed, never settled by array order.
 */
export function resolveFlightRecords(
  records: readonly FlightStatusSnapshot[]): FlightStatusSnapshot | null {
  if (records.length === 1) return records[0];
  const diverted = records.filter((record) => record.status === "diverted");
  return diverted.length === 1 ? diverted[0] : null;
}

/**
 * Only a flight landing at the wedding is tracked. A departure's saved time
 * is its take-off, and a train's number has no letters.
 */
export function isTrackedArrival(
  leg: Pick<ProgramTravelLegDocument, "kind" | "flightNumber">): boolean {
  return leg.kind === "inbound" && /[A-Z]/iu.test(leg.flightNumber ?? "");
}
