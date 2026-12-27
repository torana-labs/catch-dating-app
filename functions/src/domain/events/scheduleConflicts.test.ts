import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {FakeFirestore} from "../../platform/testing/fakeFirestore";
import {
  assertNoUserEventScheduleConflict,
  assertOrganizerScheduleFreeInTransaction,
  assertUserScheduleFreeInTransaction,
  assertValidEventTimeRange,
} from "./scheduleConflicts";

const HOUR = 60 * 60 * 1000;
const start = Date.parse("2026-05-02T01:30:00.000Z");
const window = (startHour: number, endHour: number) => ({
  startTimeMillis: start + startHour * HOUR,
  endTimeMillis: start + endHour * HOUR,
});
const event = (startHour: number, endHour: number, status = "active") => ({
  organizerId: "organizer-1", status,
  startTime: Timestamp.fromMillis(start + startHour * HOUR),
  endTime: Timestamp.fromMillis(start + endHour * HOUR),
});
const booking = (eventId: string, status = "signedUp") =>
  ({eventId, uid: "guest-1", status});

/** Checks a guest's time in the booking transaction and before payment. */
async function guestIsFree(seed: Record<string, object>,
  hours: [number, number], eventId = "next") {
  const db = new FakeFirestore(seed as never).asFirestore();
  const params = {uid: "guest-1", eventId, ...window(...hours)};
  const checks = await Promise.allSettled([
    db.runTransaction((tx) =>
      assertUserScheduleFreeInTransaction(tx, db, params)),
    assertNoUserEventScheduleConflict(db, params),
  ]);
  const free = checks.map(({status}) => status === "fulfilled");
  assert.equal(free[0], free[1], "both checks agree");
  return free[0];
}

test("a guest can't hold two places that overlap", async () => {
  const held = (status: string, eventStatus = "active") => ({
    "events/held": event(0, 48, eventStatus),
    "eventBookings/held_guest-1": booking("held", status)});
  for (const status of ["signedUp", "waitlisted", "attended"]) {
    assert.equal(await guestIsFree(held(status), [30, 32]), false, status);
  }
  assert.equal(await guestIsFree(held("signedUp"), [48, 50]), true,
    "starts as the other ends");
  assert.equal(await guestIsFree(held("cancelled"), [30, 32]), true,
    "gave up the place");
  assert.equal(await guestIsFree(held("signedUp", "cancelled"), [30, 32]),
    true, "the event was cancelled");
  assert.equal(await guestIsFree(held("signedUp"), [30, 32], "held"), true,
    "the same event");
});

test("an organizer can't run two events that overlap", async () => {
  const check = (seed: Record<string, object>, eventId = "next") => {
    const db = new FakeFirestore(seed as never).asFirestore();
    return db.runTransaction((tx) =>
      assertOrganizerScheduleFreeInTransaction(tx, db,
        {organizerId: "organizer-1", eventId, ...window(30, 32)}));
  };
  await assert.rejects(check({"events/held": event(0, 48)}),
    /already has an event/u);
  await check({"events/held": event(0, 48)}, "held");
  await check({"events/held": event(0, 48, "cancelled")});
  await check({"events/held": event(32, 34)});
  await check({"events/held": {...event(0, 48), organizerId: "other"}});
});

test("an event lasts up to three days", () => {
  const lasting = (hours: number) => () =>
    assertValidEventTimeRange(start, start + hours * HOUR);
  assert.doesNotThrow(lasting(72));
  assert.throws(lasting(72.1), /longer than 3 days/u);
  assert.throws(lasting(0), /after the start/u);
});

test("a program's functions never block an organizer's events", async () => {
  const db = new FakeFirestore({"events/sangeet":
    {...event(0, 4), publicationState: "program"}} as never).asFirestore();
  await db.runTransaction((tx) => assertOrganizerScheduleFreeInTransaction(
    tx, db, {organizerId: "organizer-1", eventId: "next", ...window(1, 2)}));
});
