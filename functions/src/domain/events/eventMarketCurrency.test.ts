import assert from "node:assert/strict";
import test from "node:test";
import {HttpsError} from "firebase-functions/v2/https";
import {eventHasMoneyRecords, eventMarketCurrency, marketPricedCurrency,
  settledEventCurrency} from "./eventMarketCurrency";
import {Store} from "../forms/organizerFormAdmission/admissionTestFixture";

const kathmandu = {eventMarketId: "np-p3-kathmandu"};
const mumbai = {eventMarketId: "in-mh-mumbai"};

function warnings() {
  const seen: Array<[string, Record<string, string | null>]> = [];
  return {seen, warn: (message: string,
    fields: Record<string, string | null>) => {
    seen.push([message, fields]);
  }};
}

test("an event's market is its own, else its discovery market", () => {
  assert.equal(eventMarketCurrency(kathmandu), "NPR");
  assert.equal(eventMarketCurrency({discoveryMarketId: "np-p4-pokhara"}),
    "NPR");
  assert.equal(eventMarketCurrency({eventMarketId: "in-mh-mumbai",
    discoveryMarketId: "np-p4-pokhara"}), "INR");
  assert.equal(eventMarketCurrency({eventMarketId: "xx-unknown-town"}), null);
});

test("a Nepal event the client prices in INR is stored in NPR, warned",
  () => {
    const log = warnings();
    assert.equal(marketPricedCurrency({eventId: "event1", event: kathmandu,
      clientCurrency: "INR", warn: log.warn}), "NPR");
    assert.deepEqual(log.seen, [[
      "Event priced in its market's currency, not the client's",
      {eventId: "event1", clientCurrency: "INR", marketCurrency: "NPR"}]]);
  });

test("an India event and an agreeing client are unchanged, unwarned", () => {
  const log = warnings();
  assert.equal(marketPricedCurrency({eventId: "event1", event: mumbai,
    clientCurrency: "INR", warn: log.warn}), "INR");
  assert.equal(marketPricedCurrency({eventId: "event1", event: kathmandu,
    clientCurrency: "NPR", warn: log.warn}), "NPR");
  // No client currency takes the market's without a warning.
  assert.equal(marketPricedCurrency({eventId: "event1", event: kathmandu,
    clientCurrency: undefined, warn: log.warn}), "NPR");
  assert.deepEqual(log.seen, []);
});

test("an unknown market keeps the client's currency", () => {
  const log = warnings();
  const unknown = {eventMarketId: "xx-unknown-town"};
  assert.equal(marketPricedCurrency({eventId: "event1", event: unknown,
    clientCurrency: "USD", warn: log.warn}), "USD");
  assert.equal(marketPricedCurrency({eventId: "event1", event: unknown,
    clientCurrency: undefined, warn: log.warn}), "INR");
  assert.deepEqual(log.seen, []);
});

test("a client currency with other decimal places is refused", () => {
  // The catalog's JPY has no decimal places and INR two: 50000 would mean
  // ¥50,000 or ₹500, so neither is guessed.
  const log = warnings();
  assert.throws(() => marketPricedCurrency({eventId: "event1",
    event: mumbai, clientCurrency: "JPY", warn: log.warn}),
  (e) => e instanceof HttpsError && e.code === "invalid-argument");
  assert.deepEqual(log.seen, []);
});

test("an existing event with money records keeps its currency, logged",
  async () => {
    const log = warnings();
    let reads = 0;
    const hasMoneyRecords = async () => {
      reads += 1;
      return true;
    };
    const event = {...kathmandu, currency: "INR"};
    assert.equal(await settledEventCurrency({eventId: "event1", event,
      clientCurrency: "INR", hasMoneyRecords, warn: log.warn}), "INR");
    // A client that sends another currency is kept on the old one, not
    // refused, even when its decimal places differ.
    assert.equal(await settledEventCurrency({eventId: "event1", event,
      clientCurrency: "JPY", hasMoneyRecords, warn: log.warn}), "INR");
    assert.equal(reads, 2);
    assert.deepEqual(log.seen[0], [
      "Event keeps its currency because it has money records",
      {eventId: "event1", clientCurrency: "INR", existingCurrency: "INR",
        marketCurrency: "NPR"}]);
  });

test("an existing event reads money records only when its currency moves",
  async () => {
    const log = warnings();
    let reads = 0;
    const hasMoneyRecords = async () => {
      reads += 1;
      return false;
    };
    // Already in its market's currency: nothing to protect.
    assert.equal(await settledEventCurrency({eventId: "event1",
      event: {...kathmandu, currency: "NPR"}, clientCurrency: "INR",
      hasMoneyRecords, warn: log.warn}), "NPR");
    // A first price, read as the market's currency today: unchanged too.
    assert.equal(await settledEventCurrency({eventId: "event1",
      event: kathmandu, clientCurrency: "INR", hasMoneyRecords,
      warn: log.warn}), "NPR");
    assert.equal(reads, 0);
    // Stored in INR without money records: corrected to the market's.
    assert.equal(await settledEventCurrency({eventId: "event1",
      event: {...kathmandu, currency: "INR"}, clientCurrency: "INR",
      hasMoneyRecords, warn: log.warn}), "NPR");
    assert.equal(reads, 1);
  });

test("money records are the place counters, then the commitment rows",
  async () => {
    const check = (store: Store, event: Record<string, unknown>) =>
      store.db().runTransaction((tx) => eventHasMoneyRecords({tx,
        db: store.db(), eventId: "event1", event}));
    const empty = {bookedCount: 0, checkedInCount: 0, waitlistedCount: 3,
      crossPathsPairHeldCount: 0, crossPathsPairConfirmedCount: 0};
    assert.equal(await check(new Store(), empty), false);
    for (const counter of ["bookedCount", "checkedInCount",
      "crossPathsPairHeldCount", "crossPathsPairConfirmedCount"]) {
      assert.equal(await check(new Store(), {...empty, [counter]: 1}), true);
    }
    for (const collection of ["eventAttendees", "eventAttendeeImports",
      "eventBookings", "eventWaitlistOffers", "organizerEventOffers",
      "guestPayments"]) {
      const store = new Store();
      store.put(`${collection}/row1`, {eventId: "event1"});
      assert.equal(await check(store, empty), true, collection);
      // Equality-only witnesses on eventId, one document each.
      assert.ok(store.timeline.every((entry) => entry.startsWith("query:")));
    }
  });
