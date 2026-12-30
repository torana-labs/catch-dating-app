"use strict";

const assert = require("node:assert/strict");
const test = require("node:test");
const {jobVerdict} = require("./jobs.cjs");
const reviewed = require("./reviewed.json");
const {runApart} = require("./runApart.cjs");

// A plain path, so CI sees that any change to a Function reaches this test.
const needsEmulator = !process.env.FIRESTORE_EMULATOR_HOST && "needs the Firestore emulator";
const PROCESSES = 5;

test("every job nobody starts does its work, even twice", {skip: needsEmulator, timeout: 15 * 60 * 1000}, async () => {
  const reports = await runApart("jobs.cjs", Array.from({length: PROCESSES}, (_, index) => [`--shard=${index + 1}/${PROCESSES}`]));
  const rows = reports.flatMap((report) => report.rows);
  assert.ok(rows.length > 250, `only ${rows.length} jobs were run`);
  const news = jobVerdict(rows.flatMap(({name, broken}) => broken.map((fault) => ({name, ...fault}))), reviewed);
  assert.equal(news.length, 0, `\n${news.join("\n")}\nSee docs/testing/function_sweep.md.`);
});
