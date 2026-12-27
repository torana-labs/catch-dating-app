#!/usr/bin/env node
import {pathToFileURL} from "node:url";
import {parseCommonArgs} from "../lib/cli_args.mjs";
import {
  assertProdWriteAllowed,
  resolveFirebaseProjectId,
} from "../lib/firebase_project.mjs";
import {createFunctionsRequire} from "../lib/repo_paths.mjs";
import {withRunRecord} from "./lib/run_record.mjs";

/**
 * One-off repair of programs (organizerPrograms) made before programs started
 * active: they were saved as drafts without the messaging capability, so no
 * planned message, car or ready arrival could go through.
 *
 * A draft becomes active, and a draft or active program gains messaging.
 * Completed and archived programs are left alone. Run it after the Functions
 * release that creates programs as active. Dry run by default.
 *
 * The update lets a planned message that is already armed send, even one up
 * to a day overdue. A program with an armed message is therefore held: the
 * run lists it and leaves it alone. --include-armed updates those too; use it
 * only once the owner has agreed to the messages it would start.
 */

const PAGE_SIZE = 300;

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  await main();
}

export async function main(argv = process.argv.slice(2),
  {admin: injected = null, now = undefined, commit = undefined} = {}) {
  const args = parseCommonArgs(argv, {booleanFlags: ["--include-armed"], valueFlags: [],
    allowPositionals: false, customFieldCase: "camel"});
  if (args.help) {
    printHelp();
    return null;
  }
  if (!args.env && !args.project && !args.emulatorHost) {
    throw new Error(
      "Name the target explicitly with --env <dev|prod>, --project <id> " +
      "or --emulator. This tool never falls back to an ambient project.");
  }
  const projectId = resolveFirebaseProjectId({
    env: args.env, project: args.project, defaultEnv: null,
  });
  assertProdWriteAllowed({
    env: args.env, projectId, apply: args.apply,
    allowProd: args.allowProd, confirmProd: args.confirmProd,
    action: "activate programs in",
  });
  if (args.emulatorHost) process.env.FIRESTORE_EMULATOR_HOST = args.emulatorHost;

  const admin = injected ?? createFunctionsRequire()("firebase-admin");
  admin.initializeApp({projectId});
  const db = admin.firestore();
  const timestamp = () => admin.firestore.Timestamp.now();

  const options = {includeArmed: args.includeArmed === true};
  const plan = await buildPlan(db, options);
  print(`Programs in ${projectId}`, plan, args.json);
  if (!args.apply) {
    if (!args.json) console.log("\nDry run only. Nothing was written. Re-run with --apply to update.");
    return plan;
  }
  await withRunRecord(db, {tool: import.meta.url, projectId,
    scope: "program-status", ...(now ? {now} : {}), ...(commit ? {commit} : {})},
  async () => applyPlan(db, plan, timestamp, options));
  const after = await buildPlan(db, options);
  print("After the update", after, args.json);
  return after;
}

/** The programs still to update, with their stored status for a backup. */
export async function buildPlan(db, {includeArmed = false} = {}) {
  const updates = [];
  const held = [];
  const summary = {programs: 0, toActivate: 0, toGainMessaging: 0, held: 0, unchanged: 0};
  let last = null;
  for (;;) {
    let query = db.collection("organizerPrograms").orderBy("__name__").limit(PAGE_SIZE);
    if (last) query = query.startAfter(last);
    const snap = await query.get();
    for (const doc of snap.docs) {
      summary.programs += 1;
      const program = doc.data();
      const change = programChange(program);
      if (!change) {
        summary.unchanged += 1;
        continue;
      }
      const armed = (await armedMessages(db, doc.id).get()).docs;
      if (armed.length > 0) {
        held.push({programId: doc.id, armed: armed.map((moment) => ({
          momentId: moment.id, name: moment.data().name ?? null}))});
        if (!includeArmed) {
          summary.held += 1;
          continue;
        }
      }
      if (change.status) summary.toActivate += 1;
      if (change.capabilities) summary.toGainMessaging += 1;
      updates.push({programId: doc.id, before: {status: program.status,
        capabilities: program.capabilities ?? [], revision: program.revision}});
    }
    if (snap.docs.length < PAGE_SIZE) return {updates, held, summary};
    last = snap.docs[snap.docs.length - 1];
  }
}

/** Updates each program in its own transaction, from what is stored then. */
export async function applyPlan(db, plan, timestamp, {includeArmed = false} = {}) {
  const counts = {updated: 0, held: 0, unchanged: 0};
  for (const {programId} of plan.updates) {
    const outcome = await db.runTransaction(async (tx) => {
      const ref = db.collection("organizerPrograms").doc(programId);
      const program = (await tx.get(ref)).data();
      const change = program ? programChange(program) : null;
      if (!change) return "unchanged";
      // One armed since the plan was made holds the program too.
      if (!includeArmed && !(await tx.get(armedMessages(db, programId))).empty) return "held";
      tx.update(ref, {...change, updatedAt: timestamp(), revision: program.revision + 1});
      return "updated";
    });
    counts[outcome] += 1;
  }
  return counts;
}

/** The program's planned messages that send by themselves once it is active. */
function armedMessages(db, programId) {
  return db.collection("organizerMoments")
    .where("scopeKind", "==", "program")
    .where("scopeId", "==", programId)
    .where("status", "==", "armed");
}

/** What one stored program needs, or null when it needs nothing. */
export function programChange(program) {
  if (program.status !== "draft" && program.status !== "active") return null;
  const capabilities = program.capabilities ?? [];
  const change = {
    ...(program.status === "draft" ? {status: "active"} : {}),
    ...(capabilities.includes("messaging") ? {} :
      {capabilities: [...capabilities, "messaging"]}),
  };
  return Object.keys(change).length > 0 ? change : null;
}

function print(title, {summary, updates, held}, json) {
  if (json) {
    console.log(JSON.stringify({title, summary, updates, held}, null, 2));
    return;
  }
  console.log(`${title}:`);
  for (const [key, value] of Object.entries(summary)) console.log(`  ${key}: ${value}`);
  for (const {programId, armed} of held) {
    console.log(`  ! ${programId} has ${armed.length} armed message(s) that could send`);
  }
}

function printHelp() {
  console.log(`Usage: node tool/data/activate_programs.mjs (--env <name> | --project <id> | --emulator) [options]

Makes draft programs active and adds the messaging capability to live ones.
Dry run by default. --json lists each program's values before the change.

Options:
  --env <dev|prod>          Resolve the project id from .firebaserc.
  --project <id>            Use an explicit Firebase project id.
  --emulator                Use the Firestore emulator at 127.0.0.1:8080.
  --emulator-host <host>    Use a custom Firestore emulator host.
  --apply                   Write the updates.
  --include-armed           Also update programs whose armed messages could then
                            send. Needs the owner's agreement first.
  --allow-prod              Required with --apply when the target is prod.
  --json                    Machine-readable plan, for a backup.
`);
}
