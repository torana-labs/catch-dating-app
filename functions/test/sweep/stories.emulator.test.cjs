"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const test = require("node:test");
const {jobVerdict} = require("./jobs.cjs");
const reviewed = require("./reviewed.json");
const {runApart} = require("./runApart.cjs");

// A plain path, so CI sees that any change to a Function reaches this test.
const needsEmulator = !process.env.FIRESTORE_EMULATOR_HOST && "needs the Firestore emulator";
const files = fs.readdirSync(path.join(__dirname, "stories")).filter((file) => file !== "common.cjs").map((file) => file.replace(".cjs", ""));

test("work that takes several steps can be finished, and so can the jobs each step starts", {skip: needsEmulator, timeout: 15 * 60 * 1000}, async () => {
  const reports = await runApart("stories.cjs", files.map((file) => ["--jobs", "--losing", `--file=${file}`]));
  const failed = reports.flatMap((report) => report.failed);
  assert.equal(failed.length, 0, `\n${failed.map(({title, why}) => `${title}: ${why}`).join("\n")}\nSee docs/testing/function_sweep.md.`);
  assert.deepEqual(reports.flatMap(({repeats}) => repeats).map(({title, name, why}) => `${title}: ${name} ${why}`), [],
    "an app sends a request again when its answer never arrives; the second must get the same answer and make nothing new");
  const reached = new Set(reports.flatMap((report) => report.reached));
  assert.deepEqual(reviewed.inStories.filter((name) => !reached.has(name)), [],
    "no story reaches these any more; correct \"inStories\" in reviewed.json");
  assert.deepEqual([...reached].filter((name) => name in reviewed.unreached), [],
    "a story reaches these now; move them from \"unreached\" to \"inStories\" in reviewed.json");
  const started = new Set(reports.flatMap((report) => report.started));
  assert.ok(started.size > 150, `only ${started.size} jobs were started`);
  const news = jobVerdict(reports.flatMap((report) => report.troubles), reviewed, {all: false});
  assert.equal(news.length, 0, `\n${news.join("\n")}\nSee docs/testing/function_sweep.md.`);
});
