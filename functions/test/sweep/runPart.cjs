"use strict";

// One of three equal parts of the sweep, each its own test file, so CI's three
// emulator jobs take one each. A part splits again across processes: a sweep
// mostly waits, and one process would leave the machine idle.

module.exports = {sweepPart};

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const test = require("node:test");
const {runApart} = require("./runApart.cjs");
const {verdict} = require("./verdict.cjs");

const PARTS = 3;
const PROCESSES = 3;

function sweepPart(part) {
  test(`every callable Function answers every kind of person, part ${part} of ${PARTS}`,
    {skip: !process.env.FIRESTORE_EMULATOR_HOST && "needs the Firestore emulator", timeout: 25 * 60 * 1000}, async () => {
      const reports = await runApart("sweep.cjs", Array.from({length: PROCESSES}, (_, index) =>
        [`--shard=${part + index * PARTS}/${PARTS * PROCESSES}`]));
      const rows = reports.flatMap((report) => report.rows);
      assert.ok(rows.length > 100, `only ${rows.length} Functions were swept`);
      const reviewed = JSON.parse(fs.readFileSync(path.join(__dirname, "reviewed.json"), "utf8"));
      const news = verdict(rows, reviewed);
      assert.equal(news.length, 0, `\n${news.join("\n")}\nSee docs/testing/function_sweep.md.`);
    });
}
