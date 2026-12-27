import assert from "node:assert/strict";
import test from "node:test";
import {createFunctionsRequire} from "../lib/repo_paths.mjs";
import {applyPlan, buildPlan} from "./copy_program_functions_to_events.mjs";

const {FakeFirestore} = createFunctionsRequire()("./lib/platform/testing/programFirestore.js");
const {programFunctionOf} = createFunctionsRequire()("./lib/platform/records/programEvents.js");
const {Timestamp} = createFunctionsRequire()("firebase-admin/firestore");

const at = (millis) => Timestamp.fromMillis(millis);
const fn = (overrides = {}) => ({programId: "p1", organizerId: "o1", name: "Sangeet",
  startsAt: at(1_800_000_000_000), endsAt: at(1_800_010_000_000), venueName: "Lakeside Lawn",
  status: "scheduled", createdAt: at(1), updatedAt: at(2), revision: 4, ...overrides});
const world = (overrides = {}) => new FakeFirestore({
  "organizerPrograms/p1": {organizerId: "o1", timezone: "Asia/Kolkata"},
  "programFunctions/f1": fn(),
  "programFunctions/f2": fn({name: "Dinner", status: "completed", dressCode: "Festive",
    instructions: "Use gate 2.", venueNotes: "Service gate", invitationMode: "selectedGuests",
    checkInEnabled: false, expectedCount: 180, checkedInCount: 42, revision: 9,
    venueLocation: {name: "Lakeside Lawn", address: "12 Lake Road",
      latitude: 24.5, longitude: 73.7}}),
  ...overrides});

test("copies every function under its own id, with old gaps filled as they read", async () => {
  const db = world();
  const plan = await buildPlan(db);
  assert.deepEqual(plan.summary, {functions: 2, toCreate: 2, toRefresh: 0, current: 0,
    newerInEvents: 0, problems: 0});
  assert.equal(db.getDoc("events/f1"), undefined, "planning writes nothing");
  assert.deepEqual(await applyPlan(db, plan), {created: 2, refreshed: 0, unchanged: 0});
  const first = programFunctionOf(db.getDoc("events/f1"));
  assert.equal(first.invitationMode, "allGuests");
  assert.equal(first.checkInEnabled, true);
  const second = programFunctionOf(db.getDoc("events/f2"));
  const source = db.getDoc("programFunctions/f2");
  for (const [field, value] of Object.entries(source)) assert.deepEqual(second[field], value, field);
  assert.equal((await buildPlan(db)).summary.current, 2, "a rerun has nothing to copy");
});

test("a rerun brings over later edits to the original, and never undoes newer ones", async () => {
  const db = world();
  await applyPlan(db, await buildPlan(db));
  db.updateDoc("programFunctions/f1", {name: "Sangeet night", revision: 5});
  db.updateDoc("events/f2", {name: "Gala dinner", "programDetails.revision": 10});
  const plan = await buildPlan(db);
  assert.equal(plan.summary.toRefresh, 1);
  assert.equal(plan.summary.newerInEvents, 1);
  assert.deepEqual(await applyPlan(db, plan), {created: 0, refreshed: 1, unchanged: 0});
  assert.equal(db.getDoc("events/f1").name, "Sangeet night");
  assert.equal(db.getDoc("events/f1").setupRevision, 2);
  assert.equal(db.getDoc("events/f2").name, "Gala dinner");
});

test("an edit made between planning and copying wins", async () => {
  const db = world();
  await applyPlan(db, await buildPlan(db));
  db.updateDoc("programFunctions/f1", {revision: 5});
  const plan = await buildPlan(db);
  db.updateDoc("events/f1", {name: "Edited in the app", "programDetails.revision": 6});
  assert.deepEqual(await applyPlan(db, plan), {created: 0, refreshed: 0, unchanged: 1});
  assert.equal(db.getDoc("events/f1").name, "Edited in the app");
});

test("reports what it can't copy, and leaves an ordinary event alone", async () => {
  const ordinary = {organizerId: "o1", name: "Quiz night", publicationState: "published"};
  const db = world({
    "events/f1": ordinary,
    "programFunctions/lost": fn({programId: "gone"}),
    "programFunctions/long": fn({name: "x".repeat(121)}),
  });
  const plan = await buildPlan(db);
  assert.deepEqual(plan.problems.map(({functionId}) => functionId).sort(), ["f1", "long", "lost"]);
  assert.match(plan.problems.find(({functionId}) => functionId === "long").reason, /name/);
  assert.deepEqual(plan.copies.map(({functionId}) => functionId), ["f2"]);
  await applyPlan(db, plan);
  assert.deepEqual(db.getDoc("events/f1"), ordinary);
});
