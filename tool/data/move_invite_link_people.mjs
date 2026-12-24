#!/usr/bin/env node
import fs from "node:fs";
import path from "node:path";
import {createRequire} from "node:module";
import {fileURLToPath, pathToFileURL} from "node:url";
import {parseCommonArgs} from "../lib/cli_args.mjs";
import {assertProdWriteAllowed, resolveFirebaseProjectId} from "../lib/firebase_project.mjs";
import {repoRoot} from "../lib/repo_paths.mjs";
import {withRunRecord} from "./lib/run_record.mjs";

/**
 * One-off move of whose link an event invitation is off the row an event's
 * managers can read.
 *
 * New links keep the guest who shares one, the contact one was sent to, and
 * the opens of a link sent to one person in the server-only
 * eventInviteLinkSecrets/{id}. Links made before that still have them on
 * eventInviteLinks/{id}. This tool moves them, link by link:
 *
 * - The people move to the server-only record and leave the row, along with a
 *   referral link's copy of its owner in hostUid.
 * - A link sent to one person moves its opens too, and its row shows none.
 * - An owner who deleted their account isn't carried over. A guest without a
 *   user document is kept: people can join an event on the website without one.
 * - An invitation whose contact no longer exists stops working. A merged
 *   contact still exists, marked deleted, and its invitation keeps working.
 *
 * An invitation sent to someone who has since deleted their account can't be
 * told apart: deletion only unlinked their contact. It moves like any other.
 *
 * Run it only after the Functions that read the server-only record are live.
 * Every total an organizer sees for a shared link stays as it is. Dry run by
 * default, and running it again finds nothing left.
 */

const toolDir = path.dirname(fileURLToPath(import.meta.url));
const requireFromFunctions = createRequire(path.join(toolDir, "../../functions/package.json"));

const PAGE_SIZE = 500;
const AT_ONCE = 20;
const PEOPLE = ["ownerUid", "ownerContactId", "intendedRecipientContactId"];

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  await main();
}

export async function main(argv = process.argv.slice(2),
  {admin: injected = null, now = undefined, commit = undefined} = {}) {
  const args = parseCommonArgs(argv, {booleanFlags: [], valueFlags: ["--backup-file"],
    allowPositionals: false, customFieldCase: "camel"});
  if (args.help) {
    printHelp();
    return null;
  }
  if (!args.env && !args.project && !args.emulatorHost) {
    throw new Error("Name the target explicitly with --env <dev|prod>, --project <id> or --emulator. " +
      "This tool never falls back to an ambient project.");
  }
  if (args.apply && !args.backupFile) {
    throw new Error("--apply requires --backup-file <path>, which saves every value the run changes.");
  }
  const projectId = resolveFirebaseProjectId({env: args.env, project: args.project, defaultEnv: null});
  assertProdWriteAllowed({env: args.env, projectId, apply: args.apply, allowProd: args.allowProd,
    confirmProd: args.confirmProd, action: "move the people off event invitation links in"});
  if (args.emulatorHost) process.env.FIRESTORE_EMULATOR_HOST = args.emulatorHost;

  const admin = injected ?? requireFromFunctions("firebase-admin");
  admin.initializeApp({projectId});
  const db = admin.firestore();
  const {FieldValue} = admin.firestore;

  const plan = await buildPlan(db);
  print({projectId, summary: plan.summary}, args.json);
  if (!args.apply) {
    console.log("\nDry run only. Nothing was written.");
    return plan;
  }
  writeBackup(args.backupFile, {projectId, links: plan.links});
  // The applied run is recorded in dataToolRuns (FIX-7).
  await withRunRecord(db, {tool: import.meta.url, projectId, scope: "event-invite-link-people",
    ...(now ? {now} : {}), ...(commit ? {commit} : {})},
  async () => applyPlan(db, plan, FieldValue));
  const after = await buildPlan(db);
  print({leftAfterApply: after.summary}, args.json);
  return plan;
}

/** Whether a link's row still holds anything that belongs on the server-only record. */
function needsMove(row) {
  return PEOPLE.some((field) => row[field]) ||
    (row.linkKind === "directRecipient" && (row.openCount > 0 || row.likelyHumanOpenCount > 0));
}

/** The rows to move, with the values a backup needs. Never a token. */
export async function buildPlan(db) {
  const links = [];
  let withoutSecret = 0;
  const count = {ownersMoved: 0, recipientsMoved: 0, peopleGone: 0, invitationsEnded: 0, opensMoved: 0};
  for await (const page of pages(db.collection("eventInviteLinks"))) {
    const rows = page.filter((doc) => needsMove(doc.data()));
    for (let i = 0; i < rows.length; i += AT_ONCE) {
      const read = await Promise.all(rows.slice(i, i + AT_ONCE).map(async (doc) => ({doc,
        secret: await db.doc(`eventInviteLinkSecrets/${doc.id}`).get(),
        gone: await peopleGone(db, doc.data(), (ref) => ref.get())})));
      for (const {doc, secret, gone} of read) {
        const row = doc.data();
        // Nothing can hold its people, so leave it for a person to look at.
        if (!secret.exists) {
          withoutSecret += 1;
          continue;
        }
        links.push({id: doc.id, before: Object.fromEntries(
          [...PEOPLE, "hostUid", "openCount", "likelyHumanOpenCount", "disabledAt"]
            .filter((field) => Object.hasOwn(row, field)).map((field) => [field, row[field]]))});
        if (row.ownerUid) count[gone.owner ? "peopleGone" : "ownersMoved"] += 1;
        if (row.intendedRecipientContactId) count[gone.recipient ? "peopleGone" : "recipientsMoved"] += 1;
        if (gone.recipient && !row.disabledAt) count.invitationsEnded += 1;
        if (row.linkKind === "directRecipient") count.opensMoved += row.openCount ?? 0;
      }
    }
  }
  return {links, summary: {links: links.length, ...count, skippedWithoutSecret: withoutSecret}};
}

/** Moves each planned link in its own transaction, so an open meanwhile isn't lost. */
export async function applyPlan(db, plan, fieldValue) {
  let moved = 0;
  for (let i = 0; i < plan.links.length; i += AT_ONCE) {
    const done = await Promise.all(plan.links.slice(i, i + AT_ONCE)
      .map(({id}) => db.runTransaction((tx) => moveLink(tx, db, id, fieldValue))));
    moved += done.filter(Boolean).length;
  }
  return {moved};
}

async function moveLink(tx, db, id, fieldValue) {
  const rowRef = db.doc(`eventInviteLinks/${id}`);
  const secretRef = db.doc(`eventInviteLinkSecrets/${id}`);
  const [rowSnap, secretSnap] = await Promise.all([tx.get(rowRef), tx.get(secretRef)]);
  if (!rowSnap.exists || !secretSnap.exists || !needsMove(rowSnap.data())) return false;
  const row = rowSnap.data();
  const gone = await peopleGone(db, row, (ref) => tx.get(ref));
  const now = fieldValue.serverTimestamp();
  const toOnePerson = row.linkKind === "directRecipient";

  const secret = {updatedAt: now};
  const kept = secretSnap.data();
  const move = (field, isGone) => {
    // The server-only record wins where it already says.
    if (Object.hasOwn(row, field) && kept[field] === undefined) secret[field] = isGone ? null : row[field] ?? null;
  };
  move("ownerUid", gone.owner);
  move("ownerContactId", gone.owner);
  move("intendedRecipientContactId", gone.recipient);
  if (row.campaignId && kept.campaignId === undefined) secret.campaignId = row.campaignId;
  if (toOnePerson && !gone.recipient) {
    secret.openCount = fieldValue.increment(row.openCount ?? 0);
    secret.likelyHumanOpenCount = fieldValue.increment(row.likelyHumanOpenCount ?? 0);
  }
  tx.update(secretRef, secret);
  tx.update(rowRef, {
    ...Object.fromEntries(PEOPLE.filter((field) => Object.hasOwn(row, field))
      .map((field) => [field, fieldValue.delete()])),
    ...(row.ownerUid && row.hostUid === row.ownerUid ? {hostUid: row.organizerId} : {}),
    ...(toOnePerson ? {openCount: 0, likelyHumanOpenCount: 0} : {}),
    ...(gone.recipient && !row.disabledAt ? {disabledAt: now} : {}),
    updatedAt: now,
  });
  return true;
}

/**
 * Whether the owner a row names deleted their account, and whether the contact
 * it was sent to no longer exists. Not a contact's `deletedAt`, which a merge
 * sets, and not a missing user document, which a website guest never had.
 */
async function peopleGone(db, row, read) {
  const [owner, recipient] = await Promise.all([
    row.ownerUid ? read(db.doc(`deletedUsers/${row.ownerUid}`)) : null,
    row.intendedRecipientContactId ? read(db.doc(`organizerContacts/${row.intendedRecipientContactId}`)) : null,
  ]);
  return {
    owner: owner !== null && owner.exists,
    recipient: recipient !== null && !recipient.exists,
  };
}

/** Account and contact ids, so it stays out of the repository and readable by its owner only. */
function writeBackup(file, backup) {
  const target = path.resolve(file);
  if (!path.relative(repoRoot, target).startsWith("..")) {
    throw new Error("Keep the backup file outside the repository: it names accounts and contacts.");
  }
  fs.writeFileSync(target, `${JSON.stringify(backup, null, 2)}\n`, {flag: "wx", mode: 0o600});
  console.log(`\nSaved ${backup.links.length} link(s) to ${target}.`);
}

async function* pages(collection) {
  let last = null;
  for (;;) {
    let query = collection.orderBy("__name__").limit(PAGE_SIZE);
    if (last) query = query.startAfter(last);
    const {docs} = await query.get();
    yield docs;
    if (docs.length < PAGE_SIZE) return;
    last = docs.at(-1);
  }
}

function print(value, json) {
  if (json) {
    console.log(JSON.stringify(value, null, 2));
    return;
  }
  for (const [title, entry] of Object.entries(value)) {
    console.log(typeof entry === "string" ? `${title}: ${entry}` : `${title}:`);
    if (typeof entry !== "string") for (const [key, total] of Object.entries(entry)) console.log(`  ${key}: ${total}`);
  }
}

function printHelp() {
  console.log(`Usage: node tool/data/move_invite_link_people.mjs (--env <name> | --project <id> | --emulator) [options]

Moves who an event invitation was made for, and the opens of one sent to one
person, off eventInviteLinks (which managers read) into the server-only
eventInviteLinkSecrets. Dry run by default. Prints totals, never ids.

Options:
  --env <dev|prod>          Resolve the project id from .firebaserc.
  --project <id>            Use an explicit Firebase project id.
  --emulator                Use the Firestore emulator at 127.0.0.1:8080.
  --emulator-host <host>    Use a custom Firestore emulator host.
  --apply                   Write the moves.
  --backup-file <path>      Required with --apply: a new file outside the repository.
  --allow-prod              Required with --apply when the target is prod.
  --json                    Machine-readable totals.
`);
}
