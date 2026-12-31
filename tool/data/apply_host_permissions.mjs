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
 * Brings stored data in line with what each host may do, one step at a time:
 *
 * - copies: writes the reduced copies of the guest records that existed
 *   before the server started keeping them. Run it right after the Functions
 *   release. It only adds copies, so it can run again at any time.
 * - owner-views: rewrites the website owner page's record of what each host
 *   may do. Run it right after the Functions release.
 * - grants: names what each host may do on the access documents written
 *   before permissions. Until then the rules let those hosts read full guest
 *   records, because the Host app they have knows no other way to read them.
 *   Run it only once every supported Host app reads the copies: after this
 *   step an older app shows those hosts no guests.
 *
 * Every step works out each record from what is stored at that moment, so a
 * rerun writes nothing new. Dry run by default. Build Functions first.
 */

const PAGE_SIZE = 300;
const REDUCED = ["eventAttendees", "hostApplicationDetailViews",
  "hostContactDetailViews", "hostContactSummaries", "hostEventSetupViews", "hostResponseSummaries"];

const lib = (path) => createFunctionsRequire()(`./lib/${path}.js`);

export const steps = {
  copies: copyStep, "owner-views": ownerViewStep, grants: grantStep,
};

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  await main();
}

export async function main(argv = process.argv.slice(2),
  {admin: injected = null, now = undefined, commit = undefined} = {}) {
  const args = parseCommonArgs(argv, {booleanFlags: [], valueFlags: ["--step"],
    allowPositionals: false, customFieldCase: "camel"});
  if (args.help) {
    printHelp();
    return null;
  }
  if (!Object.hasOwn(steps, args.step ?? "")) {
    throw new Error(`Name one step with --step <${Object.keys(steps).join("|")}>.`);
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
    action: `apply host permissions (${args.step}) in`,
  });
  if (args.emulatorHost) process.env.FIRESTORE_EMULATOR_HOST = args.emulatorHost;

  const admin = injected ?? createFunctionsRequire()("firebase-admin");
  admin.initializeApp({projectId});
  const db = admin.firestore();
  const step = steps[args.step];

  const plan = await step(db, false);
  print(`${args.step} in ${projectId}`, plan, args.json);
  if (!args.apply) {
    if (!args.json) console.log("\nDry run only. Nothing was written. Re-run with --apply to write.");
    return plan;
  }
  await withRunRecord(db, {tool: import.meta.url, projectId,
    scope: `host-permissions-${args.step}`, ...(now ? {now} : {}),
    ...(commit ? {commit} : {})}, async () => step(db, true));
  const after = await step(db, false);
  print("After the update", after, args.json);
  return after;
}

/** Guest records and how many of their reduced copies are missing or old. */
async function copyStep(db, apply) {
  const {reducedCopiesOf, stageReducedCopies} =
    lib("surfaces/host/hostReadModels/reducedCopies");
  const counts = {records: 0, toWrite: 0};
  for (const collection of REDUCED) {
    for await (const doc of pagedDocs(db.collection(collection))) {
      counts.records += 1;
      const copies = [...reducedCopiesOf(collection, doc.data())];
      const stored = await Promise.all(copies.map(([path]) =>
        db.collection(path).doc(doc.id).get()));
      if (copies.every(([, copy], index) =>
        isDeepStrictEqual(stored[index].data(), copy))) continue;
      counts.toWrite += 1;
      if (!apply) continue;
      await db.runTransaction(async (tx) => {
        const source = await tx.get(db.collection(collection).doc(doc.id));
        stageReducedCopies(tx, db, collection, doc.id, source.data() ?? null);
      });
    }
  }
  return counts;
}

/** Owner page records whose permissions differ from the organizer's. */
async function ownerViewStep(db, apply) {
  const {hostOrganizerOwnerViewsCollection, readOrganizerOwnerView,
    reconcileOrganizerOwnerView} =
    lib("surfaces/host/hostReadModels/organizerOwnerViewStore");
  const counts = {organizers: 0, toWrite: 0};
  for await (const doc of pagedDocs(db.collection("organizers"))) {
    counts.organizers += 1;
    const [stored, next] = await db.runTransaction(async (tx) => [
      (await tx.get(db.collection(hostOrganizerOwnerViewsCollection).doc(doc.id))).data(),
      await readOrganizerOwnerView(db, tx, doc.id, new Date())]);
    if (isDeepStrictEqual(stored?.capabilitiesByMember, next?.capabilitiesByMember)) continue;
    counts.toWrite += 1;
    if (apply) await reconcileOrganizerOwnerView(db, doc.id);
  }
  return counts;
}

/** Organizer access documents that do not yet say what the host may do. */
async function grantStep(db, apply) {
  const {organizerPermissionsOf} = lib("platform/access/organizerPermissions");
  const unnamed = (grant) => grant?.scopeType === "organizer" &&
    !Array.isArray(grant.reach?.organizerPermissions);
  const counts = {grants: 0, toWrite: 0, organizerMissing: 0};
  for await (const doc of pagedDocs(db.collection("accessGrants"))) {
    if (doc.data().scopeType !== "organizer") continue;
    counts.grants += 1;
    if (!unnamed(doc.data())) continue;
    const written = await db.runTransaction(async (tx) => {
      const ref = db.collection("accessGrants").doc(doc.id);
      const grant = (await tx.get(ref)).data();
      if (!unnamed(grant)) return "named";
      const organizer = (await tx.get(db.collection("organizers").doc(grant.scopeId))).data();
      if (!organizer) return "organizerMissing";
      if (apply) {
        tx.set(ref, {...grant, reach: {...grant.reach,
          organizerPermissions: organizerPermissionsOf(organizer, grant.uid)}});
      }
      return "toWrite";
    });
    if (written !== "named") counts[written] += 1;
  }
  return counts;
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

function print(title, counts, json) {
  if (json) {
    console.log(JSON.stringify({title, ...counts}, null, 2));
    return;
  }
  console.log(`${title}:`);
  for (const [key, value] of Object.entries(counts)) console.log(`  ${key}: ${value}`);
}

function printHelp() {
  console.log(`Usage: node tool/data/apply_host_permissions.mjs --step <copies|owner-views|grants> (--env <name> | --project <id> | --emulator) [options]

Brings stored data in line with what each host may do. Run copies and
owner-views right after the Functions release. Run grants only once every
supported Host app reads the reduced copies. Dry run by default. Build
Functions first.

Options:
  --step <name>             The step to run.
  --env <dev|prod>          Resolve the project id from .firebaserc.
  --project <id>            Use an explicit Firebase project id.
  --emulator                Use the Firestore emulator at 127.0.0.1:8080.
  --emulator-host <host>    Use a custom Firestore emulator host.
  --apply                   Write the changes.
  --allow-prod              Required with --apply when the target is prod.
  --json                    Machine-readable counts.
`);
}
