import assert from "node:assert/strict";
import test from "node:test";
import {publishedEventSetup} from
  "./testing/eventSetupFixture";
import {type Row, Store, ts} from "../bookings/seatAuthority/seatTestFixture";
import {prepareNewEventSuccessPlan} from "../live/eventSuccessPlan";
import {backfillPublishedEventPlans} from "./publishedEventPlans";
import {seededRecord} from "../../platform/testing/storedRecord";

const NOW = 1_000_000;

/** The transaction store, whose published events can also be listed. */
function listing(store: Store): FirebaseFirestore.Firestore {
  const page = (after: string, count: number) => ({
    orderBy: () => page(after, count),
    limit: (next: number) => page(after, next),
    startAfter: (doc: {id: string}) => page(doc.id, count),
    get: async () => ({docs: [...store.rows]
      .filter(([path, row]) => path.startsWith("events/") &&
        row.publicationState === "published")
      .map(([path]) => ({id: path.split("/")[1]}))
      .filter(({id}) => id > after)
      .sort((a, b) => a.id < b.id ? -1 : 1).slice(0, count)}),
  });
  return {
    collection: (name: string) => ({...store.collection(name),
      where: () => page("", Infinity)}),
    runTransaction: store.runTransaction.bind(store),
  } as unknown as FirebaseFirestore.Firestore;
}

function setup() {
  const store = new Store();
  const put = (id: string, change: Row = {}) => store.put(`events/${id}`, seededRecord(`events/${id}`, {
    ...publishedEventSetup(), organizerId: "org1", status: "active",
    publicationState: "published", startTime: ts(NOW + 1000),
    eventFormat: {version: 1, activityKind: "pickleball",
      interactionModel: "pairedRotations"},
    endTime: ts(NOW + 2000), ...change}));
  put("bare");
  put("chosen", {runtimeAccess: {enabled: false, publicRuntimeId: null,
    walkInPolicy: "deny", termsVersion: "event-runtime-v1"}});
  put("complete", {runtimeAccess: {enabled: true, publicRuntimeId: "page1-public-runtime-01",
    walkInPolicy: "deny", termsVersion: "event-runtime-v1"}});
  store.put("eventSuccessPlans/complete", seededRecord("eventSuccessPlans/complete", {edited: true}));
  put("past", {startTime: ts(NOW - 2000), endTime: ts(NOW - 1000)});
  put("cancelled", {status: "cancelled"});
  put("private", {publicationState: "private"});
  const run = (apply: boolean) => backfillPublishedEventPlans({
    db: listing(store), prepareNewPlan: prepareNewEventSuccessPlan,
    serverTimestamp: () => ts(NOW) as unknown as
      FirebaseFirestore.FieldValue, nowMillis: NOW, apply});
  return {store, put, run};
}

const missing = [
  {eventId: "bare", plan: true, page: true},
  {eventId: "chosen", plan: true, page: false},
];

test("a dry run lists upcoming events with no plan and writes nothing",
  async () => {
    const {store, run} = setup();
    assert.deepEqual(await run(false), missing);
    assert.deepEqual(store.writes, []);
  });

test("events past the first page are read too", async () => {
  const {put, run} = setup();
  for (let at = 0; at < 200; at += 1) put(`a${String(at).padStart(3, "0")}`);
  assert.equal((await run(false)).length, 202);
});

test("the backfill adds only what is missing, and only once", async () => {
  const {store, run} = setup();
  assert.deepEqual(await run(true), missing);
  assert.deepEqual([...store.writes].sort(), ["eventSuccessPlans/bare",
    "eventSuccessPlans/chosen", "events/bare"]);
  assert.equal((store.get("events/bare")!.runtimeAccess as Row).enabled, true);
  assert.equal(
    (store.get("events/chosen")!.runtimeAccess as Row).enabled, false);
  assert.deepEqual(store.get("eventSuccessPlans/complete"), {edited: true});

  assert.deepEqual(await run(true), []);
  assert.equal(store.writes.length, 3);
});
