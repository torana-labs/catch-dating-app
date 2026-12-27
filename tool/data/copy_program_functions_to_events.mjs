#!/usr/bin/env node
import {isDeepStrictEqual} from "node:util";
import {pathToFileURL} from "node:url";
import {parseCommonArgs} from "../lib/cli_args.mjs";
import {
  assertProdWriteAllowed,
  resolveFirebaseProjectId,
} from "../lib/firebase_project.mjs";
import {createFunctionsRequire} from "../lib/repo_paths.mjs";
import {withRunRecord} from "./lib/run_record.mjs";

/**
 * One-off copy of each program function (programFunctions/{id}) to the event
 * that replaces it (events/{id}, publicationState "program"), under the same
 * id, so every guest row, staff duty, door entry and link still points at it.
 *
 * Run it before the Functions release that reads functions from events, and
 * again after it: the second run copies what the old code saved in between.
 * A copy is refreshed only while the original has the higher revision, so an
 * edit made through the new code always wins. The originals never change.
 *
 * Nothing is written while any function has a problem: no program, an id an
 * ordinary event already uses, or data the event contract refuses. Dry run by
 * default. Build Functions first.
 */

const PAGE_SIZE = 300;

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  await main();
}

export async function main(argv = process.argv.slice(2),
  {admin: injected = null, now = undefined, commit = undefined} = {}) {
  const args = parseCommonArgs(argv, {booleanFlags: [], valueFlags: [],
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
    action: "copy program functions to events in",
  });
  if (args.emulatorHost) process.env.FIRESTORE_EMULATOR_HOST = args.emulatorHost;

  const admin = injected ?? createFunctionsRequire()("firebase-admin");
  admin.initializeApp({projectId});
  const db = admin.firestore();

  const plan = await buildPlan(db);
  print(`Program functions in ${projectId}`, plan, args.json);
  if (plan.problems.length > 0 && args.apply) {
    throw new Error(`${plan.problems.length} function(s) need attention first. Nothing was written.`);
  }
  if (!args.apply) {
    if (!args.json) console.log("\nDry run only. Nothing was written. Re-run with --apply to copy.");
    return plan;
  }
  await withRunRecord(db, {tool: import.meta.url, projectId,
    scope: "program-functions", ...(now ? {now} : {}), ...(commit ? {commit} : {})},
  async () => applyPlan(db, plan));
  const after = await buildPlan(db);
  print("After the copy", after, args.json);
  return after;
}

/** The functions still to copy, and those that can't be copied as they are. */
export async function buildPlan(db) {
  const {validateEventDocument} = createFunctionsRequire()(
    "./lib/platform/generated/validators/eventDocument.js");
  const timezones = new Map();
  const timezoneOf = async (programId) => {
    if (typeof programId !== "string" || !programId) return null;
    if (!timezones.has(programId)) {
      const program = (await db.collection("organizerPrograms").doc(programId).get()).data();
      timezones.set(programId, program?.timezone ?? null);
    }
    return timezones.get(programId);
  };
  const copies = [];
  const problems = [];
  const summary = {functions: 0, toCreate: 0, toRefresh: 0, current: 0, newerInEvents: 0};
  for await (const doc of pagedDocs(db.collection("programFunctions"))) {
    summary.functions += 1;
    const source = doc.data();
    const timezone = await timezoneOf(source.programId);
    if (timezone === null) {
      problems.push({functionId: doc.id, reason: "its program is missing"});
      continue;
    }
    const existing = (await db.collection("events").doc(doc.id).get()).data();
    const state = copyState(source, existing);
    if (state === "clash") {
      problems.push({functionId: doc.id, reason: "another event already uses this id"});
      continue;
    }
    if (state === "current" || state === "newerInEvents") {
      summary[state] += 1;
      continue;
    }
    const event = eventOf(source, timezone, existing);
    if (!validateEventDocument(event)) {
      problems.push({functionId: doc.id, reason: "the event contract refuses it: " +
        (validateEventDocument.errors ?? []).slice(0, 3)
          .map((error) => `${error.instancePath || "/"} ${error.message}`).join("; ")});
      continue;
    }
    summary[state] += 1;
    copies.push({functionId: doc.id, timezone});
  }
  return {copies, problems, summary: {...summary, problems: problems.length}};
}

/** Copies each function in its own transaction, from what is stored then. */
export async function applyPlan(db, plan) {
  const counts = {created: 0, refreshed: 0, unchanged: 0};
  for (const {functionId, timezone} of plan.copies) {
    const outcome = await db.runTransaction(async (tx) => {
      const source = (await tx.get(db.collection("programFunctions").doc(functionId))).data();
      const ref = db.collection("events").doc(functionId);
      const existing = (await tx.get(ref)).data();
      if (!source) return "unchanged";
      const state = copyState(source, existing);
      if (state === "clash") throw new Error(`Another event now uses the id ${functionId}.`);
      if (state !== "toCreate" && state !== "toRefresh") return "unchanged";
      const event = eventOf(source, timezone, existing);
      if (state === "toCreate") tx.create(ref, event);
      else tx.set(ref, event);
      return state === "toCreate" ? "created" : "refreshed";
    });
    counts[outcome] += 1;
  }
  return counts;
}

function copyState(source, existing) {
  if (!existing) return "toCreate";
  if (existing.publicationState !== "program" || existing.programId !== source.programId ||
      existing.organizerId !== source.organizerId) return "clash";
  const copied = existing.programDetails?.revision ?? 0;
  if (copied === source.revision) return "current";
  return copied > source.revision ? "newerInEvents" : "toRefresh";
}

/** The event for one stored function; absent fields read as they did before. */
export function eventOf(source, timezone, existing) {
  const {programFunctionEvent, programFunctionOf} = createFunctionsRequire()(
    "./lib/platform/records/programEvents.js");
  const fn = {
    programId: source.programId,
    organizerId: source.organizerId,
    name: source.name,
    startsAt: source.startsAt,
    endsAt: source.endsAt,
    venueName: source.venueName,
    venueLocation: source.venueLocation ?? null,
    venueNotes: source.venueNotes ?? null,
    dressCode: source.dressCode ?? null,
    instructions: source.instructions ?? null,
    invitationMode: source.invitationMode ?? "allGuests",
    checkInEnabled: source.checkInEnabled ?? true,
    expectedCount: source.expectedCount ?? null,
    checkedInCount: source.checkedInCount ?? null,
    status: source.status,
    createdAt: source.createdAt,
    updatedAt: source.updatedAt,
    anonymizedAt: source.anonymizedAt ?? null,
    revision: source.revision,
  };
  const event = programFunctionEvent(fn, timezone, existing);
  // The copy must read back as exactly the function it came from.
  if (!isDeepStrictEqual(programFunctionOf(event), fn)) {
    throw new Error("A function changed on its way into an event.");
  }
  return event;
}

async function* pagedDocs(collectionRef) {
  let last = null;
  for (;;) {
    let query = collectionRef.orderBy("__name__").limit(PAGE_SIZE);
    if (last) query = query.startAfter(last);
    const snap = await query.get();
    for (const doc of snap.docs) yield doc;
    if (snap.docs.length < PAGE_SIZE) return;
    last = snap.docs[snap.docs.length - 1];
  }
}

function print(title, {summary, problems}, json) {
  if (json) {
    console.log(JSON.stringify({title, summary, problems}, null, 2));
    return;
  }
  console.log(`${title}:`);
  for (const [key, value] of Object.entries(summary)) console.log(`  ${key}: ${value}`);
  for (const {functionId, reason} of problems) console.log(`  ! ${functionId}: ${reason}`);
}

function printHelp() {
  console.log(`Usage: node tool/data/copy_program_functions_to_events.mjs (--env <name> | --project <id> | --emulator) [options]

Copies each programFunctions document to the program event that replaces it,
under the same id. Dry run by default. Build Functions first.

Options:
  --env <dev|prod>          Resolve the project id from .firebaserc.
  --project <id>            Use an explicit Firebase project id.
  --emulator                Use the Firestore emulator at 127.0.0.1:8080.
  --emulator-host <host>    Use a custom Firestore emulator host.
  --apply                   Write the copies.
  --allow-prod              Required with --apply when the target is prod.
  --json                    Machine-readable plan.
`);
}
