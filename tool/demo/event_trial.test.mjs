import assert from "node:assert/strict";
import test from "node:test";
import {main, newRunId, parseArgs} from "./event_trial.mjs";
import {nextSaturday} from "./lib/event_trial/events.mjs";
import {castOf, findTrial, phoneFor, removeTrial} from "./lib/event_trial/people.mjs";
import {DEV_PROJECT, loginHelp, openAdmin, targetFor} from "./lib/event_trial/world.mjs";

test("a trial runs on dev or the local emulators, and nothing names production", () => {
  assert.equal(targetFor({emulator: false}).projectId, DEV_PROJECT);
  assert.match(targetFor({emulator: true}).functions, /^http:\/\/127\.0\.0\.1:/u);
  assert.throws(() => targetFor({emulator: false}, {dev: "another-project"}), /nothing was run/u);
  assert.throws(() => targetFor({emulator: false}, {dev: DEV_PROJECT, prod: DEV_PROJECT}), /nothing was run/u);
  for (const extra of [["--env", "prod"], ["--project", "x"], ["--allow-prod"]]) assert.throws(() => parseArgs(extra), /only runs on dev/u);
});

test("a dev run refuses to start with an emulator set", () => {
  const before = process.env.FIRESTORE_EMULATOR_HOST;
  process.env.FIRESTORE_EMULATOR_HOST = "127.0.0.1:8080";
  try {
    assert.throws(() => openAdmin(targetFor({emulator: false})), /An emulator is set/u);
  } finally {
    if (before === undefined) delete process.env.FIRESTORE_EMULATOR_HOST;
    else process.env.FIRESTORE_EMULATOR_HOST = before;
  }
});

test("without --apply it says what it would do and stops", async () => {
  const lines = [];
  assert.equal(await main([], (line) => lines.push(line)), 0);
  assert.match(lines.join("\n"), /Nothing has been changed/u);
  assert.match(lines.join("\n"), /32 players, 4 courts/u);
  assert.match(lines.join("\n"), /24-hour hackathon/u);
});

test("arguments that make no sense are refused", () => {
  assert.throws(() => parseArgs(["--only", "wedding"]), /tournament or hackathon/u);
  assert.throws(() => parseArgs(["--remove"]), /a run's name/u);
  assert.throws(() => parseArgs(["--remove", "users"]), /a run's name/u);
  const runId = newRunId(new Date("2030-01-05T09:30:00Z"));
  assert.match(runId, /^trial-20300105-0930-[a-z0-9]{4}$/u);
  assert.equal(parseArgs(["--remove", runId]).remove, runId);
});

test("everyone is made up, with a phone number kept for fiction", () => {
  const cast = castOf("trial-20300105-0930-ab12", 312, 60);
  const people = [cast.host, ...cast.judges, ...cast.guests];
  assert.equal(people.length, 63);
  for (const field of ["uid", "phone", "name"]) assert.equal(new Set(people.map((person) => person[field])).size, 63, field);
  assert.ok(people.every(({phone}) => /^\+131255501\d\d$/u.test(phone)));
  assert.equal(phoneFor(312, 5), "+13125550105");
  assert.throws(() => castOf("trial-20300105-0930-ab12", 312, 91), /at most 90/u);
});

test("the event is on a Saturday at least two days away", () => {
  assert.equal(nextSaturday(new Date("2030-01-02T06:00:00Z")), "2030-01-05");
  assert.equal(nextSaturday(new Date("2030-01-04T06:00:00Z")), "2030-01-12");
});

test("removing a run stops at anything that isn't marked as made up", async () => {
  const runId = "trial-20300105-0930-ab12";
  const dbWith = (users) => ({collection: (name) => ({where: () => ({get: async () => ({docs: name === "users" ? users : []})})}), listCollections: async () => []});
  const user = (id, synthetic) => ({id, ref: {path: `users/${id}`}, data: () => ({synthetic, phoneNumber: "+13125550105"})});
  await assert.rejects(findTrial({db: dbWith([user(`${runId}-host`, false)])}, runId), /isn't marked as made up/u);
  await assert.rejects(findTrial({db: dbWith([user("someone-else", true)])}, runId), /isn't from this trial/u);
  assert.deepEqual((await findTrial({db: dbWith([user(`${runId}-host`, true)])}, runId)).uids, [`${runId}-host`]);
});

test("removing a run follows its own ids, never a phone number, until background work is quiet", async () => {
  const runId = "trial-20300105-0930-ab12";
  const rows = new Map(Object.entries({
    [`users/${runId}-host`]: {synthetic: true, seedPrefix: runId, phoneNumber: "+13125550100"},
    "organizers/org": {synthetic: true, seedPrefix: runId}, "events/event": {organizerId: "org"},
    "eventAttendees/a": {eventId: "event", phoneE164: "+13125550100"}, "eventAttendees/other": {eventId: "else", phoneE164: "+13125550100"},
  }));
  const ref = (path) => ({path, id: path.split("/")[1], parent: {id: path.split("/")[0]}});
  const docs = (name, fits) => [...rows].filter(([path, row]) => path.startsWith(`${name}/`) && fits(row)).map(([path, row]) => ({id: ref(path).id, ref: ref(path), data: () => row}));
  const collection = (id) => ({id, where: (field, how, value) => ({get: async () => ({docs: docs(id, (row) => how === "in" ? value.includes(row[field]) : row[field] === value)})})});
  let rewrites = 1;
  const db = {collection, doc: ref, listCollections: async () => [...new Set([...rows.keys()].map((path) => path.split("/")[0]))].map(collection),
    recursiveDelete: async ({path}) => {
      rows.delete(path);
      if (path === "eventAttendees/a" && rewrites-- > 0) rows.set("hostContactSummaries/again", {organizerId: "org"});
    }};
  const removed = [];
  const left = await removeTrial({db, auth: {deleteUsers: async (uids) => removed.push(...uids)}, bucket: {deleteFiles: async () => {}}}, await findTrial({db}, runId), 0);
  assert.equal(left, 0);
  assert.deepEqual(removed, [`${runId}-host`]);
  assert.deepEqual([...rows.keys()], ["eventAttendees/other"]);
});

test("a login that can't run a trial is told what to do", () => {
  assert.match(loginHelp("Could not load the default credentials."), /application-default login/u);
  assert.match(loginHelp("Permission 'iam.serviceAccounts.signBlob' denied"), /Token Creator/u);
  assert.match(loginHelp("App Check token is invalid"), /DEBUG_TOKEN/u);
  assert.equal(loginHelp("16 pairs were expected"), null);
});
