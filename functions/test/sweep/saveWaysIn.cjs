"use strict";

// Merges explorer reports into ways_in.json, one line per Function so two
// branches adding different Functions rarely touch the same line.
//   node functions/test/sweep/saveWaysIn.cjs explored-1.json explored-2.json

const fs = require("node:fs");
const path = require("node:path");

const file = path.join(__dirname, "ways_in.json");
const saved = fs.existsSync(file) ? JSON.parse(fs.readFileSync(file, "utf8")).functions : {};
for (const report of process.argv.slice(2)) {
  for (const {name, found} of JSON.parse(fs.readFileSync(report, "utf8")).rows) {
    if (found) saved[name] = {person: found.person, reaches: found.reaches, payload: found.label, steps: found.steps};
  }
}
const names = Object.keys(saved).sort();
fs.writeFileSync(file, `{"functions": {\n${names.map((name) =>
  `${JSON.stringify(name)}: ${JSON.stringify(saved[name])}`).join(",\n")}\n}}\n`);
console.log(`${names.length} ways in saved.`);
