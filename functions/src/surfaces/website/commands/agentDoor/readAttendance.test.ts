import assert from "node:assert/strict";
import {test} from "node:test";
import Ajv from "ajv";
import {Timestamp} from "firebase-admin/firestore";
import {AFTER_END, attendee, checkedIn, EVENT, eventWithGuests, MANAGER,
  ORGANIZER, recordNoShow} from
  "../../../../domain/live/eventGuestReportTestFixtures";
import {contractFile} from "../../../../platform/testing/contractFixtures";
import type {FakeData, FakeFirestore} from
  "../../../../platform/testing/fakeFirestore";
import {getAttendance} from "./readAttendance";
import type {AgentReadContext, Data} from "./readKit";
import {personIds} from "./personIds";
import {AgentDoorRefusal} from "./refusal";

// What a connected agent learns about an event's guests.

const validate = new Ajv({allErrors: true, strict: false,
  validateSchema: false, formats: {"date-time": true}}).compile(
  contractFile("agent_reads/get_attendance_output.schema.json"));

interface Answer {
  event: Data;
  totals: Record<string, number>;
  guests: Array<{name: string | null; status: string; partySize: number;
    checkedInAt: string | null}>;
  nextCursor: string | null;
}

function agent(db: FakeFirestore, refusePast = Infinity) {
  const metered: number[] = [];
  const context: AgentReadContext = {db: db.asFirestore(),
    now: new Date(AFTER_END + 1), organizerId: ORGANIZER, memberUid: MANAGER,
    scopes: new Set(["attendance:read"]),
    personIds: personIds("test-person-id-secret-of-32-chars", "org-one"),
    meter: {
      people: async (count) => {
        metered.push(count);
        if (count > refusePast) throw new AgentDoorRefusal("Daily limit.");
      },
      exportFile: async () => assert.fail("Attendance exports no file"),
    }};
  const read = async (input: Data = {}): Promise<Answer> => {
    const answer = await getAttendance(context, {eventId: EVENT, ...input});
    assert.ok(validate(answer), JSON.stringify(validate.errors));
    return answer as unknown as Answer;
  };
  return {read, metered};
}

const named = (names: string[], row = attendee): Record<string, FakeData> =>
  Object.fromEntries(names.map((displayName, i) =>
    [`${row === checkedIn ? "in" : "out"}-${i}`, row({displayName})]));

test("the status filter changes the list and never the totals", async () => {
  const db = eventWithGuests({...named(["Asha Example"], checkedIn),
    left: attendee({displayName: "Ravi Sample"}),
    unmarked: attendee({displayName: "Meera Test"}),
    waiting: attendee({displayName: "Dev Fiction", status: "waitlisted"})});
  await recordNoShow(db, "left");
  const {read, metered} = agent(db);
  const everyone = await read();
  assert.deepEqual(everyone.guests.map((guest) => guest.name),
    ["Asha Example", "Dev Fiction", "Meera Test", "Ravi Sample"]);
  assert.equal(everyone.event.isOver, true);
  for (const [status, name] of [["checked_in", "Asha Example"],
    ["no_show", "Ravi Sample"], ["unresolved", "Meera Test"],
    ["waitlisted", "Dev Fiction"]]) {
    const answer = await read({status});
    assert.deepEqual(answer.guests.map((guest) => [guest.name, guest.status]),
      [[name, status]]);
    assert.deepEqual(answer.totals, everyone.totals);
  }
  assert.deepEqual(metered, [4, 1, 1, 1, 1]);
});

test("nothing private about a guest leaves, in a page or its cursor",
  async () => {
    const at = Timestamp.fromMillis(1);
    const secrets = {phoneE164: "+919800000042", email: "asha@example.com",
      linkedUid: "uid-secret", externalReference: "order-secret",
      ticketType: "ticket-secret", revenueAmountMinor: 98_765,
      revenueCurrency: "INR", revenueOrderReference: "pay-secret",
      guestNames: ["Companion Secret"], inviteLinkId: "invite-secret",
      cityMarketId: "in-indore",
      booking: {status: "signedUp", createdAt: at, signedUpAt: at,
        waitlistedAt: null, attendedAt: null, cancelledAt: null,
        paymentId: "pay-secret", genderAtSignup: "woman",
        cohortAtSignup: "cohort-secret", deletedAt: null}};
    const db = eventWithGuests({att_one: attendee(secrets),
      att_two: attendee(secrets)});
    const answer = await agent(db).read({limit: 1});
    assert.ok(answer.nextCursor);
    const sent = JSON.stringify({...answer, nextCursor:
      Buffer.from(answer.nextCursor, "base64url").toString("utf8")});
    assert.doesNotMatch(sent, new RegExp("secret|9800000042|example\\.com|" +
      "98765|woman|gender|cohort|indore|att_", "iu"));
    assert.deepEqual(Object.keys(answer.guests[0]),
      ["name", "status", "partySize", "checkedInAt"]);
  });

test("a name that is a phone number or an email address is null", async () => {
  const db = eventWithGuests(named(["+91 98000 00042", "asha@example.com",
    "Asha (98000-00042)", "９８０００００042", "Asha Example 2", "Zoya Test"]));
  const {guests} = await agent(db).read();
  assert.deepEqual(guests.map((guest) => guest.name),
    ["Asha Example 2", "Zoya Test", null, null, null, null]);
});

test("pages reach every guest once, also when names repeat or guests go",
  async () => {
    const names = ["Asha Example", "asha example", "Asha Example",
      "Asha Example", "Ravi Sample", "Zoya Test", "9800000042", "9800000043"];
    const db = eventWithGuests(named(names));
    const {read, metered} = agent(db);
    const seen: Array<string | null> = [];
    let cursor: string | null = null;
    do {
      const page: Answer = await read({limit: 3,
        ...(cursor ? {cursor} : {})});
      seen.push(...page.guests.map((guest) => guest.name));
      cursor = page.nextCursor;
    } while (cursor);
    assert.deepEqual(seen, ["Asha Example", "Asha Example", "Asha Example",
      "asha example", "Ravi Sample", "Zoya Test", null, null]);
    assert.deepEqual(metered, [3, 3, 2]);

    const first = await read({limit: 5});
    // The page's last guest leaves the list; the next page still follows.
    db.remove("eventAttendees/out-4");
    const next = await read({limit: 1, cursor: first.nextCursor});
    assert.deepEqual(next.guests.map((guest) => guest.name), ["Zoya Test"]);
  });

test("a cursor works only for its own event and status", async () => {
  const {read} = agent(eventWithGuests(named(["Asha Example", "Ravi Sample"])));
  const {nextCursor} = await read({limit: 1});
  const elsewhere = Buffer.from(JSON.stringify({eventId: "event-two",
    status: "all", name: "Asha Example", seen: 1})).toString("base64url");
  for (const input of [{cursor: nextCursor, status: "unresolved"},
    {cursor: elsewhere}, {cursor: "not a cursor"}]) {
    await assert.rejects(read(input), /same eventId and status/u);
  }
});

test("refusals: another organizer's event, bad input, too many guests",
  async () => {
    const db = eventWithGuests({});
    db.put("events/event-two", {organizerId: "org-two"});
    const {read, metered} = agent(db);
    await assert.rejects(read({eventId: "event-two"}),
      /isn't one of this organizer's events/u);
    await assert.rejects(read({status: "late"}), /status is one of/u);
    await assert.rejects(read({limit: 101}), /limit is 1 to 100/u);
    await assert.rejects(read({gender: "woman"}), /Unknown input/u);
    for (let i = 0; i <= 1000; i++) {
      db.put(`eventAttendees/guest-${i}`, attendee());
    }
    await assert.rejects(read(), (error: Error) =>
      error instanceof AgentDoorRefusal && /1,000 guests/u.test(error.message));
    assert.deepEqual(metered, []);
  });

test("a record the report can't read is a refusal an agent can act on",
  async () => {
    const db = eventWithGuests({...named(["Asha Example"])});
    await db.asFirestore().doc(`eventSuccessPlans/${EVENT}`)
      .set({["clubId"]: ORGANIZER}, {merge: true});
    const {read, metered} = agent(db);
    await assert.rejects(read(), (error: Error) =>
      error instanceof AgentDoorRefusal &&
      /support which event it is/.test(error.message) &&
      !/Refresh the event setup/.test(error.message));
    assert.deepEqual(metered, []);
  });

test("past the daily limit nothing is returned", async () => {
  const {read, metered} = agent(eventWithGuests(named(
    ["Asha Example", "Ravi Sample"])), 1);
  await assert.rejects(read(), /Daily limit/u);
  assert.deepEqual(metered, [2]);
});
