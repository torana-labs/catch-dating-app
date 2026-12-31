import {weddingSampleCopy as copy, weddingSampleWorld as world, type WeddingSampleRole, type WeddingSampleViewId} from "@content/weddingsSample";
import type {
  ProgramDriverTripCallableResponse as DriverTrip,
  ProgramFamilyViewCallableResponse as FamilyView,
  ProgramGuestIdStatusCallableResponse as GuestIds,
  ProgramHotelHandoverCallableResponse as HotelHandover,
  ProgramHouseholdRsvpViewCallableResponse as HouseholdView,
  ProgramVendorRunSheetCallableResponse as RunSheet,
} from "../../../shared/firebase/firebase";
import {draftsFromView, foodDraftsFromView, travelDraftsFromView, type FoodDrafts, type ResponseDraft, type TravelDraft} from
  "../../householdRsvp/model/householdRsvpModel";

export type IdCheck = "missing" | "submitted" | "accepted";
type Party = (typeof world.parties)[number];

/** The sample's whole state. Every view below is read from it, so they can never disagree. */
export interface WeddingSampleState {
  /** Where the afternoon is, as a place in copy.moments. */
  moment: number;
  /** Rooms the planner gave out here, by party. */
  rooms: Readonly<Record<string, string>>;
  ids: Readonly<Record<string, IdCheck>>;
  /** What Ritu and Neel's household has replied. */
  household: HouseholdView;
}

/** The household the guest view opens as. */
const householdParty = world.parties[1];
const branding = {color: "marigold" as const, coverImagePath: null, creditLine: world.planner};
const people = (party: Party) => party.guests.length;

function householdAtStart(): HouseholdView {
  return {
    programId: world.programId, programTitle: world.title, timezone: world.timezone,
    householdId: householdParty.id, householdLabel: householdParty.names, messagingConsentGranted: true, branding,
    members: householdParty.guests.map((guest, index) => ({
      guestId: guest.id, displayName: guest.name, foodNeeds: index === 0 ? ["jain" as const] : [],
      functions: world.functions.map((fn) => ({
        functionId: fn.id, name: fn.name, startsAtMillis: fn.starts, endsAtMillis: fn.ends, venueName: fn.venue, dressCode: fn.dress,
        instructions: null, partySize: null, responseNote: null,
        // Neel has still to say whether he is coming to the Haldi.
        rsvpStatus: index === 1 && fn.id === "sample-haldi" ? "pending" as const : "attending" as const,
      })),
      travel: [{
        kind: "inbound" as const, flightNumber: householdParty.flight, carrierCode: "ZZ", originIata: householdParty.iata, destinationIata: "UDR",
        scheduledArrivalAtMillis: householdParty.lands, destinationHotelId: world.hotel.id, destinationLabel: null,
        passengers: people(householdParty), luggageUnits: householdParty.bags,
      }],
    })),
    hotels: [{hotelId: world.hotel.id, name: world.hotel.name}],
  };
}

export function weddingSampleStart(): WeddingSampleState {
  return {
    moment: 0, rooms: {}, household: householdAtStart(),
    ids: Object.fromEntries(world.parties.flatMap((party) => party.guests.map((guest) => [guest.id, guest.idCheck]))),
  };
}

export const momentOf = (state: WeddingSampleState) => copy.moments[state.moment] ?? copy.moments[0];

/** Moves the afternoon on by one moment, for every view at once. */
export function nextMoment(state: WeddingSampleState): WeddingSampleState {
  return {...state, moment: Math.min(state.moment + 1, copy.moments.length - 1)};
}

export function giveRoom(state: WeddingSampleState, partyId: string): WeddingSampleState {
  return {...state, rooms: {...state.rooms, [partyId]: world.spareRoom}};
}

export function setIdCheck(state: WeddingSampleState, guestId: string, check: IdCheck): WeddingSampleState {
  return {...state, ids: {...state.ids, [guestId]: check}};
}

/** The household's reply as sent: its answers, food and travel replace what was there. */
export function withReply(state: WeddingSampleState, reply: {
  responses: ReadonlyMap<string, ResponseDraft>; travel: ReadonlyMap<string, TravelDraft>; food: FoodDrafts; messagingConsent: boolean;
}): WeddingSampleState {
  const responses = [...reply.responses.values()];
  const travel = [...reply.travel.values()];
  return {...state, household: {...state.household, messagingConsentGranted: reply.messagingConsent,
    members: state.household.members.map((member) => ({...member,
      foodNeeds: [...reply.food.get(member.guestId) ?? []],
      functions: member.functions.map((fn) => {
        const answer = responses.find((item) => item.guestId === member.guestId && item.functionId === fn.functionId);
        return answer ? {...fn, rsvpStatus: answer.rsvpStatus, partySize: answer.partySize ?? null, responseNote: answer.responseNote ?? null} : fn;
      }),
      travel: travel.filter((leg) => leg.guestId === member.guestId).map((leg) => ({
        kind: leg.kind, flightNumber: leg.flightNumber ?? null, carrierCode: leg.carrierCode ?? null, originIata: leg.originIata ?? null,
        destinationIata: leg.destinationIata ?? null, scheduledArrivalAtMillis: leg.scheduledArrivalAtMillis ?? null,
        destinationHotelId: leg.destinationHotelId ?? null, destinationLabel: leg.destinationLabel ?? null,
        passengers: leg.passengers ?? 1, luggageUnits: leg.luggageUnits ?? 0,
      })),
    })),
  }};
}

export const householdDrafts = (view: HouseholdView) =>
  ({responses: draftsFromView(view), travel: travelDraftsFromView(view), food: foodDraftsFromView(view)});

export type CarState = "waiting" | "enRoute" | "arrived";

/** The first car leaves before the sample opens; the second leaves once the late flight is in. */
export function carState(state: WeddingSampleState, car: 0 | 1): CarState {
  const [leaves, arrives] = car === 0 ? [0, 1] : [2, 3];
  return state.moment >= arrives ? "arrived" : state.moment >= leaves ? "enRoute" : "waiting";
}

const partiesIn = (car: 0 | 1) => world.parties.filter((party) => party.car === car);
const roomOf = (state: WeddingSampleState, party: Party, guest: Party["guests"][number]) => guest.room ?? state.rooms[party.id] ?? null;
const passengerCount = (car: 0 | 1) => partiesIn(car).reduce((sum, party) => sum + people(party), 0);

export interface PlannerCar {
  id: string; vehicle: string; plate: string; people: number; names: string; state: CarState; left: number; arrived: number;
}
export interface PlannerParty {
  id: string; names: string; flight: string; city: string; lands: number; people: number; landed: boolean; room: string | null; lateMinutes: number;
}
export interface PlannerBoard {
  now: number;
  counts: {landing: number; inTheAir: number; onTheWay: number; atHotel: number};
  late: PlannerParty[];
  noRoom: PlannerParty[];
  idsToCheck: {guestId: string; name: string}[];
  cars: PlannerCar[];
  parties: PlannerParty[];
  haldiComing: boolean;
}

export function plannerBoard(state: WeddingSampleState): PlannerBoard {
  const now = momentOf(state).at;
  const parties = world.parties.map((party): PlannerParty => ({
    id: party.id, names: party.names, flight: party.flight, city: party.city, lands: party.lands, people: people(party),
    landed: party.lands <= now, lateMinutes: party.lateMinutes,
    room: [...new Set(party.guests.map((guest) => roomOf(state, party, guest)))].filter(Boolean).join(", ") || null,
  })).sort((a, b) => a.lands - b.lands);
  const cars = world.cars.map((car, index): PlannerCar => {
    const place = index === 0 ? 0 : 1;
    return {id: car.tripId, vehicle: car.vehicle, plate: car.plate, left: car.left, arrived: car.arrived, people: passengerCount(place),
      names: partiesIn(place).map((party) => party.names).join(", "), state: carState(state, place)};
  });
  const peopleIn = (wanted: CarState) => cars.filter((car) => car.state === wanted).reduce((sum, car) => sum + car.people, 0);
  return {
    now, cars, parties,
    counts: {landing: parties.reduce((sum, party) => sum + party.people, 0),
      inTheAir: parties.filter((party) => !party.landed).reduce((sum, party) => sum + party.people, 0),
      onTheWay: peopleIn("enRoute"), atHotel: peopleIn("arrived")},
    late: parties.filter((party) => party.lateMinutes > 0 && !party.landed),
    noRoom: parties.filter((party) => party.room === null),
    idsToCheck: world.parties.flatMap((party) => party.guests.filter((guest) => state.ids[guest.id] === "submitted")
      .map((guest) => ({guestId: guest.id, name: guest.name}))),
    haldiComing: attending(state.household, "sample-haldi") === state.household.members.length,
  };
}

/** The driver's link: the trip on the road, or the last one made. */
export function driverTrip(state: WeddingSampleState): DriverTrip {
  const place = carState(state, 1) === "waiting" ? 0 : 1;
  const car = world.cars[place];
  return {
    programId: world.programId, tripId: car.tripId, programTitle: world.title, branding,
    status: carState(state, place) === "arrived" ? "arrived" : "enRoute",
    vehicleClassLabel: car.vehicle, plateDisplay: car.plate, pickupLabel: world.airport, destinationLabel: world.hotel.porch,
    departedAtMillis: car.left, passengerCount: passengerCount(place),
    passengers: partiesIn(place).map((party) => ({name: party.guests[0].name, passengers: people(party), luggageUnits: party.bags})),
    expiresAtMillis: world.linkEnds,
  };
}

export function hotelHandover(state: WeddingSampleState): HotelHandover {
  const rooms = new Map<string, {label: string | null; arrives: number; guests: Party["guests"][number][]}>();
  for (const party of world.parties) {
    for (const guest of party.guests) {
      const label = roomOf(state, party, guest);
      const key = label ?? party.id;
      const room = rooms.get(key) ?? {label, arrives: party.lands, guests: []};
      room.guests.push(guest);
      rooms.set(key, room);
    }
  }
  const checks = Object.values(state.ids);
  return {
    programId: world.programId, hotelId: world.hotel.id, hotelName: world.hotel.name, programTitle: world.title, timezone: world.timezone,
    organizerName: world.planner, branding,
    counts: {rooms: [...rooms.values()].filter((room) => room.label !== null).length, guests: checks.length,
      idsAccepted: checks.filter((check) => check === "accepted").length, idsMissing: checks.filter((check) => check === "missing").length},
    rooms: [...rooms.values()].sort((a, b) => Number(a.label ?? Infinity) - Number(b.label ?? Infinity)).map((room) => ({
      roomLabel: room.label, arrivesAtMillis: room.arrives, departsAtMillis: world.leaves,
      guests: room.guests.map((guest) => ({guestId: guest.id, displayName: guest.name,
        idStatus: state.ids[guest.id] === "submitted" ? "pending" as const : state.ids[guest.id] === "accepted" ? "accepted" as const : "missing" as const,
        idKind: null, numberLast4: null, frontUrl: null, backUrl: null, visaUrl: null})),
    })),
    incomingCars: world.cars.flatMap((car, index) => {
      const place = index === 0 ? 0 : 1;
      if (carState(state, place) !== "enRoute") return [];
      return [{tripId: car.tripId, plateDisplay: car.plate, vehicleLabel: car.vehicle, pickupLabel: world.airport, departedAtMillis: car.left,
        passengerCount: passengerCount(place), passengers: partiesIn(place).flatMap((party) => party.guests.map((guest) =>
          ({displayName: guest.name, people: 1, roomLabel: roomOf(state, party, guest)})))}];
    }),
    urlsExpireAtMillis: world.linkEnds, expiresAtMillis: world.linkEnds,
  };
}

export function vendorRunSheet(state: WeddingSampleState): RunSheet {
  return {
    programId: world.programId, vendorId: "sample-vendor", vendorName: world.vendor, programTitle: world.title, timezone: world.timezone, branding,
    functions: world.functions.map((fn) => ({functionId: fn.id, name: fn.name, venueName: fn.venue, startsAtMillis: fn.starts, endsAtMillis: fn.ends})),
    trips: world.cars.flatMap((car, index) => {
      const place = index === 0 ? 0 : 1;
      const status = carState(state, place);
      return status === "waiting" ? [] : [{tripId: car.tripId, status, plateDisplay: car.plate, pickupLabel: world.airport,
        destinationLabel: world.hotel.name, departedAtMillis: car.left, arrivedAtMillis: status === "arrived" ? car.arrived : null,
        passengerCount: passengerCount(place)}];
    }),
    expiresAtMillis: world.linkEnds,
  };
}

export function guestIds(state: WeddingSampleState): GuestIds {
  return {programId: world.programId, programTitle: world.title, householdLabel: householdParty.names, branding,
    members: householdParty.guests.map((guest) => ({guestId: guest.id, displayName: guest.name, status: state.ids[guest.id] ?? "missing"}))};
}

const attending = (view: HouseholdView, functionId: string) =>
  view.members.filter((member) => member.functions.some((fn) => fn.functionId === functionId && fn.rsvpStatus === "attending")).length;
const foodCount = (view: HouseholdView, need: "jain" | "vegan" | "nutAllergy") =>
  view.members.filter((member) => member.foodNeeds?.includes(need)).length;

/** The whole wedding's numbers, moved by what the sample's guest and planner changed. */
export function familyView(state: WeddingSampleState): FamilyView {
  const start = householdAtStart();
  const {family} = world;
  const need = (name: "jain" | "vegan" | "nutAllergy") =>
    ({need: name, guestCount: family[name] + foodCount(state.household, name) - foodCount(start, name)});
  return {
    programId: world.programId, programTitle: world.title, timezone: world.timezone, branding,
    startsAtMillis: world.functions[0].starts, endsAtMillis: world.functions[3].ends, serverTimeMillis: momentOf(state).at,
    guestCount: family.guests, householdCount: family.households, householdsRepliedCount: family.replied,
    functions: world.functions.map((fn) => {
      const change = attending(state.household, fn.id) - attending(start, fn.id);
      return {functionId: fn.id, name: fn.name, startsAtMillis: fn.starts, venueName: fn.venue, invitedCount: fn.invited,
        rsvpAttending: fn.coming + change, rsvpMaybe: fn.maybe, rsvpPending: fn.pending, expectedHeads: fn.coming + change};
    }),
    foodNeeds: [need("jain"), need("vegan"), need("nutAllergy")],
    rooms: {held: family.roomsHeld, assigned: family.roomsGiven + Object.keys(state.rooms).length},
    expiresAtMillis: world.linkEnds,
  };
}

const roles = Object.keys(copy.roles) as WeddingSampleRole[];

/** The view an address opens (#hotel, #guest-reply); the planner's when it names none. */
export function viewForHash(hash: string): WeddingSampleViewId {
  const id = hash.replace(/^#/u, "");
  return id in copy.views ? id as WeddingSampleViewId : "planner";
}

export function roleOfView(view: WeddingSampleViewId): WeddingSampleRole {
  return roles.find((role) => copy.roles[role].views.some((item) => item.id === view)) ?? "planner";
}
