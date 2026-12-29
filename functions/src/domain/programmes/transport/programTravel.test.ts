import assert from "node:assert/strict";
import test from "node:test";
import {HttpsError} from "firebase-functions/v2/https";
import {baseSeed, deps, request} from
  "../../../platform/testing/programFixtures";
import {FakeFirestore, type FakeData} from
  "../../../platform/testing/programFirestore";
import {upsertProgramTravelLegHandler} from "./programTravel";

const journeys = (db: FakeFirestore) => [...db.docs.keys()]
  .filter((path) => path.startsWith("programTravelLegs/")).length;

function withGuestEntry(patch: FakeData = {}) {
  const seed = baseSeed();
  seed["programTravelLegs/leg-1"] = {
    ...seed["programTravelLegs/leg-1"], source: "formResponse", ...patch,
  };
  return new FakeFirestore(seed);
}

const add = (db: FakeFirestore, data: FakeData = {}) =>
  upsertProgramTravelLegHandler(request({programId: "program-1",
    guestId: "guest-1", kind: "inbound", passengers: 1, luggageUnits: 0,
    requiredCapabilities: [], dedicatedVehicle: false,
    destinationLabel: "Family home", ...data}, "manager-1"), deps(db));

test("a new journey is refused once the guest entered the same one",
  async () => {
    const db = withGuestEntry();
    const before = journeys(db);
    await assert.rejects(add(db), (error: unknown) =>
      error instanceof HttpsError && error.code === "aborted");
    assert.equal(journeys(db), before);
  });

for (const [label, patch, data] of [
  ["another kind of journey", {}, {kind: "outbound"}],
  ["another guest", {}, {guestId: "guest-2"}],
  ["a trip after one that already happened", {readiness: "arrived"}, {}],
] as const) {
  test(`${label} is still added`, async () => {
    const db = withGuestEntry(patch);
    const before = journeys(db);
    await add(db, data);
    assert.equal(journeys(db), before + 1);
  });
}
