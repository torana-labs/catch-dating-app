import assert from "node:assert/strict";
import test from "node:test";
import {
  statusLog,
  applyEventMarketCurrencyPlan,
  buildEventMarketCurrencyPlan,
  catalogMinorUnitExponent,
  classifyEvent,
  main,
} from "./repair_event_market_currency.mjs";

const SHA = "c".repeat(40);
const NEPAL = "np-p3-kathmandu";
const INDIA = "in-mp-indore";

test("a Nepal event in INR with no money records switches to NPR", async () => {
  const db = fakeFirestore({events: {
    "event-nepal": {eventMarketId: NEPAL, currency: "INR", priceInPaise: 50000},
  }});

  const plan = await buildEventMarketCurrencyPlan(db);

  assert.equal(plan.summary.counts.wouldSwitch, 1);
  assert.deepEqual(plan.summary.switches, [{eventId: "event-nepal",
    marketId: NEPAL, fromCurrency: "INR", toCurrency: "NPR"}]);

  const {counts, runId} = await applyEventMarketCurrencyPlan(db, plan, {
    projectId: "catch-dev-test",
    serverTimestamp: () => "SERVER_TIMESTAMP",
    commit: {sha: SHA, dirty: false},
  });
  assert.deepEqual(counts, {planned: 1, switched: 1, skippedChanged: 0,
    skippedMoneyRecords: 0});
  assert.deepEqual(db.data.events["event-nepal"], {eventMarketId: NEPAL,
    currency: "NPR", priceInPaise: 50000, updatedAt: "SERVER_TIMESTAMP"});
  const record = db.data.dataToolRuns[runId];
  assert.equal(record.tool, "tool/data/repair_event_market_currency.mjs");
  assert.equal(record.status, "succeeded");
  assert.equal(record.projectId, "catch-dev-test");
  assert.deepEqual(record.counts, counts);
});

test("the discovery market is used when the event names no market of its own",
  async () => {
    const db = fakeFirestore({events: {
      "event-discovery": {discoveryMarketId: "np-p4-pokhara", currency: "INR"},
    }});
    const plan = await buildEventMarketCurrencyPlan(db);
    assert.deepEqual(plan.summary.switches.map((entry) => entry.toCurrency),
      ["NPR"]);
  });

test("an event with a booked count keeps its currency and is listed", async () => {
  const db = fakeFirestore({events: {
    "event-booked": {eventMarketId: NEPAL, currency: "INR", bookedCount: 2},
  }});

  const plan = await buildEventMarketCurrencyPlan(db);

  assert.equal(plan.summary.counts.wouldSwitch, 0);
  assert.equal(plan.summary.counts.keptForMoneyRecords, 1);
  assert.deepEqual(plan.summary.keptForMoneyRecords, [{eventId: "event-booked",
    marketId: NEPAL, fromCurrency: "INR", toCurrency: "NPR",
    reason: "bookedCount"}]);
  // Counters decide without any collection read.
  assert.deepEqual(db.queries, []);
});

test("an event with a guestPayments row keeps its currency", async () => {
  const db = fakeFirestore({
    events: {"event-paid": {eventMarketId: NEPAL, currency: "INR"}},
    guestPayments: {"payment-1": {eventId: "event-paid", purpose: "publicEvent"}},
  });

  const plan = await buildEventMarketCurrencyPlan(db);

  assert.equal(plan.summary.counts.keptForMoneyRecords, 1);
  assert.equal(plan.summary.keptForMoneyRecords[0].reason, "guestPayments");
  assert.deepEqual(plan.switches, []);
  // Every witness is one equality on eventId, limited to one row.
  assert.ok(db.queries.length > 0);
  for (const query of db.queries) {
    assert.deepEqual(query.filters, [["eventId", "==", "event-paid"]]);
    assert.equal(query.limit, 1);
  }
});

test("an India event in INR is untouched", async () => {
  const db = fakeFirestore({events: {
    "event-india": {eventMarketId: INDIA, currency: "INR"},
  }});

  const plan = await buildEventMarketCurrencyPlan(db);
  await applyEventMarketCurrencyPlan(db, plan, {projectId: "catch-dev-test",
    commit: {sha: SHA, dirty: false}});

  assert.equal(plan.summary.counts.alreadyRight, 1);
  assert.equal(plan.summary.counts.wouldSwitch, 0);
  assert.deepEqual(db.data.events["event-india"],
    {eventMarketId: INDIA, currency: "INR"});
});

test("unknown markets and events with no stored currency are skipped", async () => {
  const db = fakeFirestore({events: {
    "event-unknown": {eventMarketId: "zz-nowhere", currency: "INR"},
    "event-no-market": {currency: "INR"},
    "event-no-currency": {eventMarketId: NEPAL},
    "event-empty-currency": {eventMarketId: NEPAL, currency: ""},
  }});

  const plan = await buildEventMarketCurrencyPlan(db);

  assert.deepEqual(plan.summary.counts, {
    eventsScanned: 4,
    alreadyRight: 0,
    noStoredCurrency: 2,
    unknownMarket: 2,
    wouldSwitch: 0,
    keptForMoneyRecords: 0,
    keptForExponentMismatch: 0,
  });
  assert.deepEqual(db.queries, []);
});

test("an exponent mismatch keeps its currency (catalog JPY vs INR)", async () => {
  const exponent = catalogMinorUnitExponent();
  assert.equal(exponent("JPY"), 0);
  assert.equal(exponent("INR"), 2);
  const db = fakeFirestore({events: {
    "event-yen": {eventMarketId: INDIA, currency: "JPY"},
    "event-unlisted": {eventMarketId: INDIA, currency: "XTS"},
  }});

  const plan = await buildEventMarketCurrencyPlan(db);

  assert.equal(plan.summary.counts.keptForExponentMismatch, 2);
  assert.deepEqual(plan.summary.keptForExponentMismatch, [
    {eventId: "event-yen", marketId: INDIA, fromCurrency: "JPY",
      toCurrency: "INR", fromExponent: 0, toExponent: 2},
    {eventId: "event-unlisted", marketId: INDIA, fromCurrency: "XTS",
      toCurrency: "INR", fromExponent: null, toExponent: 2},
  ]);
  assert.deepEqual(plan.switches, []);
});

test("an injected exponent lookup keeps a Nepal INR event", async () => {
  const db = fakeFirestore({events: {
    "event-nepal": {eventMarketId: NEPAL, currency: "INR"},
  }});
  const plan = await buildEventMarketCurrencyPlan(db, {
    minorUnitExponent: (code) => (code === "NPR" ? 3 : 2),
  });
  assert.equal(plan.summary.counts.keptForExponentMismatch, 1);
  assert.equal(plan.summary.counts.wouldSwitch, 0);
});

test("apply re-checks and skips an event that gained a booking", async () => {
  const db = fakeFirestore({events: {
    "event-row": {eventMarketId: NEPAL, currency: "INR"},
    "event-counter": {eventMarketId: NEPAL, currency: "INR"},
    "event-moved": {eventMarketId: NEPAL, currency: "INR"},
    "event-clean": {eventMarketId: NEPAL, currency: "INR"},
  }});
  const plan = await buildEventMarketCurrencyPlan(db);
  assert.equal(plan.summary.counts.wouldSwitch, 4);

  // Between plan and apply: a booking row, a counter, and a market change.
  db.data.eventBookings = {"booking-1": {eventId: "event-row"}};
  db.data.events["event-counter"].crossPathsPairHeldCount = 1;
  db.data.events["event-moved"].eventMarketId = INDIA;

  const {counts} = await applyEventMarketCurrencyPlan(db, plan, {
    projectId: "catch-dev-test",
    serverTimestamp: () => "SERVER_TIMESTAMP",
    commit: {sha: SHA, dirty: false},
  });

  assert.deepEqual(counts, {planned: 4, switched: 1, skippedChanged: 1,
    skippedMoneyRecords: 2});
  assert.equal(db.data.events["event-row"].currency, "INR");
  assert.equal(db.data.events["event-counter"].currency, "INR");
  assert.equal(db.data.events["event-moved"].currency, "INR");
  assert.equal(db.data.events["event-row"].updatedAt, undefined);
  assert.equal(db.data.events["event-clean"].currency, "NPR");
  // The re-check read its witnesses through the transaction.
  assert.ok(db.queries.some((query) => query.viaTransaction &&
    query.collection === "eventBookings"));
});

test("classifyEvent prefers the event's own market over discovery", () => {
  assert.deepEqual(classifyEvent({eventMarketId: INDIA,
    discoveryMarketId: NEPAL, currency: "INR"}), {outcome: "alreadyRight"});
});

test("the prod guard refuses --apply without --allow-prod", async () => {
  await assert.rejects(main(["--env", "prod", "--apply"]),
    /Refusing to repair event currencies in prod without --allow-prod/u);
  await assert.rejects(main(["--project", "catch-dating-app-64e51", "--apply"]),
    /without --allow-prod/u);
});

/**
 * A Firestore stand-in: collection get, equality queries with limit, doc
 * refs, transactions that read docs and queries, and the run-record helper's
 * set and update. Records each query so tests can check its shape.
 */
function fakeFirestore(initialData) {
  const data = structuredClone(initialData);
  data.dataToolRuns ??= {};
  const queries = [];

  const docRef = (collectionName, id) => ({
    kind: "doc",
    collectionName,
    id,
    path: `${collectionName}/${id}`,
    set: async (value) => {
      data[collectionName] ??= {};
      data[collectionName][id] = structuredClone(value);
    },
    update: async (value) => {
      if (!data[collectionName]?.[id]) throw new Error(`NOT_FOUND ${id}`);
      data[collectionName][id] = {...data[collectionName][id],
        ...structuredClone(value)};
    },
  });

  const readDoc = (ref) => {
    const value = data[ref.collectionName]?.[ref.id];
    return {id: ref.id, ref, exists: value !== undefined,
      data: () => structuredClone(value)};
  };

  const query = (collectionName, filters = [], limit = null) => ({
    kind: "query",
    where: (field, op, value) =>
      query(collectionName, [...filters, [field, op, value]], limit),
    limit: (count) => query(collectionName, filters, count),
    get: async () => runQuery({collectionName, filters, limit}, false),
    spec: {collectionName, filters, limit},
  });

  const runQuery = ({collectionName, filters, limit}, viaTransaction) => {
    queries.push({collection: collectionName, filters, limit, viaTransaction});
    for (const [, op] of filters) {
      if (op !== "==") throw new Error(`Unsupported operator ${op}`);
    }
    let docs = Object.entries(data[collectionName] ?? {})
      .filter(([, value]) => filters.every(([field, , expected]) =>
        value[field] === expected))
      .map(([id]) => readDoc(docRef(collectionName, id)));
    if (limit !== null) docs = docs.slice(0, limit);
    return {empty: docs.length === 0, size: docs.length, docs};
  };

  return {
    data,
    queries,
    collection: (collectionName) => ({
      ...query(collectionName),
      doc: (id) => docRef(collectionName, id),
      get: async () => {
        const docs = Object.keys(data[collectionName] ?? {})
          .map((id) => readDoc(docRef(collectionName, id)));
        return {size: docs.length, docs};
      },
    }),
    runTransaction: async (work) => {
      const writes = [];
      const tx = {
        get: async (target) => (target.kind === "doc" ?
          readDoc(target) : runQuery(target.spec, true)),
        update: (ref, patch) => writes.push([ref, patch]),
      };
      const result = await work(tx);
      for (const [ref, patch] of writes) {
        data[ref.collectionName][ref.id] = {
          ...data[ref.collectionName][ref.id], ...patch};
      }
      return result;
    },
  };
}

test("with --json the status lines go to stderr, so stdout parses as JSON", () => {
  const out = () => "out";
  const err = () => "err";
  assert.equal(statusLog({json: true}, {out, err}), err);
  assert.equal(statusLog({json: false}, {out, err}), out);
});
