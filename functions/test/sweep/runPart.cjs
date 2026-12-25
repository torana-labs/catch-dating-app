"use strict";

// One of three equal parts of the sweep, each its own test file, so CI's three
// emulator jobs take one each. A part splits again across processes: a sweep
// mostly waits, and one process would leave the machine idle.

module.exports = {sweepPart};

const assert = require("node:assert/strict");
const {spawn} = require("node:child_process");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const test = require("node:test");
const {verdict} = require("./verdict.cjs");

const PARTS = 3;
const PROCESSES = 3;

function sweepShard(shard, directory) {
  const output = path.join(directory, `${shard}.json`);
  return new Promise((resolve, reject) => {
    const child = spawn(process.execPath, [path.join(__dirname, "sweep.cjs"), `--shard=${shard}/${PARTS * PROCESSES}`,
      `--out=${output}`], {stdio: ["ignore", "ignore", "pipe"]});
    let trouble = "";
    child.stderr.on("data", (chunk) => {
      trouble = `${trouble}${chunk}`.slice(-4000);
    });
    child.on("error", reject);
    child.on("exit", (code) => code === 0 ? resolve(JSON.parse(fs.readFileSync(output, "utf8"))) :
      reject(new Error(`Sweep ${shard} stopped with ${code}: ${trouble}`)));
  });
}

function sweepPart(part) {
  test(`every callable Function answers every kind of person, part ${part} of ${PARTS}`,
    {skip: !process.env.FIRESTORE_EMULATOR_HOST && "needs the Firestore emulator", timeout: 25 * 60 * 1000}, async () => {
      const directory = fs.mkdtempSync(path.join(os.tmpdir(), "catch-sweep-part-"));
      const shards = Array.from({length: PROCESSES}, (_, index) => part + index * PARTS);
      const reports = await Promise.all(shards.map((shard) => sweepShard(shard, directory)));
      const rows = reports.flatMap((report) => report.rows);
      assert.ok(rows.length > 100, `only ${rows.length} Functions were swept`);
      const reviewed = JSON.parse(fs.readFileSync(path.join(__dirname, "reviewed.json"), "utf8"));
      const news = verdict(rows, reviewed);
      assert.equal(news.length, 0, `\n${news.join("\n")}\nSee docs/testing/function_sweep.md.`);
    });
}
