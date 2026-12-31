import assert from "node:assert/strict";
import test from "node:test";
import {readFileSync} from "node:fs";
import {resolve} from "node:path";
import {Timestamp} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import {Row, Store} from "../../forms/organizerFormAdmission/admissionTestFixture";
import {withEventSeatLedgers} from
  "../../bookings/seatAuthority/eventSeatLedgerTestSupport";
import {prepareNewEventSuccessPlan} from "../../live/eventSuccessPlan";
import {addLocalDays} from "./series";
import {publishEventSeries} from "./seriesPublication";
import {validateEventDocument} from
  "../../../platform/generated/validators/eventDocument";

const week = 7 * 24 * 60 * 60_000;
const start = 1_900_000_000_000;

/** A published first week and two drafts with only a name, city and start. */
function setup() {
  const store = new Store();
  const raw = JSON.parse(readFileSync(resolve(__dirname,
    "../../../../../contracts/fixtures/valid/event_doc.json"), "utf8"));
  const first: Row = {...raw, organizerId: "org1", seriesId: "series1",
    seriesIndex: 0, startTime: Timestamp.fromMillis(start),
    endTime: Timestamp.fromMillis(start + 2 * 60 * 60_000),
    eventCityId: "in-mp-indore", eventMarketId: "in-mp-indore",
    eventLocalDate: "2030-03-17", eventLocalStartTime: "23:16",
    eventTimezone: "Asia/Kolkata", setupRevision: 4,
    description: "Six rounds.", publicationState: "published",
    publicRegistrationEnabled: false, bookedCount: 0};
  store.put("events/week0", first);
  const draft = (index: number, extra: Row = {}): Row => ({
    organizerId: "org1", name: first.name, seriesId: "series1",
    seriesIndex: index, eventCityId: "in-mp-indore",
    eventMarketId: "in-mp-indore",
    eventLocalDate: addLocalDays("2030-03-17", 7 * index),
    eventLocalStartTime: "23:16", eventTimezone: "Asia/Kolkata",
    startTime: Timestamp.fromMillis(start + index * week),
    setupDefaults: {city: {value: {cityId: "in-mp-indore",
      marketId: "in-mp-indore"}, source: "event"},
    timezone: {value: "Asia/Kolkata", source: "event"},
    organizerDefaultsRevision: null, organizerDefaultsHash: "a".repeat(64)},
    setupRevision: 1, createdAt: Timestamp.fromMillis(1),
    updatedAt: Timestamp.fromMillis(1), publicationState: "private",
    publicRegistrationEnabled: false, status: "active", cancelledAt: null,
    cancellationReason: null, bookedCount: 0, checkedInCount: 0,
    waitlistedCount: 0, genderCounts: {}, ...extra});
  const put = (id: string, event: Row) => {
    store.put(`events/${id}`, event);
    store.put(`eventSeatLedgers/${id}`, withEventSeatLedgers({
      [`events/${id}`]: event})[`eventSeatLedgers/${id}`] as Row);
  };
  put("week1", draft(1));
  put("week2", draft(2, {description: "Music special."}));
  store.put("organizers/org1", {ownerUserId: "host1", hostUserId: "host1",
    hostUserIds: [], hostProfiles: [], status: "active", archived: false,
    appVisibility: "discoverable"});
  const armed: string[] = [];
  const run = (eventIds: string[], actorUid = "host1") => publishEventSeries({
    actorUid, command: {organizerId: "org1", seriesId: "series1", eventIds},
    nowMillis: start - 60_000,
    onPublished: async (id) => armed.push(id),
    deps: {db: store.db(), timestampFromMillis: Timestamp.fromMillis,
      serverTimestamp: () => Timestamp.fromMillis(1) as unknown as
        FirebaseFirestore.FieldValue,
      prepareNewPlan: prepareNewEventSuccessPlan}});
  const outcomes = async (...ids: string[]) =>
    (await run(ids)).events.map(({outcome}) => outcome);
  return {store, first, draft, put, armed, run, outcomes};
}

test("each date takes what it lacks from the first and is published",
  async () => {
    const h = setup();
    assert.deepEqual(await h.outcomes("week1", "week2"),
      ["published", "published"]);
    const [one, two] = ["week1", "week2"].map((id) =>
      h.store.get(`events/${id}`)!);
    for (const event of [one, two]) {
      assert.equal(validateEventDocument(event), true,
        JSON.stringify(validateEventDocument.errors));
      assert.equal(event.publicationState, "published");
      assert.equal(event.meetingPoint, h.first.meetingPoint);
      assert.equal(event.priceInPaise, h.first.priceInPaise);
      assert.deepEqual(event.eventFormat, h.first.eventFormat);
      assert.equal((event.endTime as Timestamp).toMillis() -
        (event.startTime as Timestamp).toMillis(), 2 * 60 * 60_000);
    }
    assert.equal(one.description, "Six rounds.");
    // What the host wrote for one week stays.
    assert.equal(two.description, "Music special.");
    assert.equal(two.eventLocalDate, "2030-03-31");
    assert.deepEqual(h.armed, ["week1", "week2"]);
    assert.ok(h.store.get("eventSuccessPlans/week1"));
    // Pressed again, nothing changes.
    assert.deepEqual(await h.outcomes("week1", "week2"),
      ["alreadyPublished", "alreadyPublished"]);
    assert.deepEqual(h.armed, ["week1", "week2"]);
  });

test("a date that cannot be published leaves the others", async () => {
  const h = setup();
  h.store.put("events/other", {...h.first, seriesId: undefined,
    startTime: Timestamp.fromMillis(start + week),
    endTime: Timestamp.fromMillis(start + week + 60_000)});
  h.put("cancelled", h.draft(3, {status: "cancelled"}));
  h.put("elsewhere", h.draft(4, {seriesId: "series2"}));
  h.put("started", h.draft(-1));
  assert.deepEqual(await h.outcomes("week1", "cancelled", "elsewhere",
    "started", "week2"),
  ["overlaps", "unavailable", "unavailable", "past", "published"]);
  assert.equal(h.store.get("events/week1")!.publicationState, "private");
});

test("a ticket page elsewhere is never copied to another date", async () => {
  const h = setup();
  h.store.put("events/week0", {...h.first, externalBooking: {
    provider: "other", url: "https://tickets.example/first"}});
  assert.deepEqual(await h.outcomes("week1"), ["needsTicketLink"]);
  assert.equal(h.store.get("events/week1")!.meetingPoint, undefined);
});

test("with no published week a bare draft says what is missing", async () => {
  const h = setup();
  h.store.put("events/week0", {...h.first, publicationState: "private"});
  assert.deepEqual(await h.outcomes("week1"), ["needsDetails"]);
});

test("only a manager can publish them", async () => {
  const h = setup();
  await assert.rejects(h.run(["week1"], "stranger"), (error) =>
    error instanceof HttpsError && error.code === "permission-denied");
});
