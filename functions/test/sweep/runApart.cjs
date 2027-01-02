"use strict";

// Runs a script of this folder several times at once, each in a process of its
// own: this work mostly waits, and one process would leave the machine idle.

module.exports = {runApart};

const {spawn} = require("node:child_process");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");

/** What [script] reports for each list of flags. */
async function runApart(script, runs) {
  const directory = fs.mkdtempSync(path.join(os.tmpdir(), "catch-sweep-"));
  return await Promise.all(runs.map((flags, index) => new Promise((resolve, reject) => {
    const output = path.join(directory, `${index}.json`);
    const child = spawn(process.execPath, [path.join(__dirname, script), ...flags, `--out=${output}`], {stdio: ["ignore", "ignore", "pipe"]});
    let trouble = "";
    child.stderr.on("data", (chunk) => {
      trouble = `${trouble}${chunk}`.slice(-4000);
    });
    child.on("error", reject);
    // A story that stops says so in its report, and with its answer.
    child.on("exit", (code) => fs.existsSync(output) ? resolve(JSON.parse(fs.readFileSync(output, "utf8"))) :
      reject(new Error(`${script} ${flags.join(" ")} stopped with ${code}: ${trouble}`)));
  })));
}
