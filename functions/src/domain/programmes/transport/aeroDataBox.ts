const endpoint = "https://api.aerodatabox.com/flights/number";

import {FlightStatusSnapshot, TravelLegFlightStatus,
  normalizeFlightNumber, resolveFlightRecords, snapshotMatches} from
  "./flightIdentity";

export type {FlightStatusSnapshot} from "./flightIdentity";

export type FetchImpl = (
  url: string,
  init: {
    headers: Record<string, string>;
    method?: string;
    body?: string;
    signal?: AbortSignal;
  },
) => Promise<{status: number; json: () => Promise<unknown>}>;

interface MovementTime {
  utc?: string;
}

interface AeroDataBoxFlight {
  number?: string;
  departure?: {airport?: {iata?: string}};
  status?: string | number;
  lastUpdatedUtc?: string;
  arrival?: {
    airport?: {iata?: string};
    terminal?: string;
    baggageBelt?: string;
    scheduledTime?: MovementTime;
    revisedTime?: MovementTime;
    predictedTime?: MovementTime;
    runwayTime?: MovementTime;
  };
}

const statusMap: Record<string, TravelLegFlightStatus> = {
  Expected: "scheduled",
  CheckIn: "scheduled",
  Boarding: "scheduled",
  GateClosed: "scheduled",
  EnRoute: "enroute",
  Departed: "enroute",
  Approaching: "enroute",
  Arrived: "landed",
  Delayed: "delayed",
  Canceled: "cancelled",
  CanceledUncertain: "cancelled",
  Diverted: "diverted",
  Unknown: "unknown",
};

/** The same statuses by number: some pushes carry the enum's value. */
const statusNames = ["Unknown", "Expected", "EnRoute", "CheckIn", "Boarding",
  "GateClosed", "Departed", "Delayed", "Approaching", "Arrived", "Canceled",
  "Diverted", "CanceledUncertain"];

function flightStatus(value: unknown): TravelLegFlightStatus {
  const code = typeof value === "number" ? value :
    typeof value === "string" && /^[0-9]{1,2}$/u.test(value) ?
      Number(value) : null;
  const name = code === null ? value : statusNames[code];
  return typeof name === "string" ? statusMap[name] ?? "unknown" : "unknown";
}

function millis(value: string | undefined): number | null {
  if (typeof value !== "string" || !value) return null;
  const parsed = Date.parse(value);
  return Number.isNaN(parsed) ? null : parsed;
}

/**
 * Fetches one flight-number × local-date status from AeroDataBox.
 * Returns null when the provider has no matching flight; throws on
 * transport or provider failure so callers can schedule a retry.
 */
export async function fetchFlightStatus({
  flightNumber,
  dateLocal,
  scheduledArrivalMillis,
  destinationIata,
  originIata,
  apiKey,
  fetchImpl = fetch,
}: {
  flightNumber: string;
  dateLocal: string;
  scheduledArrivalMillis: number;
  destinationIata: string;
  originIata?: string | null;
  apiKey: string;
  fetchImpl?: FetchImpl;
}): Promise<FlightStatusSnapshot | null> {
  const response = await fetchImpl(
    `${endpoint}/${encodeURIComponent(normalizeFlightNumber(flightNumber))}` +
      `/${encodeURIComponent(dateLocal)}` +
      "?dateLocalRole=Arrival&withAircraftImage=false" +
      "&withLocation=false&withFlightPlan=false",
    {headers: {"X-Api-Key": apiKey}, signal: AbortSignal.timeout(15_000)},
  );
  if (response.status === 204 || response.status === 404) return null;
  if (response.status < 200 || response.status >= 300) {
    throw new Error(
      `AeroDataBox flight status failed with HTTP ${response.status}`);
  }
  const body = await response.json();
  if (!Array.isArray(body)) throw new Error("Invalid flight status response.");
  return resolveFlightRecords(body.map(normalizeAeroFlight).filter(
    (snapshot): snapshot is FlightStatusSnapshot => snapshot !== null &&
      snapshotMatches({flightNumber, originIata: originIata ?? null,
        destinationIata, scheduledArrivalMillis}, snapshot)));
}

/**
 * Normalizes one AeroDataBox flight object (from a status response or a
 * webhook push) into the leg write-back shape. Returns null when the
 * object is not a flight record at all.
 */
export function normalizeAeroFlight(
  flight: AeroDataBoxFlight | undefined,
): FlightStatusSnapshot | null {
  if (!flight || typeof flight !== "object") return null;
  const arrival = flight.arrival;
  if (!arrival || typeof arrival !== "object" ||
      typeof flight.number !== "string") return null;
  const status = flightStatus(flight.status);
  const observed = millis(flight.lastUpdatedUtc);
  if (observed == null) return null;
  return {
    flightNumber: normalizeFlightNumber(flight.number),
    destinationIata: arrival.airport?.iata ?? null,
    originIata: flight.departure?.airport?.iata ?? null,
    status,
    scheduledArrivalMillis: millis(arrival.scheduledTime?.utc),
    estimatedArrivalMillis:
      millis(arrival.revisedTime?.utc) ??
      millis(arrival.predictedTime?.utc) ?? millis(arrival.runwayTime?.utc),
    actualArrivalMillis: status === "landed" ?
      (millis(arrival.runwayTime?.utc) ??
        millis(arrival.revisedTime?.utc)) : null,
    arrivalTerminal: typeof arrival.terminal === "string" ?
      arrival.terminal.slice(0, 8) : null,
    baggageBelt: arrival.baggageBelt ?? null,
    providerUpdatedAtMillis: observed,
  };
}
