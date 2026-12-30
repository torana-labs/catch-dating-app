import assert from "node:assert/strict";
import test from "node:test";
import type {Firestore} from "firebase-admin/firestore";
import type {FcmParams} from "../../platform/push/notifications";
import {FakeFirestore} from "../../platform/testing/programFirestore";
import {roundupCopy, roundupDay, sendWeeklyRoundups} from "./weeklyRoundup";
import {seededRecords} from "../../platform/testing/storedRecord";

const IST = "Asia/Kolkata";
// Thursday 31 December 2026, 6 pm in Mumbai.
const THURSDAY = Date.parse("2026-12-31T18:00:00+05:30");
const HOUR = 60 * 60 * 1000;
const mumbai = {marketId: "in-mh-mumbai", slug: "mumbai", timeZone: IST,
  launchStatus: "launched"} as const;

const plan = (format: string, inHours: number) => ({format,
  startTime: new Date(THURSDAY + inHours * HOUR).toISOString()});
const city = (plans: unknown[], status = "live") =>
  ({cityLabel: "Mumbai", status, plans}) as never;
const week = [plan("run", 12), plan("run", 40), plan("dinner", 50),
  plan("games", 60), plan("other", 70)];

test("the round-up goes out on Thursday evening, city time", () => {
  assert.equal(roundupDay(IST, THURSDAY), "2026-12-31");
  assert.equal(roundupDay(IST, THURSDAY + HOUR - 1), "2026-12-31");
  for (const hours of [-1, 1, 24, -24]) {
    assert.equal(roundupDay(IST, THURSDAY + hours * HOUR), null);
  }
  assert.equal(roundupDay("Australia/Sydney", THURSDAY), null);
  assert.equal(roundupDay("Australia/Sydney",
    Date.parse("2026-12-31T18:30:00+11:00")), "2026-12-31");
});

test("it counts the next seven days, and stays quiet in a thin week", () => {
  assert.deepEqual(roundupCopy(city([...week, plan("run", -1),
    plan("run", 7 * 24)]), THURSDAY), {title: "5 plans in Mumbai this week",
    body: "2 runs, 1 dinner and 2 more. Open Explore to pick one."});
  assert.deepEqual(roundupCopy(city([plan("other", 1), plan("other", 2),
    plan("other", 3)]), THURSDAY), {title: "3 plans in Mumbai this week",
    body: "Open Explore to pick one."});
  assert.equal(roundupCopy(city([plan("run", 1), plan("run", 2),
    plan("run", 3)]), THURSDAY)?.body,
  "3 runs. Open Explore to pick one.");
  assert.equal(roundupCopy(city(week.slice(0, 2)), THURSDAY), null);
  assert.equal(roundupCopy(city(week, "launchingSoon"), THURSDAY), null);
});

function world(patch: Record<string, Record<string, unknown>> = {}) {
  const person = (uid: string, data: Record<string, unknown>) => (seededRecords({
    [`users/${uid}`]: {prefsWeeklyDigest: true, city: "in-mh-mumbai", ...data},
    [`users/${uid}/pushInstallations/${uid}-phone`]:
      {appRole: "consumer", token: `${uid}-phone`},
  }));
  const db = new FakeFirestore({
    "cityPlans/mumbai": city(week) as Record<string, unknown>,
    ...person("guest-1", {}), ...person("guest-2", {}),
    ...person("guest-3", {}),
    ...person("never-asked", {prefsWeeklyDigest: false}),
    ...person("elsewhere", {city: "in-mp-indore"}),
    ...person("deleted", {deleted: true}),
    ...patch,
  });
  const rung: FcmParams[] = [];
  const run = (now = THURSDAY) => sendWeeklyRoundups({
    db: () => db as unknown as Firestore, now: () => now, pageSize: 2,
    sendToDevice: async (push) => {
      rung.push(push);
    }}, [mumbai]);
  return {db, rung, run};
}

test("only people who turned it on, in that city, hear once a week",
  async () => {
    const {db, rung, run} = world();
    assert.equal(await run(), 3);
    assert.deepEqual(rung.map((push) => push.token).sort(),
      ["guest-1-phone", "guest-2-phone", "guest-3-phone"]);
    assert.equal(rung[0].type, "weeklyRoundup");
    const entry = (uid: string) => db.getDoc(`notifications/${uid}/items/` +
      "organizerUpdate_weeklyRoundup_2026-12-31");
    assert.equal(entry("guest-1")?.title, "5 plans in Mumbai this week");
    assert.equal(entry("guest-1")?.type, "organizerUpdate",
      "an installed app that doesn't know a type can't open Activity at all");
    assert.equal(entry("never-asked"), undefined);
    // A retried run finds everyone already told.
    assert.equal(await run(THURSDAY + 60_000), 0);
    assert.equal(rung.length, 3);
  });

test("nothing goes out at another hour, or before the city's plans exist",
  async () => {
    const {db, rung, run} = world();
    assert.equal(await run(THURSDAY + HOUR), 0);
    db.deleteDoc("cityPlans/mumbai");
    assert.equal(await run(), 0);
    assert.equal(rung.length, 0);
  });
