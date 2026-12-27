#!/usr/bin/env node
"use strict";

// Gives upcoming published events that have no live plan the plan and the
// guest event-day page that publishing creates now. Dry run by default. It
// only creates eventSuccessPlans documents that do not exist and only sets
// runtimeAccess where an event has none. Rerun safely.
//
//   npm --prefix functions run build
//   node functions/scripts/backfill-event-plans.cjs \
//     --project <project-id> [--apply]

const admin = require("firebase-admin");

async function main(argv = process.argv.slice(2)) {
  const args = new Map();
  for (let index = 0; index < argv.length; index++) {
    const flag = argv[index];
    if (flag === "--apply") args.set(flag, true);
    else if (flag === "--project") args.set(flag, argv[++index]);
    else throw new Error(`Unknown argument: ${flag}`);
  }
  const projectId = args.get("--project");
  if (typeof projectId !== "string" || !/^[a-z0-9-]+$/.test(projectId)) {
    throw new Error("Provide an explicit --project identifier.");
  }
  process.env.GCLOUD_PROJECT = projectId;
  admin.initializeApp({projectId});
  const {backfillPublishedEventPlans} =
    require("../lib/domain/events/publishedEventPlans");
  const {prepareNewEventSuccessPlan} =
    require("../lib/domain/live/eventSuccessPlan");
  const apply = args.get("--apply") === true;
  const rows = await backfillPublishedEventPlans({db: admin.firestore(),
    prepareNewPlan: prepareNewEventSuccessPlan,
    serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
    nowMillis: Date.now(), apply});
  console.log(JSON.stringify({projectId, apply, rows}, null, 2));
  if (rows.some((row) => row.error)) process.exitCode = 1;
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
