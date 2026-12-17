#!/usr/bin/env node
import {
  applyFirestoreEmulatorHost,
  assertProdWriteAllowed,
  readFirebaseProjectAliases,
  resolveFirebaseProjectId,
} from "../lib/firebase_project.mjs";
import {createFunctionsRequire} from "../lib/repo_paths.mjs";
import {parseCommonArgs} from "../lib/cli_args.mjs";
import {
  canonicalMarkets,
  configCitiesDocument,
  launchedMarketIds,
} from "../lib/location_markets.mjs";

const requireFromFunctions = createFunctionsRequire();
const admin = requireFromFunctions("firebase-admin");

const citiesDoc = configCitiesDocument();

const args = parseArgs(process.argv.slice(2));
if (args.help) {
  printHelp();
  process.exit(0);
}

const targets = resolveTargets(args);
if (args.json) {
  console.log(JSON.stringify({
    apply: args.apply,
    targets,
    marketCount: canonicalMarkets.length,
    launchedMarketIds,
  }, null, 2));
} else {
  console.log("Config/cities plan");
  console.log(`Mode: ${args.verify ? "verify" : args.apply ? "apply" : "dry-run"}`);
  console.log(`Targets: ${targets.map((target) => target.env).join(", ")}`);
  console.log(`Markets: ${canonicalMarkets.length}`);
  console.log(`Launched: ${launchedMarketIds.join(", ")}`);
}

if (!args.apply && !args.verify) {
  console.log(
    "\nDry run only. Re-run with --apply to write config/cities, or --verify to compare it."
  );
  process.exit(0);
}

applyFirestoreEmulatorHost(args.emulatorHost);
let drifted = false;
for (const target of targets) {
  if (args.apply) {
    assertProdWriteAllowed({
      env: target.env,
      projectId: target.projectId,
      apply: args.apply,
      allowProd: args.allowProd,
      action: "write config/cities to",
    });
    await writeConfigDoc(target);
  } else if (!(await verifyConfigDoc(target))) {
    drifted = true;
  }
}
if (args.apply) console.log("\nConfig/cities writes applied.");
if (drifted) {
  console.error(
    "\nconfig/cities differs from contracts/catalogs/markets.json. Run with --apply to publish it."
  );
  process.exitCode = 1;
}

function parseArgs(argv) {
  const parsed = parseCommonArgs(argv, {booleanFlags: ["--all", "--verify"]});
  parsed.all = parsed.all ?? false;
  parsed.verify = parsed.verify ?? false;
  return parsed;
}

function resolveTargets(parsed) {
  if (parsed.project) {
    return [{
      env: parsed.env ?? "custom",
      projectId: parsed.project,
    }];
  }

  if (parsed.all) {
    const aliases = readFirebaseProjectAliases();
    return ["dev", "prod"].map((env) => ({
      env,
      projectId: aliases[env],
    })).filter((target) => target.projectId);
  }

  const env = parsed.env ?? "dev";
  return [{
    env,
    projectId: resolveFirebaseProjectId({env}),
  }];
}

async function writeConfigDoc({env, projectId}) {
  const app = admin.initializeApp({projectId}, `config-cities-${env}`);
  const db = app.firestore();
  await db.collection("config").doc("cities").set(citiesDoc);
  console.log(`  OK  ${env}: ${projectId}`);
  await app.delete();
}

/** Reads the live document and reports whether it equals the catalog's. */
async function verifyConfigDoc({env, projectId}) {
  const app = admin.initializeApp({projectId}, `config-cities-verify-${env}`);
  const snap = await app.firestore().collection("config").doc("cities").get();
  // Firestore drops undefined fields, so compare the JSON forms.
  const expected = JSON.parse(JSON.stringify(citiesDoc));
  const same = snap.exists && sameRecord(snap.data(), expected);
  const state = same ? "matches" : snap.exists ? "differs from" : "is missing; expected";
  console.log(`  ${same ? "OK" : "DRIFT"}  ${env}: config/cities ${state} the catalog`);
  await app.delete();
  return same;
}

function sameRecord(a, b) {
  return JSON.stringify(canonical(a)) === JSON.stringify(canonical(b));
}

function canonical(value) {
  if (Array.isArray(value)) return value.map(canonical);
  if (value === null || typeof value !== "object") return value;
  return Object.fromEntries(
    Object.keys(value).sort().map((key) => [key, canonical(value[key])])
  );
}

function printHelp() {
  console.log(`Usage: node tool/firebase/create_config_cities.mjs [options]

Writes config/cities for one Firebase environment. The tool is dry-run by
default; use --all intentionally for dev and prod. The City config publish
workflow runs it on every merge that changes the catalog, so nobody needs to
run it by hand.

Options:
  --apply                 Write the config doc. Default is dry-run.
  --verify                Read the live doc and fail if it differs from the catalog.
  --allow-prod            Required when --apply targets prod.
  --all                   Target dev and prod.
  --json                  Print compact summary as JSON.
  --env <dev|prod> Resolve project id from .firebaserc. Defaults to dev.
  --project <id>          Firebase project id override.
  --emulator              Use Firestore emulator at 127.0.0.1:8080.
  --emulator-host <host>  Use a custom Firestore emulator host.
  -h, --help              Show this help.
`);
}
