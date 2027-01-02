import assert from "node:assert/strict";
import test from "node:test";
import * as admin from "firebase-admin";
import {parseAttestedPayment} from
  "../../payments/attestedPayments/attestedPayment";
import {runCallable} from "../../../platform/callables/callable";
import {FakeFirestore, type FakeData} from
  "../../../platform/testing/programFirestore";
import {deps as walkInDeps, now, request} from
  "../../../platform/testing/programFixtures";
import {createProgramWalkInHandler} from "./doorView";
import {programDoorPaymentSpec} from "./recordProgramDoorPayment";
import {functionEvent} from
  "../../../platform/testing/programFunctionFixture";

const future = now.toMillis() + 86_400_000;

const fn = (patch: FakeData = {}): FakeData => functionEvent({
  programId: "program-1",
  organizerId: "org-1", name: "Dinner", checkInEnabled: true,
  checkedInCount: 0, status: "scheduled", createdAt: now, updatedAt: now,
  revision: 1, ...patch});
const grant = (uid: string, duty: string, functionIds: string[]):
  FakeData => ({organizerId: "org-1", programId: "program-1", uid,
  displayName: "Staff", phoneLastFour: "0000", duties: [{duty,
    pickupPointIds: [], hotelIds: [], functionIds,
    expiresAtMillis: future}], status: "active", createdBy: "manager-1",
  createdAt: now, expiresAt: admin.firestore.Timestamp.fromMillis(future),
  revokedBy: null, revokedAt: null, updatedAt: now, revision: 1});

function store(overrides: Record<string, FakeData> = {}): FakeFirestore {
  return new FakeFirestore({
    "organizers/org-1": {hostUserId: "manager-1", ownerUserId: "manager-1",
      hostUserIds: ["manager-1"], hostProfiles: [],
      locationMarketId: "in-mh-mumbai"},
    "organizerPrograms/program-1": {organizerId: "org-1", kind: "wedding",
      title: "Wedding", timezone: "Asia/Kolkata", status: "active",
      capabilities: [], createdBy: "manager-1", createdAt: now,
      updatedAt: now, revision: 1},
    "events/fn-dinner": fn(),
    "events/fn-brunch": fn({name: "Brunch"}),
    "programFunctionGuests/fn-dinner_g-1": {programId: "program-1",
      organizerId: "org-1", functionId: "fn-dinner", guestId: "g-1",
      attendanceStatus: "checkedIn", partySize: 1, revision: 1},
    "programStaffGrants/program-1__door-1":
      grant("door-1", "functionCheckIn", ["fn-dinner"]),
    "programStaffGrants/program-1__desk-1": grant("desk-1", "hotelDesk", []),
    ...overrides,
  });
}

const cash = {programId: "program-1", functionId: "fn-dinner",
  guestId: "g-1", method: "cash", rail: null, reference: null,
  amountMinor: 120_000, currency: "INR", note: "Two plates",
  clientOperationId: "door-ipad-000000001"};
const run = (db: FakeFirestore, data: FakeData, uid = "door-1") =>
  runCallable(programDoorPaymentSpec({
    firestore: () => db as unknown as FirebaseFirestore.Firestore,
    checkRateLimit: async () => undefined, now: () => now,
  }), request(data, uid));
const payments = (db: FakeFirestore) =>
  [...db.docs.keys()].filter((path) => path.startsWith("guestPayments/"));
const refusal = (code: string) => (error: unknown) =>
  (error as {code?: string}).code === code;

test("door staff record a payment once for a guest on the list", async () => {
  const db = store();
  const first = await run(db, cash);
  const record = parseAttestedPayment(
    db.getDoc(`guestPayments/${first.paymentId}`), first.paymentId);
  assert.equal(record?.status, "received");
  assert.equal(record?.eventId, null);
  assert.equal(record?.note, "Two plates");
  assert.deepEqual(record?.for, {kind: "programDoor",
    programId: "program-1", functionId: "fn-dinner", guestId: "g-1",
    operationId: cash.clientOperationId});
  assert.deepEqual(await run(db, cash), {...first, alreadyRecorded: true});
  assert.equal(payments(db).length, 1);
  await assert.rejects(run(db, {...cash, method: "localTransfer",
    reference: "412345678901"}), {code: "failed-precondition",
    details: {reason: "recordedDifferently"}});
});

test("a walk-in can pay as soon as they are checked in", async () => {
  const db = store();
  const walkIn = await createProgramWalkInHandler(request({
    programId: "program-1", functionId: "fn-dinner", displayName: "Meera",
    occurredAtMillis: now.toMillis(),
    clientOperationId: "walk-in-000000001"}, "door-1"), walkInDeps(db));
  await run(db, {...cash, guestId: walkIn.entityId});
  assert.equal(payments(db).length, 1);
});

test("where everyone is invited, a guest who never answered can pay",
  async () => {
    const guest = (programId: string): FakeData => ({programId,
      organizerId: "org-1", displayName: "Kabir"});
    const db = store({
      "events/fn-dinner": fn({invitationMode: "allGuests"}),
      "programGuests/g-2": guest("program-1"),
      "programGuests/g-other": guest("program-2")});
    const first = await run(db, {...cash, guestId: "g-2"});
    assert.deepEqual(await run(db, {...cash, guestId: "g-2"}),
      {...first, alreadyRecorded: true});
    assert.equal(payments(db).length, 1);
    await assert.rejects(run(db, {...cash, guestId: "g-other",
      clientOperationId: "door-ipad-000000002"}), refusal("not-found"));
    await assert.rejects(run(db, {...cash, guestId: "ghost",
      clientOperationId: "door-ipad-000000003"}), refusal("not-found"));
    assert.equal(payments(db).length, 1);
  });

test("where guests are picked, one without a place on the list can't pay",
  async () => {
    const db = store({
      "events/fn-dinner": fn({invitationMode: "selectedGuests"}),
      "programGuests/g-2": {programId: "program-1", organizerId: "org-1",
        displayName: "Kabir"}});
    await assert.rejects(run(db, {...cash, guestId: "g-2"}),
      refusal("not-found"));
    assert.equal(payments(db).length, 0);
  });

test("other functions, other duties and unlisted guests are refused",
  async () => {
    const db = store();
    await assert.rejects(run(db, {...cash, functionId: "fn-brunch"}),
      refusal("permission-denied"));
    await assert.rejects(run(db, cash, "desk-1"),
      refusal("permission-denied"));
    await assert.rejects(run(db, {...cash, guestId: "g-2"}),
      refusal("not-found"));
    await assert.rejects(run(db, {...cash, functionId: "fn-brunch"},
      "manager-1"), refusal("not-found"));
    await assert.rejects(run(db, {...cash, currency: "USD"}),
      refusal("invalid-argument"));
    assert.equal(payments(db).length, 0);
  });

test("a cancelled function still takes money already handed over",
  async () => {
    const db = store({"events/fn-dinner":
      fn({status: "cancelled"})});
    await run(db, cash);
    assert.equal(payments(db).length, 1);
  });
