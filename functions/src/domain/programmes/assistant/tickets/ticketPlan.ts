// Turns what the model read on a ticket into the journeys a household is
// asked to confirm. Pure: every rule about whose flight it is, which way it
// goes and whether it is worth asking about is here, not in the prompt.

import {normalizeFlightNumber} from "../../transport/flightIdentity";

const HOUR = 60 * 60 * 1000;
const DAY = 24 * HOUR;
const FLIGHT = /^(?=.*[A-Z])[A-Z0-9]{2,3}[0-9]{1,4}[A-Z]?$/u;
const IATA = /^[A-Z]{3}$/u;

export interface ReadFlight {
  flightNumber: string;
  fromIata: string;
  toIata: string;
  departureDate: string;
  departureTime: string;
  arrivalDate: string;
  arrivalTime: string;
}

export interface TicketReading {
  document: "flightTicket" | "other";
  booking: "confirmed" | "cancelled" | "unclear";
  flights: ReadFlight[];
  passengers: string[];
}

export interface TicketFlight {
  guestId: string;
  kind: "inbound" | "outbound";
  flightNumber: string;
  originIata: string;
  destinationIata: string;
  /** Landing for an arrival, take-off for a departure, as on a leg. */
  scheduledAtMillis: number;
}

export interface TicketHousehold {
  timezone: string;
  startsAtMillis: number;
  endsAtMillis: number;
  members: ReadonlyArray<{guestId: string; displayName: string}>;
  /** Airports the wedding picks guests up from. */
  airports: readonly string[];
}

export type TicketPlan =
  | {kind: "ask"; flights: TicketFlight[]; unmatched: number}
  | {kind: "pass"};

/** A local date and time in [timeZone] as millis, or null when it is none. */
export function localMillis(date: string, time: string,
  timeZone: string): number | null {
  const parts = /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})$/u
    .exec(`${date}T${time}`);
  if (!parts) return null;
  const [year, month, day, hour, minute] = parts.slice(1).map(Number);
  const wall = Date.UTC(year, month - 1, day, hour, minute);
  if (new Date(wall).toISOString().slice(0, 16) !== `${date}T${time}`) {
    return null;
  }
  const shown = (millis: number) => {
    const at = Object.fromEntries(new Intl.DateTimeFormat("en-GB", {timeZone,
      hourCycle: "h23", year: "numeric", month: "2-digit", day: "2-digit",
      hour: "2-digit", minute: "2-digit"}).formatToParts(new Date(millis))
      .map((part) => [part.type, Number(part.value)]));
    return Date.UTC(at.year, at.month - 1, at.day, at.hour, at.minute);
  };
  // Twice, so a clock change between the guess and the answer settles.
  let millis = wall;
  for (let i = 0; i < 2; i++) millis += wall - shown(millis);
  return millis;
}

const TITLES = new Set(["MR", "MRS", "MS", "MISS", "MSTR", "MASTER", "DR",
  "SHRI", "SMT", "ADT", "CHD", "INF"]);

function nameWords(value: string): string[] {
  return value.normalize("NFKD").replace(/\p{M}/gu, "").toUpperCase()
    .split(/[^\p{L}]+/u).filter((word) => word && !TITLES.has(word));
}

/** Same person: every word of the shorter name is in the longer one. */
function sameName(a: string[], b: string[]): boolean {
  const [short, long] = a.length <= b.length ? [a, b] : [b, a];
  return short.length > 0 && short.every((word) => long.includes(word));
}

/** Guests the names belong to; a name that fits two guests fits nobody. */
function matchGuests(passengers: readonly string[],
  members: TicketHousehold["members"]): {guestIds: string[]; unmatched: number} {
  const names = passengers.map(nameWords).filter((words) => words.length);
  // One person's household and one name: the guest's own yes settles it.
  if (members.length === 1 && names.length <= 1) {
    return {guestIds: [members[0].guestId], unmatched: 0};
  }
  const found = names.map((name) => {
    const fits = members.filter((member) =>
      sameName(name, nameWords(member.displayName)));
    return fits.length === 1 ? fits[0].guestId : null;
  });
  const guestIds = found.filter((id): id is string => id !== null);
  // Two names on one guest means one of them is somebody else.
  const once = guestIds.filter((id) =>
    guestIds.indexOf(id) === guestIds.lastIndexOf(id));
  return {guestIds: once, unmatched: names.length - once.length};
}

interface Leg {
  flightNumber: string;
  from: string;
  to: string;
  departs: number;
  lands: number;
}

/** Connections become one journey; a return trip stays two. */
function journeys(legs: Leg[]): Leg[][] {
  const out: Leg[][] = [];
  for (const leg of [...legs].sort((a, b) => a.departs - b.departs)) {
    const open = out[out.length - 1];
    const last = open?.[open.length - 1];
    const wait = last ? leg.departs - last.lands : -1;
    if (last && last.to === leg.from && leg.to !== open[0].from &&
        wait >= 0 && wait <= DAY) {
      open.push(leg);
    } else {
      out.push([leg]);
    }
  }
  return out;
}

/**
 * What to ask the household, or "pass" when a person should look: not a
 * confirmed flight ticket, a name nobody can place, a date that has nothing
 * to do with the wedding, or two journeys the same way.
 */
export function planTicket(reading: TicketReading,
  household: TicketHousehold, nowMillis: number): TicketPlan {
  const pass: TicketPlan = {kind: "pass"};
  if (reading.document !== "flightTicket" ||
      reading.booking !== "confirmed" || !reading.flights.length ||
      reading.flights.length > 8) return pass;
  const legs: Leg[] = [];
  for (const flight of reading.flights) {
    const flightNumber = normalizeFlightNumber(flight.flightNumber);
    const from = flight.fromIata.trim().toUpperCase();
    const to = flight.toIata.trim().toUpperCase();
    // Airports print local time. The wedding's own zone is right for the end
    // that is saved, and near enough to order the rest.
    const departs = localMillis(flight.departureDate, flight.departureTime,
      household.timezone);
    const lands = localMillis(flight.arrivalDate, flight.arrivalTime,
      household.timezone);
    // One unreadable flight can hide which one reaches the wedding.
    if (!FLIGHT.test(flightNumber) || !IATA.test(from) || !IATA.test(to) ||
        from === to || departs === null || lands === null) return pass;
    legs.push({flightNumber, from, to, departs, lands});
  }
  const {guestIds, unmatched} = matchGuests(reading.passengers,
    household.members);
  if (!guestIds.length) return pass;
  const middle = (household.startsAtMillis + household.endsAtMillis) / 2;
  const airport = (iata: string) => household.airports.includes(iata);
  const planned = new Map<TicketFlight["kind"], Omit<TicketFlight, "guestId">>();
  for (const journey of journeys(legs)) {
    const first = journey[0];
    const last = journey[journey.length - 1];
    const inbound = airport(last.to) !== airport(first.from) ?
      airport(last.to) : last.lands <= middle;
    const at = inbound ? last.lands : first.departs;
    const near = inbound ?
      at >= household.startsAtMillis - 30 * DAY &&
        at <= household.endsAtMillis :
      at >= household.startsAtMillis - DAY &&
        at <= household.endsAtMillis + 30 * DAY;
    if (!near || at < nowMillis) continue;
    const kind = inbound ? "inbound" : "outbound";
    if (planned.has(kind)) return pass;
    const leg = inbound ? last : first;
    planned.set(kind, {kind, flightNumber: leg.flightNumber,
      originIata: leg.from, destinationIata: leg.to, scheduledAtMillis: at});
  }
  const flights = [...planned.values()].flatMap((flight) =>
    guestIds.map((guestId) => ({guestId, ...flight})));
  return flights.length && flights.length <= 40 ?
    {kind: "ask", flights, unmatched} : pass;
}
