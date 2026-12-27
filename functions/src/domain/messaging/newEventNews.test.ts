import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp, type Firestore} from "firebase-admin/firestore";
import type {FcmParams} from "../../platform/push/notifications";
import {FakeFirestore, type FakeData} from
  "../../platform/testing/programFirestore";
import {announceNewEvent, sendDueNewEventNews} from "./newEventNews";
import {dispatchPendingOrganizerFollowerUpdatesHandler,
  type OrganizerPostDeliveryDeps} from "./organizerPostDelivery";

const at = (iso: string) => Date.parse(iso);
const EVENING = at("2026-12-10T18:00:00+05:30");
const NIGHT = at("2026-12-10T23:00:00+05:30");
const MORNING = at("2026-12-11T08:15:00+05:30");
const MINUTE = 60_000;
const NEWS = "newEventNews/event-1";

/** Followers who live in Mumbai, each with a phone, unless changed. */
function world(people: Record<string, {user?: FakeData; follow?: FakeData;
  phone?: false}> = {asha: {}}, patch: Record<string, FakeData> = {}) {
  const db = new FakeFirestore({
    "organizers/org-1": {name: "Sunday Social"},
    "events/event-1": {organizerId: "org-1", publicationState: "published",
      status: "active", startTime: Timestamp.fromMillis(
        at("2026-12-13T07:00:00+05:30")),
      eventFormat: {activityKind: "dinner"},
      meetingLocation: {name: "East Gate"}},
    ...Object.fromEntries(Object.entries(people).flatMap(([uid, change]) => [
      [`users/${uid}`, {prefsOrganizerUpdates: true, city: "in-mh-mumbai",
        ...change.user}],
      ...(change.phone === false ? [] : [[
        `users/${uid}/pushInstallations/${uid}-phone`,
        {appRole: "consumer", token: `${uid}-phone`}]]),
      [`organizerFollows/org-1_${uid}`, {organizerId: "org-1", uid,
        status: "active", pushNotificationsEnabled: true,
        followedAt: Timestamp.fromMillis(EVENING - 1000 * MINUTE),
        ...change.follow}],
    ])),
    ...patch,
  });
  const clock = {millis: NIGHT};
  const rung: FcmParams[] = [];
  const blocked = new Set<string>();
  const deps = {
    firestore: () => db as unknown as Firestore,
    now: () => Timestamp.fromMillis(clock.millis),
    serverTimestamp: () => Timestamp.fromMillis(clock.millis) as never,
    sendNotification: async (push: FcmParams) => {
      rung.push(push);
    },
    hasBlockingRelationship: async (_db: unknown, _host: string,
      [uid]: string[]) => blocked.has(uid),
    pageSize: 2,
  };
  return {db, clock, rung, blocked, deps,
    entry: (uid: string) =>
      db.getDoc(`notifications/${uid}/items/organizerUpdate_event-1`),
    tokens: () => rung.map(({token}) => token).sort(),
    dueAt: () => (db.getDoc(NEWS)?.dueAt as Timestamp).toMillis(),
    create: (at = clock.millis) => {
      clock.millis = at;
      return announceNewEvent({eventId: "event-1", organizerId: "org-1",
        authorUid: "host"}, deps);
    },
    job: (at: number) => {
      clock.millis = at;
      return sendDueNewEventNews(deps);
    }};
}

test("in the daytime every follower hears at once, and nothing is left",
  async () => {
    const w = world({asha: {}, dev: {}, mira: {}, host: {},
      muted: {follow: {pushNotificationsEnabled: false}},
      off: {user: {prefsOrganizerUpdates: false}},
      left: {follow: {status: "inactive"}}, gone: {user: {deleted: true}},
      late: {follow: {followedAt: Timestamp.fromMillis(EVENING + 1)}}});
    await w.create(EVENING);
    assert.deepEqual(w.tokens(), ["asha-phone", "dev-phone", "mira-phone"]);
    const push = w.rung[0];
    assert.equal(push.title, "Sunday Social posted an event");
    assert.match(push.body, / at East Gate\.$/u);
    assert.equal(push.eventId, "event-1");
    for (const uid of ["asha", "muted", "off"]) {
      assert.equal(w.entry(uid)?.type, "organizerUpdate", uid);
    }
    for (const uid of ["host", "left", "gone", "late"]) {
      assert.equal(w.entry(uid), undefined, uid);
    }
    assert.equal(w.db.getDoc(NEWS), undefined);
  });

test("at night it waits for 8 am where each follower lives", async () => {
  // 11 pm in Mumbai is already morning-to-be in Sydney: 4:30 am.
  const w = world({asha: {}, sydney: {user: {city: "au-nsw-sydney"}},
    muted: {follow: {pushNotificationsEnabled: false}}});
  await w.create(NIGHT);
  assert.deepEqual(w.tokens(), []);
  assert.equal(w.entry("asha"), undefined);
  assert.ok(w.entry("muted"), "a phone that wouldn't ring needs no wait");
  const sydney = w.dueAt();
  assert.ok(sydney >= at("2026-12-11T08:00:00+11:00") &&
    sydney <= at("2026-12-11T08:15:00+11:00"));

  await w.job(sydney - MINUTE);
  assert.deepEqual(w.tokens(), []);
  await w.job(sydney);
  assert.deepEqual(w.tokens(), ["sydney-phone"]);
  const mumbai = w.dueAt();
  assert.ok(mumbai >= at("2026-12-11T08:00:00+05:30") && mumbai <= MORNING);
  await w.job(mumbai);
  assert.deepEqual(w.tokens(), ["asha-phone", "sydney-phone"]);
  assert.equal(w.db.getDoc(NEWS), undefined, "nobody is left waiting");
});

test("nobody hears twice when an event is edited or announced again",
  async () => {
    const w = world({asha: {}, dev: {}});
    await w.create(NIGHT);
    await w.create(NIGHT + MINUTE);
    w.db.updateDoc("events/event-1", {meetingLocation: {name: "West Gate"}});
    await w.job(MORNING);
    assert.deepEqual(w.tokens(), ["asha-phone", "dev-phone"]);
    assert.match(w.rung[0].body, /West Gate/u, "the morning has the edit");
    await w.create(MORNING + MINUTE);
    assert.equal(w.rung.length, 2);
    assert.equal(w.db.getDoc(NEWS), undefined);
  });

const changes: Record<string, FakeData | null> = {
  "is private again": {publicationState: "private"},
  "is canceled": {status: "cancelled"},
  "has started": {startTime: Timestamp.fromMillis(MORNING - MINUTE)},
  "moved to another organizer": {organizerId: "org-2"},
  "was deleted": null,
};
for (const [what, change] of Object.entries(changes)) {
  test(`by morning the event ${what}, so nobody hears`, async () => {
    const w = world();
    await w.create(NIGHT);
    if (change) w.db.updateDoc("events/event-1", change);
    else w.db.deleteDoc("events/event-1");
    await w.job(MORNING);
    assert.deepEqual(w.rung, []);
    assert.equal(w.entry("asha"), undefined);
    assert.equal(w.db.getDoc(NEWS), undefined, "it isn't kept either");
  });
}

test("by morning a follower may have changed their mind", async () => {
  const w = world({asha: {}, blocker: {}, off: {}, left: {}, muted: {}});
  await w.create(NIGHT);
  w.blocked.add("blocker");
  w.db.updateDoc("users/off", {prefsOrganizerUpdates: false});
  w.db.updateDoc("organizerFollows/org-1_left", {status: "inactive"});
  w.db.updateDoc("organizerFollows/org-1_muted",
    {pushNotificationsEnabled: false});
  await w.job(MORNING);
  assert.deepEqual(w.tokens(), ["asha-phone"]);
  assert.equal(w.entry("blocker"), undefined);
  assert.equal(w.entry("left"), undefined);
});

test("an event before the morning goes in Activity without ringing",
  async () => {
    const w = world();
    w.db.updateDoc("events/event-1", {startTime: Timestamp.fromMillis(
      at("2026-12-11T06:30:00+05:30"))});
    await w.create(NIGHT);
    assert.ok(w.entry("asha"));
    assert.deepEqual(w.rung, []);
    assert.equal(w.db.getDoc(NEWS), undefined);
  });

test("an interrupted run is taken up again, by one run at a time",
  async () => {
    const w = world({asha: {}, dev: {}});
    const send = w.deps.hasBlockingRelationship;
    w.deps.hasBlockingRelationship = async (db, host, [uid]) => {
      if (uid === "dev") throw new Error("unavailable");
      return send(db, host, [uid]);
    };
    await w.create(EVENING);
    assert.deepEqual(w.tokens(), ["asha-phone"], "one failure stops nobody");
    let checks = 0;
    w.deps.hasBlockingRelationship = async (...asked) => {
      checks += 1;
      return send(...asked);
    };
    await w.job(EVENING + 5 * MINUTE);
    assert.equal(w.rung.length, 1, "not while a run may still be going");
    await Promise.all([w.job(EVENING + 10 * MINUTE),
      w.job(EVENING + 10 * MINUTE)]);
    assert.equal(checks, 2, "each follower is looked at by one run");
    assert.deepEqual(w.tokens(), ["asha-phone", "dev-phone"]);
    assert.equal(w.db.getDoc(NEWS), undefined);
  });

test("the follower update job sends what waited for the morning", async () => {
  const w = world();
  await w.create(NIGHT);
  w.clock.millis = MORNING;
  await dispatchPendingOrganizerFollowerUpdatesHandler(
    w.deps as unknown as OrganizerPostDeliveryDeps);
  assert.deepEqual(w.tokens(), ["asha-phone"]);
});
