#!/usr/bin/env node
// Says, per folder of screens, how much still uses the old way of the kit.
import fs from "node:fs";
import {parseArgs} from "node:util";
import {defaultWaysPath, readFolders, table, totalOld} from "./lib/old_ways.mjs";

const HELP = `Usage: node tool/ui_capture/audit/old_ways.mjs [--folder <path>] [--json]

Counts, per folder of screens, the uses of each kit piece or option that a new
piece replaces. The list is tool/ui_capture/audit/old_ways.json. It reads the
source and draws nothing, so it takes a second.

  --folder <path>  One folder, such as apps/host/lib/people, file by file.
  --json           The same numbers as JSON.
`;

const {values} = parseArgs({options: {folder: {type: "string"}, json: {type: "boolean"}, help: {type: "boolean", short: "h"}}});
if (values.help) {
  console.log(HELP);
} else {
  const config = JSON.parse(fs.readFileSync(defaultWaysPath, "utf8"));
  const rows = readFolders(config, {only: values.folder ?? null});
  if (!rows.length) {
    console.error(`No screens under ${values.folder}.`);
    process.exit(64);
  }
  if (values.json) {
    console.log(JSON.stringify(rows, null, 2));
  } else {
    for (const way of config.ways) console.log(`${way.id}: ${way.what}`);
    console.log("");
    const files = rows.flatMap(r => r.perFile).filter(f => totalOld(f.counts));
    console.log(values.folder ? table(files, config.ways, f => f.file) : table(rows.filter(r => totalOld(r.counts)), config.ways));
  }
}
