#!/usr/bin/env node
import path from "node:path";
import {createRequire} from "node:module";
import {isDeepStrictEqual} from "node:util";
import {fileURLToPath} from "node:url";
import {parseCommonArgs} from "../lib/cli_args.mjs";
import {isFirebaseProductionTarget, resolveFirebaseProjectId} from "../lib/firebase_project.mjs";

const toolDir = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(toolDir, "../..");
const requireFromFunctions = createRequire(
  path.join(repoRoot, "functions/package.json")
);
const firestoreMaintenanceArgOptions = {
  booleanFlags: ["--summary-only"],
  allowPositionals: false,
  customFieldCase: "camel",
};

if (isMain()) {
  await main();
}

export async function main(argv = process.argv.slice(2)) {
  const args = parseCommonArgs(argv, firestoreMaintenanceArgOptions);
  if (args.help) {
    printHelp();
    return;
  }

  const projectId = resolveFirebaseProjectId({env: args.env, project: args.project, defaultEnv: null});
  if (args.apply && isFirebaseProductionTarget({env: args.env, projectId}) && !args.allowProd) {
    throw new Error(
      "Refusing to backfill prod without --allow-prod. " +
      "Run a dry run first, then rerun with --apply --allow-prod."
    );
  }
  if (args.emulatorHost) {
    process.env.FIRESTORE_EMULATOR_HOST = args.emulatorHost;
  }

  const admin = requireFromFunctions("firebase-admin");
  admin.initializeApp({projectId});
  const db = admin.firestore();
  const plan = await buildOrganizerAdminSearchRepairPlan(
    db,
    loadOrganizerAdminSearchProjectionBuilder(),
    {serverTimestamp: admin.firestore.FieldValue.serverTimestamp()}
  );

  if (args.json) {
    const summary = args.summaryOnly ?
      compactSummary(plan.summary) :
      plan.summary;
    console.log(JSON.stringify(summary, null, 2));
  } else {
    printSummary(plan.summary, {summaryOnly: args.summaryOnly});
  }

  if (!args.apply) {
    console.log("\nDry run only. Re-run with --apply to write repairs.");
    return;
  }

  await applyOrganizerAdminSearchRepairPlan(db, plan);
  console.log("\nApplied organizer admin search repairs.");
}

export async function buildOrganizerAdminSearchRepairPlan(
  firestore,
  buildOrganizerAdminSearchProjection,
  options = {}
) {
  const serverTimestamp = options.serverTimestamp ?? "SERVER_TIMESTAMP";
  const organizersSnap = await firestore.collection("organizers").get();
  const repairs = [];

  for (const organizerDoc of organizersSnap.docs) {
    const organizer = organizerDoc.data();
    const expectedAdminSearch = buildOrganizerAdminSearchProjection(
      organizerDoc.id,
      organizer,
      serverTimestamp,
      "adminOrganizerSearchBackfill"
    );
    const current = pickOrganizerAdminSearchComparable(organizer.adminSearch);
    const expected =
      pickOrganizerAdminSearchComparable(expectedAdminSearch);
    if (!isDeepStrictEqual(current, expected)) {
      repairs.push({
        path: organizerDoc.ref.path,
        organizerId: organizerDoc.id,
        current,
        expected,
        patch: {adminSearch: expectedAdminSearch},
      });
    }
  }

  const summaryRepairs = repairs.map(({patch: _patch, ...repair}) => repair);
  return {
    repairs,
    summary: {
      organizersScanned: organizersSnap.size,
      repairsNeeded: repairs.length,
      missingSearch: summaryRepairs.filter((repair) =>
        repair.current.tokens.length === 0
      ).length,
      staleSearch: summaryRepairs.filter((repair) =>
        repair.current.tokens.length > 0
      ).length,
      repairs: summaryRepairs,
    },
  };
}

export async function applyOrganizerAdminSearchRepairPlan(firestore, plan) {
  for (let i = 0; i < plan.repairs.length; i += 450) {
    const batch = firestore.batch();
    for (const repair of plan.repairs.slice(i, i + 450)) {
      batch.update(firestore.doc(repair.path), repair.patch);
    }
    await batch.commit();
  }
}

export function pickOrganizerAdminSearchComparable(adminSearch) {
  const tokens = Array.isArray(adminSearch?.tokens) ?
    adminSearch.tokens.filter((token) => typeof token === "string") :
    [];
  const sortKey = typeof adminSearch?.sortKey === "string" ?
    adminSearch.sortKey :
    null;
  return {tokens, sortKey};
}

function loadOrganizerAdminSearchProjectionBuilder() {
  try {
    return requireFromFunctions("./lib/domain/organizers/organizerAdminSearch.js")
      .buildOrganizerAdminSearchProjection;
  } catch (error) {
    throw new Error(
      "Could not load functions/lib/domain/organizers/organizerAdminSearch.js. " +
      "Run `npm --prefix functions run build` before this repair tool. " +
      `Original error: ${error.message}`
    );
  }
}

function printHelp() {
  console.log(`Usage: node tool/data/backfill_organizer_admin_search.mjs [options]

Backfills server-owned clubs/{organizerId}.adminSearch projections used by the
admin Organizers tab. The script is dry-run by default.

Options:
  --apply                 Write repairs. Default is dry-run.
  --allow-prod            Required with --apply against prod.
  --json                  Print summary as JSON.
  --summary-only          Omit per-document repair details from output.
  --env <dev|prod> Resolve project id from .firebaserc.
  --project <id>          Firebase project id.
  --emulator              Use Firestore emulator at 127.0.0.1:8080.
  --emulator-host <host>  Use a custom Firestore emulator host.
  -h, --help              Show this help.
`);
}

function compactSummary(summary) {
  return {
    organizersScanned: summary.organizersScanned,
    repairsNeeded: summary.repairsNeeded,
    missingSearch: summary.missingSearch,
    staleSearch: summary.staleSearch,
  };
}

function printSummary(summary, {summaryOnly = false} = {}) {
  console.log("Organizer admin search repair plan");
  console.log(`Clubs scanned: ${summary.organizersScanned}`);
  console.log(`Repairs needed: ${summary.repairsNeeded}`);
  console.log(`Missing search projections: ${summary.missingSearch}`);
  console.log(`Stale search projections: ${summary.staleSearch}`);

  if (!summaryOnly && summary.repairs.length > 0) {
    console.log("\nRepairs:");
    for (const repair of summary.repairs.slice(0, 100)) {
      console.log(`- ${repair.path}: ${JSON.stringify(repair.expected)}`);
    }
    if (summary.repairs.length > 100) {
      console.log(`... ${summary.repairs.length - 100} more repairs`);
    }
  }
}

function isMain() {
  return process.argv[1] &&
    path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);
}
