import assert from "node:assert/strict";
import test from "node:test";
import {HttpsError} from "firebase-functions/v2/https";
import {AudienceTestStore} from
  "../../audience/organizerAudienceTestStore";
import {saveEventGuestOptionsHandler} from "./guestOptions";
import {engineInputsForPlan} from "./assignmentPrimitiveControls";

const PLAN = "eventSuccessPlans/event-1";
const pools = {kind: "pools", poolSize: 4, matchMinutes: 20,
  changeoverMinutes: 5, thirdPlace: false};

function harness(plan: Record<string, unknown> | null = {}) {
  const store = new AudienceTestStore({
    // It started and has guests, so the rest of its setup is closed.
    "events/event-1": {organizerId: "org-1", bookedCount: 12,
      startTime: {_seconds: 1, _nanoseconds: 0}},
    "organizers/org-1": {hostUserId: "host-1", hostUserIds: [],
      hostProfiles: []},
    ...plan && {[PLAN]: {eventId: "event-1", organizerId: "org-1",
      status: "live", selectedModuleIds: [], progression: pools,
      result: {kind: "match", allowDraw: true}, ...plan}},
  });
  const save = (data: object, uid = "host-1") => saveEventGuestOptionsHandler(
    {auth: {uid}, data: {eventId: "event-1", messages: [], guestPhotos: false,
      ...data}} as never,
    {firestore: () => store.asFirestore(), serverTimestamp: () => "now",
      checkRateLimit: async () => undefined} as never);
  return {store, save};
}

const refused = (code: string, words = /./u) => (error: unknown) =>
  error instanceof HttpsError && error.code === code &&
  words.test(error.message);

test("a host changes them while the event runs, and nothing else", async () => {
  const {store, save} = harness();
  const before = {...store.docs[PLAN]};
  assert.deepEqual(
    await save({messages: ["start", "upNext", "results"], guestPhotos: true}),
    {eventId: "event-1", saved: true});
  assert.deepEqual(store.docs[PLAN], {...before, updatedAt: "now",
    messages: ["start", "upNext", "results"], guestPhotos: true});
});

test("refuses what the event has nothing to say about", async () => {
  await assert.rejects(harness({progression: {kind: "continuous"},
    result: {kind: "none"}}).save({messages: ["upNext"]}),
  refused("failed-precondition", /no rounds, matches or stage turns/u));
  await assert.rejects(harness({progression: {kind: "rounds"},
    result: {kind: "none"}}).save({messages: ["results"]}),
  refused("failed-precondition", /doesn't record any/u));
  const reveal = harness({selectedModuleIds: ["live_reveal"]});
  await assert.rejects(reveal.save({messages: ["start"]}),
    refused("failed-precondition", /surprise/u));
  await reveal.save({messages: ["results"]});
  assert.deepEqual(reveal.store.docs[PLAN].messages, ["results"]);
});

test("only the organizer's managers, and only with a plan", async () => {
  await assert.rejects(harness().save({}, "guest-1"),
    refused("permission-denied"));
  await assert.rejects(harness(null).save({}),
    refused("failed-precondition"));
});

test("a plan's setup refuses messages it can't send", () => {
  assert.throws(() => engineInputsForPlan({messages: ["upNext"],
    progression: {kind: "continuous"}, result: {kind: "none"}}),
  refused("failed-precondition", /no rounds, matches or stage turns/u));
});
