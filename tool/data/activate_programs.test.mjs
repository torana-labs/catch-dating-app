import assert from "node:assert/strict";
import test from "node:test";
import {createFunctionsRequire} from "../lib/repo_paths.mjs";
import {applyPlan, buildPlan, main, programChange} from "./activate_programs.mjs";

const {FakeFirestore} = createFunctionsRequire()("./lib/platform/testing/programFirestore.js");

const program = (overrides = {}) => ({organizerId: "o1", title: "Wedding weekend",
  status: "draft", capabilities: ["arrivalsTransport"], updatedAt: 1, revision: 3, ...overrides});
const world = () => new FakeFirestore({
  "organizerPrograms/draft": program(),
  "organizerPrograms/live": program({status: "active"}),
  "organizerPrograms/ready": program({status: "active",
    capabilities: ["arrivalsTransport", "messaging"]}),
  "organizerPrograms/old": program({status: "archived"}),
  "organizerPrograms/done": program({status: "completed"}),
});

test("activates drafts, adds messaging to live programs, and leaves ended ones", async () => {
  const db = world();
  const plan = await buildPlan(db);
  assert.deepEqual(plan.summary, {programs: 5, toActivate: 1, toGainMessaging: 2, held: 0, unchanged: 3});
  assert.equal(db.getDoc("organizerPrograms/draft").status, "draft", "planning writes nothing");
  assert.deepEqual(await applyPlan(db, plan, () => 9), {updated: 2, held: 0, unchanged: 0});
  assert.deepEqual(db.getDoc("organizerPrograms/draft"), program({status: "active",
    capabilities: ["arrivalsTransport", "messaging"], updatedAt: 9, revision: 4}));
  assert.equal(db.getDoc("organizerPrograms/live").revision, 4);
  assert.deepEqual(db.getDoc("organizerPrograms/old"), program({status: "archived"}));
  assert.deepEqual(db.getDoc("organizerPrograms/done"), program({status: "completed"}));
  assert.deepEqual((await buildPlan(db)).updates, [], "a rerun has nothing to do");
});

test("a program archived after planning stays archived", async () => {
  const db = world();
  const plan = await buildPlan(db);
  db.updateDoc("organizerPrograms/draft", {status: "archived"});
  assert.deepEqual(await applyPlan(db, plan, () => 9), {updated: 1, held: 0, unchanged: 1});
  assert.equal(db.getDoc("organizerPrograms/draft").status, "archived");
});

test("a program without stored capabilities gains only messaging", () => {
  assert.deepEqual(programChange({status: "active"}), {capabilities: ["messaging"]});
});

const moment = (programId, status) => ({scopeKind: "program", scopeId: programId,
  name: "Doors open soon", status});

test("a program whose armed message could send is held and named", async () => {
  const db = world();
  db.setDoc("organizerMoments/m1", moment("draft", "armed"));
  db.setDoc("organizerMoments/m2", moment("live", "draft"));
  const plan = await buildPlan(db);
  assert.equal(plan.summary.held, 1);
  assert.deepEqual(plan.held, [{programId: "draft",
    armed: [{momentId: "m1", name: "Doors open soon"}]}]);
  assert.deepEqual(plan.updates.map(({programId}) => programId), ["live"]);
  await applyPlan(db, plan, () => 9);
  assert.equal(db.getDoc("organizerPrograms/draft").status, "draft");
  const agreed = {includeArmed: true};
  await applyPlan(db, await buildPlan(db, agreed), () => 9, agreed);
  assert.equal(db.getDoc("organizerPrograms/draft").status, "active");
});

test("a message armed after planning holds its program", async () => {
  const db = world();
  const plan = await buildPlan(db);
  db.setDoc("organizerMoments/m1", moment("draft", "armed"));
  assert.deepEqual(await applyPlan(db, plan, () => 9), {updated: 1, held: 1, unchanged: 0});
  assert.equal(db.getDoc("organizerPrograms/draft").status, "draft");
});

test("the command holds armed programs unless told otherwise, and only reads", async () => {
  const db = world();
  db.setDoc("organizerMoments/m1", moment("draft", "armed"));
  const admin = {initializeApp: () => {}, firestore: () => db};
  const run = (...flags) => main(["--project", "demo-programs", "--json", ...flags], {admin});
  assert.equal((await run()).summary.held, 1);
  assert.equal((await run("--include-armed")).summary.toActivate, 1);
  assert.equal(db.getDoc("organizerPrograms/draft").status, "draft");
});
