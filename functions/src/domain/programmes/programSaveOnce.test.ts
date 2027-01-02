import assert from "node:assert/strict";
import test from "node:test";
import {FakeFirestore, type FakeData} from
  "../../platform/testing/programFirestore";
import {baseSeed, deps, now, request} from
  "../../platform/testing/programFixtures";
import {upsertProgramGuestGroupHandler} from "./programGuestGroups";
import {upsertProgramGuestHandler, upsertProgramHouseholdHandler} from
  "./programGuests";
import {upsertProgramFunctionHandler, upsertProgramHotelHandler,
  upsertProgramPickupPointHandler, upsertTransportVendorHandler} from
  "./programResources";
import {upsertProgramTravelLegHandler} from "./transport/programTravel";
import {upsertProgramTravelPartyHandler} from
  "./transport/programTravelParties";

const requestId = "save-request-000001";
const code = (expected: string) => (error: unknown) =>
  (error as {code?: string}).code === expected;

const program = {programId: "program-1"};
const saves = [
  {label: "function", folder: "events", idField: "functionId",
    handler: upsertProgramFunctionHandler, rename: {name: "Mehndi lunch"},
    input: {name: "Mehndi", venueName: "The Lawns",
      startsAtMillis: now.toMillis(), endsAtMillis: now.toMillis() + 60_000}},
  {label: "household", folder: "programHouseholds", idField: "householdId",
    handler: upsertProgramHouseholdHandler, rename: {label: "Verma family"},
    input: {label: "Verma", primaryContactName: "Asha Verma",
      memberGuestIds: []}},
  {label: "group", folder: "programGuestGroups", idField: "groupId",
    handler: upsertProgramGuestGroupHandler, rename: {label: "Cousins, all"},
    input: {label: "Cousins", dimension: "relation"}},
  {label: "guest", folder: "programGuests", idField: "guestId",
    handler: upsertProgramGuestHandler, rename: {displayName: "Dev Verma"},
    input: {displayName: "Dev"}},
  {label: "hotel", folder: "programHotels", idField: "hotelId",
    handler: upsertProgramHotelHandler, rename: {name: "The Lake House"},
    input: {name: "The Hill House", address: "1 Demo Road"}},
  {label: "pickup point", folder: "programPickupPoints",
    idField: "pickupPointId", handler: upsertProgramPickupPointHandler,
    rename: {label: "Gate 2"}, input: {kind: "airport", label: "Gate 1"}},
  {label: "journey", folder: "programTravelLegs", idField: "legId",
    handler: upsertProgramTravelLegHandler,
    rename: {destinationLabel: "The Lake House"},
    input: {guestId: "guest-2", kind: "ground", passengers: 1,
      luggageUnits: 0, requiredCapabilities: [], dedicatedVehicle: false,
      destinationLabel: "The Hill House"}},
  {label: "vendor", folder: "transportVendors", idField: "vendorId",
    handler: upsertTransportVendorHandler, rename: {name: "Lake Cabs"},
    input: {name: "Hill Cabs"}, scope: {organizerId: "org-1"}},
];

for (const {label, folder, idField, handler, input, rename,
  scope = program} of saves) {
  const nameField = Object.keys(rename)[0];
  const open = () => {
    const db = new FakeFirestore(baseSeed());
    const count = () => [...db.docs.keys()]
      .filter((path) => path.startsWith(`${folder}/`)).length;
    const before = count();
    return {db, added: () => count() - before,
      save: (extra: FakeData = {}, uid = "manager-1") =>
        handler(request({...scope, ...input, ...extra}, uid),
          deps(db))};
  };

  test(`a new ${label} saved again after a lost answer stays one`,
    async () => {
      const {added, db, save} = open();
      const first = await save({requestId});
      assert.equal(first.alreadyApplied, false);
      assert.deepEqual(await save({requestId}),
        {...first, alreadyApplied: true});
      assert.equal(added(), 1);
      // The next new one, and another person's, are records of their own.
      const next = await save({...rename, requestId: "save-request-000002"});
      assert.notEqual(next.entityId, first.entityId);
      // Only the organizer's managers save vendors.
      if (scope !== program) return;
      db.updateDoc("programStaffGrants/program-1__dispatcher-1", {
        duties: [{duty: "programCoordinator", pickupPointIds: [],
          expiresAtMillis: now.toMillis() + 60_000, hotelIds: []}]});
      const other = await save({...rename, [nameField]: "Third one",
        requestId}, "dispatcher-1");
      assert.notEqual(other.entityId, first.entityId);
      assert.equal(added(), 3);
    });

  test(`two identical saves of a new ${label} at once make one`, async () => {
    const {added, save} = open();
    const [a, b] = await Promise.all([save({requestId}), save({requestId})]);
    assert.equal(a.entityId, b.entityId);
    assert.deepEqual([a.alreadyApplied, b.alreadyApplied].sort(),
      [false, true]);
    assert.equal(added(), 1);
  });

  test(`a ${label} request can't be reused for other details`, async () => {
    const {added, save} = open();
    const first = await save({requestId});
    await assert.rejects(save({...rename, requestId}),
      code("failed-precondition"));
    // An edit names its record; a request id is for a new one.
    await assert.rejects(save({requestId, [idField]: first.entityId,
      expectedRevision: first.revision}), code("invalid-argument"));
    assert.equal(added(), 1);
  });

  test(`a ${label} answer is kept from someone who may not save`, async () => {
    const {db, save} = open();
    if (scope !== program) {
      await save({requestId});
      db.updateDoc("organizers/org-1", {ownerUserId: "other",
        hostUserId: "other", hostUserIds: ["other"], hostProfiles: []});
      await assert.rejects(save({requestId}), code("permission-denied"));
      return;
    }
    const grant = "programStaffGrants/program-1__dispatcher-1";
    db.updateDoc(grant, {duties: [{duty: "programCoordinator",
      expiresAtMillis: now.toMillis() + 60_000, pickupPointIds: [],
      hotelIds: []}]});
    await save({requestId}, "dispatcher-1");
    db.updateDoc(grant, {status: "revoked"});
    await assert.rejects(save({requestId}, "dispatcher-1"),
      code("permission-denied"));
  });

  test(`an app that sends no request id saves a ${label} as before`,
    async () => {
      const {added, db, save} = open();
      await save();
      await save(rename);
      assert.equal(added(), 2);
      assert.equal([...db.docs.keys()]
        .some((path) => path.startsWith("commandReceipts/")), false);
    });
}

test("a new travel party saved again after a lost answer stays one",
  async () => {
    const db = new FakeFirestore(baseSeed());
    const save = (label: string) => upsertProgramTravelPartyHandler(request({
      ...program, legIds: ["leg-1"], dedicatedVehicle: false, label,
      requestId}, "manager-1"), deps(db));
    const first = await save("Sharma car");
    assert.deepEqual(await save("Sharma car"),
      {...first, alreadyApplied: true});
    assert.equal(db.getDoc("programTravelLegs/leg-1")!.partyId,
      first.entityId);
    await assert.rejects(save("Another name"), code("failed-precondition"));
  });
