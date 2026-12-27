import assert from "node:assert/strict";
import {test} from "node:test";
import type {FakeFirestore} from "../../platform/testing/fakeFirestore";
import {readEventGuestReport} from "./eventGuestReport";
import {AFTER_END, attendee, BEFORE_END, checkedIn, EVENT, eventWithGuests,
  MANAGER, ORGANIZER, recordNoShow, STARTS} from
  "./eventGuestReportTestFixtures";

const read = (db: FakeFirestore, nowMillis: number, actorUid = MANAGER) =>
  readEventGuestReport(db.asFirestore(),
    {actorUid, organizerId: ORGANIZER, eventId: EVENT, nowMillis});

const statuses = async (db: FakeFirestore, now: number) =>
  Object.fromEntries((await read(db, now)).guests.map((guest) =>
    [guest.attendeeId, guest.status]));

test("an unmarked guest is unresolved, and a no-show only once recorded",
  async () => {
    const db = eventWithGuests({came: checkedIn(), left: attendee(),
      unmarked: attendee()});
    const during = await read(db, BEFORE_END);
    assert.equal(during.event.isOver, false);
    assert.deepEqual([during.totals.noShow, during.totals.unresolved],
      [0, 2]);

    const after = await read(db, AFTER_END);
    assert.equal(after.event.isOver, true);
    assert.deepEqual([after.totals.noShow, after.totals.unresolved], [0, 2]);

    await recordNoShow(db, "left");
    const closed = await read(db, AFTER_END + 1);
    assert.deepEqual([closed.totals.checkedIn, closed.totals.noShow,
      closed.totals.unresolved, closed.totals.guests], [1, 1, 1, 3]);
    assert.deepEqual(await statuses(db, AFTER_END + 1),
      {came: "checked_in", left: "no_show", unmarked: "unresolved"});
  });

test("walk-ins and imported guests count without a booking or a profile",
  async () => {
    const db = eventWithGuests({
      walkin: checkedIn({source: "hostManual", displayName: "Ravi Sample",
        partySize: 3}),
      imported: attendee({partySize: 2}),
      waiting: attendee({status: "waitlisted", partySize: 4}),
      asked: attendee({status: "invited"}),
      dropped: attendee({status: "cancelled"}),
    });
    const {totals, guests, event} = await read(db, AFTER_END);
    assert.deepEqual(totals, {guests: 2, places: 5, checkedIn: 1, noShow: 0,
      unresolved: 1, waitlisted: 1, invited: 1, cancelled: 1});
    assert.equal(event.name, "Harbor Lane Run");
    assert.deepEqual(guests.find((guest) => guest.attendeeId === "walkin"),
      {attendeeId: "walkin", name: "Ravi Sample", status: "checked_in",
        partySize: 3, guestNames: [], ticketType: null, source: "hostManual",
        registeredAtMillis: STARTS - 1000, waitlistedAtMillis: null,
        checkedInAtMillis: STARTS + 30_000, cancelledAtMillis: null});
  });

test("a cancelled event has no no-shows and expects nobody", async () => {
  const db = eventWithGuests({one: attendee()}, {status: "cancelled"});
  const {event, totals} = await read(db, AFTER_END);
  assert.deepEqual([event.isCancelled, event.isOver], [true, false]);
  assert.deepEqual([totals.guests, totals.unresolved, totals.cancelled],
    [0, 0, 1]);
});

test("only the organizer's team reads it, and only up to 1,000 guests",
  async () => {
    const db = eventWithGuests(Object.fromEntries(Array.from({length: 1000},
      (_, i) => [`guest-${i}`, attendee()])));
    await assert.rejects(read(db, AFTER_END, "stranger-uid"),
      {code: "permission-denied"});
    assert.equal((await read(db, AFTER_END)).totals.guests, 1000);
    db.put("eventAttendees/one-more", attendee());
    await assert.rejects(read(db, AFTER_END), {code: "resource-exhausted"});
  });
