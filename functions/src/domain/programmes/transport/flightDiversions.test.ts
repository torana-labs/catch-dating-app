import assert from "node:assert/strict";
import test from "node:test";
import * as admin from "firebase-admin";
import type {ProgramTravelLegDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {FakeFirestore, type FakeData} from
  "../../../platform/testing/programFirestore";
import {travelAlerts} from "../programLiveBoard";
import {fetchFlightStatus, normalizeAeroFlight} from "./aeroDataBox";
import {flightAlertWebhookHandler} from "./flightAlerts";
import type {FlightStatusSnapshot} from "./flightIdentity";
import {alertsLeft, countFlightAlert, readFlightProviderPolicy,
  type FlightAlertsPolicy} from "./flightProviderPolicy";
import {applyFlightSnapshot, refreshDueFlightLegs} from "./flightRefresh";
import type {FlightAlertDeps} from "./flightSubscriptions";
import {legTiming} from "./travelLegTiming";
import {releaseFlightAlerts, syncSharedAlert} from "./programFlightRefresh";

// Flights and ids are fictional; no provider is called.

const NOW = 1_800_000_000_000;
const LANDS = NOW + 2 * 3600_000;
const ts = (millis: number) => admin.firestore.Timestamp.fromMillis(millis);
const iso = (millis: number) => new Date(millis).toISOString();

const leg = (overrides: Partial<ProgramTravelLegDocument> = {}) => ({
  programId: "program-1", organizerId: "org-1", guestId: "guest-1",
  kind: "inbound", flightNumber: "AI847", originIata: "BOM",
  destinationIata: "DEL", scheduledArrivalAt: ts(LANDS),
  estimatedArrivalAt: ts(LANDS), actualArrivalAt: null,
  flightStatus: "enroute", readiness: "expected", readyAt: null,
  manualCurbAt: null, arrivalTerminal: "3", flightRefreshedAt: null,
  flightNextRefreshAt: ts(NOW), flightAlertSubscriptionId: null,
  updatedAt: ts(NOW - 1000), revision: 3, ...overrides,
} as unknown as ProgramTravelLegDocument);

const record = (overrides: Record<string, unknown> = {},
  arrival: Record<string, unknown> = {}) => ({number: "AI 847",
  status: "Diverted", departure: {airport: {iata: "BOM"}},
  lastUpdatedUtc: iso(NOW - 60_000), arrival: {airport: {iata: "DEL"},
    scheduledTime: {utc: iso(LANDS)}, ...arrival}, ...overrides});

const seeded = (legs: Record<string, ProgramTravelLegDocument>) =>
  new FakeFirestore(Object.fromEntries(Object.entries(legs).map(([id, doc]) =>
    [`programTravelLegs/${id}`, doc as unknown as FakeData])));
const store = (db: FakeFirestore) => db as unknown as
  FirebaseFirestore.Firestore;
const push = (db: FakeFirestore, flights: unknown[], id = "leg-1") =>
  flightAlertWebhookHandler({key: "s3cret", leg: id}, {flights}, {
    firestore: () => store(db), secret: () => "s3cret",
    now: () => new Date(NOW)});
const stored = (db: FakeFirestore, id = "leg-1") =>
  db.getDoc(`programTravelLegs/${id}`) as unknown as ProgramTravelLegDocument;

test("a status reads the same as a name, a number or a number in text", () => {
  for (const [value, status] of [["Diverted", "diverted"], [11, "diverted"],
    ["11", "diverted"], [10, "cancelled"], [9, "landed"], [2, "enroute"],
    [99, "unknown"], [null, "unknown"], ["Rerouted", "unknown"]]) {
    assert.equal(normalizeAeroFlight(record({status: value}) as never)?.status,
      status, String(value));
  }
});

test("a diverted push raises the alert and stops the pickup time", async () => {
  for (const status of ["Diverted", 11]) {
    const db = seeded({"leg-1": leg()});
    assert.equal(await push(db, [record({status})]), "applied");
    assert.equal(stored(db).flightStatus, "diverted");
    const [alert] = travelAlerts([{id: "leg-1", flightNumber: "AI847",
      flightStatus: stored(db).flightStatus, readiness: "expected",
      updatedAtMillis: NOW}]);
    assert.deepEqual([alert.title, alert.severity],
      ["AI847 was diverted", "urgent"]);
    assert.deepEqual(legTiming(stored(db), {domesticExitLagMillis: 0,
      internationalExitLagMillis: 0} as never),
    {kind: "unavailable", reason: "diverted"});
  }
});

test("a diversion counts when the record already names the other airport",
  async () => {
    const moved = record({}, {airport: {iata: "JAI"}, terminal: "2",
      revisedTime: {utc: iso(LANDS + 600_000)}});
    const db = seeded({"leg-1": leg()});
    assert.equal(await push(db, [moved]), "applied");
    assert.equal(stored(db).flightStatus, "diverted");
    // The other airport's terminal and time are not this pickup's.
    assert.equal(stored(db).arrivalTerminal, "3");
    assert.equal(stored(db).estimatedArrivalAt!.toMillis(), LANDS);
    const polled = await fetchFlightStatus({flightNumber: "AI847",
      dateLocal: "2027-01-15", scheduledArrivalMillis: LANDS,
      destinationIata: "DEL", originIata: "BOM", apiKey: "k",
      fetchImpl: async () => ({status: 200, json: async () => [moved]})});
    assert.equal(polled?.status, "diverted");
  });

test("another airport, origin or day is still another flight", async () => {
  for (const other of [
    record({status: "EnRoute"}, {airport: {iata: "JAI"}}),
    record({departure: {airport: {iata: "MAA"}}}),
    record({number: "AI 848"}),
    record({}, {scheduledTime: {utc: iso(LANDS + 86_400_000)}}),
  ]) {
    const db = seeded({"leg-1": leg()});
    assert.equal(await push(db, [other]), "no-match");
    assert.equal(stored(db).flightStatus, "enroute");
  }
});

test("a diversion is not hidden by its onward leg in the same answer",
  async () => {
    const onward = record({status: "Expected", lastUpdatedUtc: iso(NOW)});
    const db = seeded({"leg-1": leg()});
    await push(db, [record(), onward]);
    assert.equal(stored(db).flightStatus, "diverted");
    const polled = await fetchFlightStatus({flightNumber: "AI847",
      dateLocal: "2027-01-15", scheduledArrivalMillis: LANDS,
      destinationIata: "DEL", originIata: "BOM", apiKey: "k",
      fetchImpl: async () => ({status: 200,
        json: async () => [onward, record()]})});
    assert.equal(polled?.status, "diverted");
  });

test("after a diversion only a new arrival time brings the flight back", () => {
  const seen = (overrides: Partial<FlightStatusSnapshot>) =>
    applyFlightSnapshot(leg({flightStatus: "diverted"}), {
      flightNumber: "AI847", originIata: "BOM", destinationIata: "DEL",
      status: "enroute", scheduledArrivalMillis: LANDS,
      estimatedArrivalMillis: LANDS + 3 * 3600_000, actualArrivalMillis: null,
      arrivalTerminal: "1", baggageBelt: null, providerUpdatedAtMillis: NOW,
      ...overrides}, NOW);
  // "Landed" may be the airport it was sent to: no car goes on that.
  const landed = seen({status: "landed", actualArrivalMillis: NOW - 1000});
  assert.equal(landed.flightStatus, "diverted");
  assert.equal(landed.actualArrivalAt, undefined);
  for (const status of ["scheduled", "delayed", "unknown"] as const) {
    assert.equal(seen({status}).flightStatus, "diverted");
  }
  assert.equal(seen({estimatedArrivalMillis: null}).flightStatus, "diverted");
  const again = seen({});
  assert.equal(again.flightStatus, "enroute");
  assert.equal(again.estimatedArrivalAt!.toMillis(), LANDS + 3 * 3600_000);
});

test("one alert reaches every guest of the wedding on that flight",
  async () => {
    const db = seeded({"leg-1": leg(), "leg-2": leg({guestId: "guest-2"}),
      "other-flight": leg({flightNumber: "AI111"}),
      "other-wedding": leg({programId: "program-2"})});
    await push(db, [record()]);
    assert.deepEqual(["leg-1", "leg-2", "other-flight", "other-wedding"]
      .map((id) => stored(db, id).flightStatus),
    ["diverted", "diverted", "enroute", "enroute"]);
  });

function remote() {
  const live = new Map<string, {id: string; callback: string}>();
  let made = 0;
  const alerts: FlightAlertDeps = {now: () => new Date(NOW),
    apiKey: () => "key", secret: () => "s3cret",
    baseUrl: () => "https://example.test/flightAlertWebhook",
    listSubscriptions: async () => [...live.values()].map((sub) => ({
      id: sub.id, isActive: true, subject: {type: "FlightByNumber",
        id: "AI847"}, subscriber: {type: "Webhook", id: sub.callback}})),
    createSubscription: async ({callbackUrl}) => {
      const id = `sub-${++made}`;
      live.set(id, {id, callback: callbackUrl});
      return id;
    },
    deleteSubscription: async ({subscriptionId}) => {
      live.delete(subscriptionId);
    }};
  return {live, alerts, made: () => made};
}

test("guests on one flight share one paid subscription", async () => {
  const db = seeded({"leg-1": leg(), "leg-2": leg({guestId: "guest-2"})});
  const f = remote();
  const sync = async (id: string, allowed = true) => syncSharedAlert(
    store(db).collection("programTravelLegs").doc(id), f.alerts,
    async () => allowed);
  await sync("leg-2");
  await sync("leg-1");
  assert.equal(f.made(), 1);
  assert.equal(stored(db, "leg-2").flightAlertSubscriptionId ?? null, null);
  // The first guest is on the way: the next one keeps the alert alive.
  db.updateDoc("programTravelLegs/leg-1", {readiness: "dispatched"});
  await sync("leg-1");
  await sync("leg-2");
  assert.equal(f.live.size, 1);
  assert.ok(stored(db, "leg-2").flightAlertSubscriptionId);
  // A wedding taken off the list, or a spent day, releases it.
  await sync("leg-2", false);
  assert.equal(f.live.size, 0);
});

test("switching alerts off deletes what is left, and reads no key otherwise",
  async () => {
    const f = remote();
    const quiet = seeded({"leg-1": leg()});
    assert.equal(await releaseFlightAlerts(store(quiet), async () => {
      throw new Error("no secret access without a subscription");
    }), 0);
    const db = seeded({"leg-1": leg()});
    await syncSharedAlert(store(db).collection("programTravelLegs")
      .doc("leg-1"), f.alerts, async () => true);
    assert.equal(f.live.size, 1);
    assert.equal(await releaseFlightAlerts(store(db), async () =>
      ({apiKey: "key", webhookSecret: "s3cret"}), () => f.alerts), 1);
    assert.equal(f.live.size, 0);
    assert.equal(stored(db).flightAlertSubscriptionId, null);
  });

const policy: FlightAlertsPolicy = {schema: "catch.flight-policy/v1",
  mode: "alerts", programIds: "all", startsAt: iso(NOW - 1000),
  expiresAt: iso(NOW + 30 * 86_400_000), maxRequestsPerDay: 1000,
  maxAlertsPerDay: 2};

test("live tracking needs its dates and both daily limits", () => {
  const read = (value: unknown, at = NOW) =>
    readFlightProviderPolicy(JSON.stringify(value), at);
  assert.deepEqual(read(policy), policy);
  assert.ok(read({...policy, programIds: ["program-1"]}));
  for (const bad of [{...policy, programIds: []}, {...policy, programIds: "*"},
    {...policy, maxAlertsPerDay: 0}, {...policy, maxAlertsPerDay: undefined},
    {...policy, maxRequestsPerDay: 20_001}, {...policy, legIds: ["leg-1"]},
    {...policy, mode: "toString"},
    {...policy, expiresAt: iso(NOW + 400 * 86_400_000)}]) {
    assert.equal(read(bad), null, JSON.stringify(bad));
  }
  assert.equal(read(policy, NOW + 31 * 86_400_000), null);
});

test("a day's alerts are counted, then subscriptions stop", async () => {
  const db = new FakeFirestore({});
  const today = Date.now();
  assert.equal(await alertsLeft(store(db), policy, today), true);
  await countFlightAlert(store(db));
  await countFlightAlert(store(db));
  assert.equal(await alertsLeft(store(db), policy, today), false);
  assert.equal(await alertsLeft(store(db), policy, today + 86_400_000), true);
});

test("departures, trains and untracked weddings cost nothing", async () => {
  const db = seeded({"departure": leg({kind: "outbound"}),
    "train": leg({flightNumber: "12951"}),
    "elsewhere": leg({programId: "program-2"})});
  await refreshDueFlightLegs(store(db), {now: () => new Date(NOW),
    apiKey: () => "key", deferUntracked: true, allowsLeg: (programId) => programId === "program-1",
    fetchStatus: async () => {
      throw new Error("must not be paid for");
    }});
  assert.equal(stored(db, "departure").flightNextRefreshAt, null);
  assert.equal(stored(db, "train").flightNextRefreshAt, null);
  // Moved on, so it does not hold up the flights behind it.
  assert.ok(stored(db, "elsewhere").flightNextRefreshAt!.toMillis() > NOW);
});
