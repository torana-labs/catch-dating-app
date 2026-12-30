import assert from "node:assert/strict";
import test from "node:test";
import * as admin from "firebase-admin";
import {parseAttestedPayment} from
  "../payments/attestedPayments/attestedPayment";
import {runCallable} from "../../platform/callables/callable";
import {FakeFirestore, type FakeData} from
  "../../platform/testing/programFirestore";
import {request} from "../../platform/testing/programFixtures";
import {eventDoorPaymentSpec} from "./recordEventDoorPayment";
import {seededRecords} from "../../platform/testing/storedRecord";

const now = admin.firestore.Timestamp.fromMillis(1_800_000_000_000);
const later = admin.firestore.Timestamp.fromMillis(now.toMillis() + 1e7);

const grant = (uid: string, patch: FakeData = {}): FakeData => ({
  eventId: "event-1", organizerId: "org-riverside", uid,
  displayName: "Kabir", status: "active", role: "checkInOperator",
  permissions: ["viewRoster", "setAttendance"], expiresAt: later, ...patch});

function store(overrides: Record<string, FakeData> = {}): FakeFirestore {
  return new FakeFirestore({
    "events/event-1": {organizerId: "org-riverside", status: "active",
      currency: "INR"},
    "organizers/org-riverside": {hostUserId: "host-1", ownerUserId: "host-1",
      hostUserIds: ["host-1"], hostProfiles: [],
      locationMarketId: "in-mh-mumbai"},
    "eventStaffGrants/event-1__staff-1": grant("staff-1"),
    "eventStaffGrants/event-1__viewer-1": grant("viewer-1",
      {permissions: ["viewRoster"]}),
    "eventStaffGrants/event-1__gone-1": grant("gone-1", {status: "revoked"}),
    "eventAttendees/attendee-asha": {eventId: "event-1",
      organizerId: "org-riverside", displayName: "Asha",
      source: "hostManual", status: "checkedIn", updatedAt: now},
    "eventAttendees/attendee-elsewhere": {eventId: "event-2",
      organizerId: "org-riverside", status: "registered"},
    ...overrides,
  });
}

const transfer = {eventId: "event-1", attendeeId: "attendee-asha",
  method: "localTransfer", rail: null, reference: "412345678901",
  amountMinor: 50_000, currency: "INR", note: null,
  clientOperationId: "door-ipad-000000001"};
const cash = {...transfer, method: "cash", reference: null};

const run = (db: FakeFirestore, data: FakeData, uid = "staff-1") =>
  runCallable(eventDoorPaymentSpec({
    firestore: () => db as unknown as FirebaseFirestore.Firestore,
    checkRateLimit: async () => undefined, now: () => now,
  }), request(data, uid));
const payments = (db: FakeFirestore) =>
  [...db.docs.keys()].filter((path) => path.startsWith("guestPayments/"));
const refusal = (code: string) => (error: unknown) =>
  (error as {code?: string}).code === code;

test("door staff record cash, and the attendee points at it", async () => {
  const db = store();
  const result = await run(db, cash);
  assert.equal(result.alreadyRecorded, false);
  const record = parseAttestedPayment(
    db.getDoc(`guestPayments/${result.paymentId}`), result.paymentId);
  assert.equal(record?.status, "received");
  assert.equal(record?.method, "cash");
  assert.equal(record?.rail, null);
  assert.deepEqual(record?.reference,
    {kind: "paymentRecord", value: result.paymentId});
  assert.equal(record?.eventId, "event-1");
  assert.equal(record?.attestedByUid, "staff-1");
  assert.equal(record?.statementChecked, false);
  const attendee = db.getDoc("eventAttendees/attendee-asha");
  assert.deepEqual(attendee?.payment, {paymentId: result.paymentId,
    method: "cash", confirmation: "hostAttested"});
  assert.equal(attendee?.revenueAmountMinor, 50_000);
  assert.equal(attendee?.revenueSource, null);
  assert.equal(attendee?.status, "checkedIn");
});

test("a transfer names the country's rail and keeps its reference",
  async () => {
    const db = store();
    const result = await run(db, transfer, "host-1");
    const record = db.getDoc(`guestPayments/${result.paymentId}`);
    assert.equal(record?.rail, "upi");
    assert.deepEqual(record?.reference,
      {kind: "transfer", value: "412345678901"});
    assert.equal(result.referenceLooksRight, true);
    const odd = await run(db, {...transfer, reference: "scan-7",
      clientOperationId: "door-ipad-000000002"});
    assert.equal(odd.referenceLooksRight, false);
    const resent = await run(db, {...transfer, reference: "scan-7",
      clientOperationId: "door-ipad-000000002"});
    assert.deepEqual(resent, {...odd, alreadyRecorded: true});
  });

test("a resend records once; the same id with a new amount is refused",
  async () => {
    const db = store();
    const first = await run(db, cash);
    const again = await run(db, cash);
    assert.deepEqual(again, {...first, alreadyRecorded: true});
    assert.equal(payments(db).length, 1);
    await assert.rejects(run(db, {...cash, amountMinor: 60_000}),
      refusal("failed-precondition"));
    assert.equal(db.getDoc(`guestPayments/${first.paymentId}`)?.amountMinor,
      50_000);
  });

test("a second payment keeps the attendee's first pointer and revenue",
  async () => {
    const db = store();
    const first = await run(db, cash);
    await run(db, {...cash, amountMinor: 20_000,
      clientOperationId: "door-ipad-000000002"});
    assert.equal(payments(db).length, 2);
    const attendee = db.getDoc("eventAttendees/attendee-asha");
    assert.equal((attendee?.payment as FakeData).paymentId, first.paymentId);
    assert.equal(attendee?.revenueAmountMinor, 50_000);
  });

test("revenue the organizer imported is left alone", async () => {
  const db = store(seededRecords({"eventAttendees/attendee-asha": {eventId: "event-1",
    organizerId: "org-riverside", status: "registered",
    revenueAmountMinor: 45_000, revenueCurrency: "INR",
    revenueSource: "hostImport"}}));
  const {paymentId} = await run(db, cash);
  const attendee = db.getDoc("eventAttendees/attendee-asha");
  assert.equal((attendee?.payment as FakeData).paymentId, paymentId);
  assert.equal(attendee?.revenueAmountMinor, 45_000);
  assert.equal(attendee?.revenueSource, "hostImport");
});

test("only people who may check guests in record a payment", async () => {
  const db = store();
  for (const uid of ["viewer-1", "gone-1", "stranger-1"]) {
    await assert.rejects(run(db, cash, uid), refusal("permission-denied"));
  }
  assert.equal(payments(db).length, 0);
});

test("a cancelled event or attendee still takes money already handed over",
  async () => {
    const db = store(seededRecords({
      "events/event-1": {organizerId: "org-riverside", status: "cancelled",
        currency: "INR"},
      "eventAttendees/attendee-asha": {eventId: "event-1",
        organizerId: "org-riverside", status: "cancelled"}}));
    await run(db, cash);
    assert.equal(payments(db).length, 1);
    assert.equal(db.getDoc("eventAttendees/attendee-asha")?.status,
      "cancelled");
  });

test("wrong guests, currencies and references are refused", async () => {
  const db = store();
  await assert.rejects(run(db, {...cash, attendeeId: "attendee-elsewhere"}),
    refusal("not-found"));
  await assert.rejects(run(db, {...cash, attendeeId: "attendee-nobody"}),
    refusal("not-found"));
  for (const patch of [{currency: "NPR"}, {reference: "412345678901"},
    {rail: "upi"}]) {
    await assert.rejects(run(db, {...cash, ...patch}),
      refusal("invalid-argument"));
  }
  for (const patch of [{reference: null}, {reference: "   "},
    {rail: "payId"}, {method: "paymentLink"}, {amountMinor: 0}]) {
    await assert.rejects(run(db, {...transfer, ...patch}),
      refusal("invalid-argument"));
  }
  assert.equal(payments(db).length, 0);
});
