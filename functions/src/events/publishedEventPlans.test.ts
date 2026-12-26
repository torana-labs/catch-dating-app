import assert from "node:assert/strict";
import test from "node:test";
import {publishedEventSetup} from
  "../domain/events/testing/eventSetupFixture";
import {type Row, Store, ts} from "./seatAuthority/seatTestFixture";
import {prepareNewEventSuccessPlan} from "../domain/live/eventSuccessPlan";
import {prepareNewOrRepairedPlan} from "../domain/live/blankPlanRepair";
import {backfillPublishedEventPlans} from "./publishedEventPlans";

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
  const put = (id: string, change: Row = {}) => store.put(`events/${id}`, {
    ...publishedEventSetup(), organizerId: "org1", status: "active",
    publicationState: "published", startTime: ts(NOW + 1000),
    eventFormat: {version: 1, activityKind: "pickleball",
      interactionModel: "pairedRotations"},
    endTime: ts(NOW + 2000), ...change});
  put("bare");
  put("chosen", {runtimeAccess: {enabled: false, publicRuntimeId: null,
    walkInPolicy: "deny", termsVersion: "event-runtime-v1"}});
  put("complete", {runtimeAccess: {enabled: true, publicRuntimeId: "page1",
    walkInPolicy: "deny", termsVersion: "event-runtime-v1"}});
  store.put("eventSuccessPlans/complete", {edited: true});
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

test("a repair replaces only faulty plans nobody has touched", async () => {
  const {store, put} = setup();
  const backfill = async (
    prepareNewPlan: Parameters<
      typeof backfillPublishedEventPlans>[0]["prepareNewPlan"],
    at = NOW
  ) => backfillPublishedEventPlans({db: listing(store), prepareNewPlan,
    serverTimestamp: () => ts(at) as unknown as
      FirebaseFirestore.FieldValue, nowMillis: NOW, apply: true});
  const plan = (id: string) => store.get(`eventSuccessPlans/${id}`)!;
  const ids = ["faulty", "old", "edited", "chosenGoal", "courts"];
  for (const id of ids) put(id);
  await backfill(prepareNewEventSuccessPlan);
  // What publishing made before it read the saved guide.
  const spoil = (id: string, change: Row = {}) => {
    const structureConfig = {...plan(id).structureConfig as Row};
    delete structureConfig.topology;
    delete structureConfig.resourceCapacity;
    store.put(`eventSuccessPlans/${id}`,
      {...plan(id), structureConfig, ...change});
  };
  spoil("faulty");
  spoil("old", {createdAt: ts(NOW - 1), updatedAt: ts(NOW - 1)});
  spoil("edited", {updatedAt: ts(NOW + 1)});
  spoil("chosenGoal", {hostGoal: "Everyone plays twice."});
  const before = Object.fromEntries(ids.map((id) => [id, plan(id)]));

  const repaired: string[] = [];
  const repair = prepareNewOrRepairedPlan(NOW, (id) => repaired.push(id));
  await backfill(repair, NOW + 5);
  assert.deepEqual(repaired, ["faulty"]);
  for (const id of ids.slice(1)) assert.deepEqual(plan(id), before[id]);
  const structure = plan("faulty").structureConfig as Row;
  assert.equal(structure.topology, "sequence");
  assert.equal((structure.resourceCapacity as Row).resourceLabelId, "court");
  assert.deepEqual(plan("faulty").createdAt, ts(NOW));

  await backfill(repair, NOW + 6);
  assert.deepEqual(repaired, ["faulty"]);
});
