import assert from "node:assert/strict";
import test from "node:test";
import {FakeFirestore} from "../shared/testing/fakeFirestore";
import {
  claimUserEventScheduleInTransaction,
  releaseUserEventScheduleInTransaction,
} from "./scheduleConflicts";

const startTimeMillis = Date.parse("2026-05-02T01:30:00.000Z");
const endTimeMillis = Date.parse("2026-05-02T03:30:00.000Z");
const booking = (eventId: string) => ({organizerId: "organizer-1", eventId,
  uid: "guest-1", startTimeMillis, endTimeMillis});

test("giving up a place frees the guest's time for another event", async () => {
  const fake = new FakeFirestore();
  const db = fake.asFirestore();
  const claim = (eventId: string) => db.runTransaction((tx) =>
    claimUserEventScheduleInTransaction(tx, db, booking(eventId)));

  await claim("event-1");
  assert.ok(fake.paths("scheduleLocks/").length > 0);
  await assert.rejects(claim("event-2"), /already booked or waitlisted/u);

  await db.runTransaction(async (tx) =>
    releaseUserEventScheduleInTransaction(tx, db, booking("event-1")));
  assert.deepEqual(fake.paths("scheduleLocks/"), []);
  await claim("event-2");
});
