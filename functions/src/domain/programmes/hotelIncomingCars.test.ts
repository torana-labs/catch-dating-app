import assert from "node:assert/strict";
import test from "node:test";
import * as admin from "firebase-admin";
import {now} from "../../platform/testing/programFixtures";
import {FakeFirestore, type FakeData} from
  "../../platform/testing/programFirestore";
import {readHotelIncomingCars} from "./hotelIncomingCars";

const ago = (minutes: number) => admin.firestore.Timestamp.fromMillis(
  now.toMillis() - minutes * 60_000);

const trip = (over: FakeData = {}): FakeData => ({
  programId: "program-1", organizerId: "org-1", kind: "guestTransfer",
  pickupPointId: "pickup-1", destinationHotelId: "hotel-1",
  destinationLabel: null, vehicleClassId: "sedan", vendorId: null,
  vendorNameSnapshot: null, plateDisplay: "RJ 27 TA 4471",
  legIds: ["leg-1", "leg-2"], partyIds: [], passengerCount: 3,
  status: "enRoute", departedAt: ago(20), arrivedAt: null,
  notes: "Call the driver", revision: 1,
  dispatchSnapshot: {recordedAt: ago(20),
    vehicleClass: {id: "sedan", label: "Sedan"},
    manifest: [
      {legId: "leg-1", guestId: "guest-1", guestDisplayName: "Rohan Mehra",
        partyId: null, passengers: 2, luggageUnits: 1},
      {legId: "leg-2", guestId: "guest-2", guestDisplayName: "Ritu Kapoor",
        partyId: null, passengers: 1, luggageUnits: 1},
    ]},
  ...over,
});

const pickup = (over: FakeData = {}): FakeData => ({programId: "program-1",
  organizerId: "org-1", label: "Airport, gate 2", ...over});

const read = (docs: Record<string, FakeData>) => readHotelIncomingCars({
  db: new FakeFirestore(docs) as unknown as FirebaseFirestore.Firestore,
  programId: "program-1", organizerId: "org-1", hotelId: "hotel-1",
  nowMillis: now.toMillis(), roomByGuest: new Map([["guest-1", "214"]])});

test("the desk sees who is in each car and which room they go to",
  async () => {
    const cars = await read({"transportTrips/t1": trip(),
      "programPickupPoints/pickup-1": pickup()});
    assert.deepEqual(cars, [{tripId: "t1", plateDisplay: "RJ 27 TA 4471",
      vehicleLabel: "Sedan", pickupLabel: "Airport, gate 2",
      departedAtMillis: ago(20).toMillis(), passengerCount: 3,
      passengers: [
        {displayName: "Rohan Mehra", people: 2, roomLabel: "214"},
        {displayName: "Ritu Kapoor", people: 1, roomLabel: null},
      ]}]);
  });

test("only cars still on their way to this hotel show, first to leave first",
  async () => {
    const cars = await read({
      "transportTrips/later": trip({departedAt: ago(5)}),
      "transportTrips/first": trip({departedAt: ago(40)}),
      "transportTrips/arrived": trip({status: "arrived"}),
      "transportTrips/voided": trip({status: "voided"}),
      "transportTrips/other-hotel": trip({destinationHotelId: "hotel-2"}),
      "transportTrips/other-program": trip({programId: "program-2"}),
      "transportTrips/other-organizer": trip({organizerId: "org-2"}),
      "transportTrips/empty-car": trip({kind: "repositioning"}),
      "transportTrips/forgotten": trip({departedAt: ago(25 * 60)}),
    });
    assert.deepEqual(cars.map((car) => car.tripId), ["first", "later"]);
  });

test("a car without a usable passenger record still shows its head count",
  async () => {
    const legacy = trip();
    delete legacy.dispatchSnapshot;
    const cars = await read({
      "transportTrips/broken": trip({passengerCount: 5}),
      "transportTrips/legacy": legacy,
      "programPickupPoints/pickup-1": pickup({organizerId: "org-2"}),
    });
    assert.deepEqual(cars.map((car) => [car.tripId, car.passengerCount,
      car.passengers.length, car.pickupLabel]),
    [["broken", 5, 0, null], ["legacy", 3, 0, null]]);
  });
