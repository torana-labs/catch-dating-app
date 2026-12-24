import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import {main} from "./move_invite_link_people.mjs";

const DELETE = Symbol("delete");
const NOW = "server-time";
const run = {now: () => 1_790_000_000_000, commit: {sha: null, dirty: null}};

/** In-memory Firestore with only what the tool calls. */
function fakeAdmin(initial, {beforeCommit = () => undefined} = {}) {
  const docs = new Map(Object.entries(structuredClone(initial)));
  const snapshot = (at) => ({id: at.split("/").at(-1), exists: docs.has(at), data: () => structuredClone(docs.get(at))});
  const update = (at, patch) => {
    assert.ok(docs.has(at), `update of a missing document: ${at}`);
    const next = {...docs.get(at)};
    for (const [key, value] of Object.entries(patch)) {
      if (value === DELETE) delete next[key];
      else next[key] = value?.increment === undefined ? value : (next[key] ?? 0) + value.increment;
    }
    docs.set(at, next);
  };
  const doc = (at) => ({path: at, get: async () => snapshot(at), set: async (data) => void docs.set(at, {...data}),
    update: async (data) => update(at, data)});
  const query = (id, after = "", max = Infinity) => ({
    orderBy: () => query(id, after, max),
    limit: (value) => query(id, after, value),
    startAfter: (snap) => query(id, `${id}/${snap.id}`, max),
    get: async () => ({docs: [...docs.keys()].filter((at) => at.startsWith(`${id}/`) && at > after).sort().slice(0, max).map(snapshot)}),
  });
  const db = {docs, doc, collection: (id) => ({...query(id), doc: (name) => doc(`${id}/${name}`)}),
    runTransaction: async (body) => {
      beforeCommit(docs);
      const writes = [];
      const result = await body({
        get: async (ref) => {
          assert.equal(writes.length, 0, "reads come before writes");
          return snapshot(ref.path);
        },
        update: (ref, patch) => writes.push(() => update(ref.path, patch))});
      writes.forEach((write) => write());
      return result;
    }};
  const firestore = Object.assign(() => db, {FieldValue: {delete: () => DELETE, serverTimestamp: () => NOW,
    increment: (value) => ({increment: value})}});
  return {db, firestore, initializeApp: () => undefined};
}

const base = {organizerId: "org-1", hostUid: "host-1", disabledAt: null, openCount: 0, likelyHumanOpenCount: 0};
const world = () => ({
  "users/guest-1": {displayName: "Guest"},
  "deletedUsers/guest-gone": {status: "completed"},
  "organizerContacts/contact-1": {organizerId: "org-1", deletedAt: null},
  "eventInviteLinks/channel": {...base, linkKind: "hostChannel", openCount: 9, ownerUid: null, intendedRecipientContactId: null},
  "eventInviteLinkSecrets/channel": {token: "t0"},
  "eventInviteLinks/referral": {...base, linkKind: "attendeeReferrer", hostUid: "guest-1", ownerUid: "guest-1",
    ownerContactId: null, openCount: 7, likelyHumanOpenCount: 6},
  "eventInviteLinkSecrets/referral": {token: "t1"},
  "eventInviteLinks/sent": {...base, linkKind: "directRecipient", campaignId: "campaign-1",
    intendedRecipientContactId: "contact-1", openCount: 3, likelyHumanOpenCount: 2},
  // One open since the Functions that count here went live.
  "eventInviteLinkSecrets/sent": {token: "t2", openCount: 1, likelyHumanOpenCount: 1},
  "eventInviteLinks/shared-by-gone": {...base, linkKind: "attendeeReferrer", hostUid: "guest-gone", ownerUid: "guest-gone", openCount: 4},
  "eventInviteLinkSecrets/shared-by-gone": {token: "t3"},
  "eventInviteLinks/sent-to-gone": {...base, linkKind: "directRecipient", intendedRecipientContactId: "contact-gone", openCount: 5},
  "eventInviteLinkSecrets/sent-to-gone": {token: "t4"},
  "eventInviteLinks/no-secret": {...base, linkKind: "attendeeReferrer", ownerUid: "guest-1"},
});
const backupFile = () => path.join(fs.mkdtempSync(path.join(os.tmpdir(), "invite-links-")), "backup.json");

test("a dry run writes nothing and prints no id or token", async () => {
  const admin = fakeAdmin(world());
  const printed = [];
  const log = console.log;
  console.log = (line) => printed.push(line);
  let plan;
  try {
    plan = await main(["--emulator"], {admin});
  } finally {
    console.log = log;
  }
  assert.deepEqual(plan.summary, {links: 4, ownersMoved: 1, recipientsMoved: 1, peopleGone: 2,
    invitationsEnded: 1, opensMoved: 8, skippedWithoutSecret: 1});
  assert.deepEqual(Object.fromEntries(admin.db.docs), world());
  assert.doesNotMatch(printed.join("\n"), /guest-|contact-1|t[0-4]\b/u);
});

test("moves the people off the row managers read, and keeps every shared total", async () => {
  const admin = fakeAdmin(world());
  const file = backupFile();
  await main(["--emulator", "--json", "--apply", "--backup-file", file], {admin, ...run});
  const {docs} = admin.db;
  assert.deepEqual(docs.get("eventInviteLinks/channel"), world()["eventInviteLinks/channel"]);

  assert.deepEqual(docs.get("eventInviteLinks/referral"), {...base, hostUid: "org-1", linkKind: "attendeeReferrer",
    openCount: 7, likelyHumanOpenCount: 6, updatedAt: NOW});
  assert.deepEqual(docs.get("eventInviteLinkSecrets/referral"), {token: "t1", ownerUid: "guest-1", ownerContactId: null, updatedAt: NOW});

  assert.deepEqual(docs.get("eventInviteLinks/sent"), {...base, linkKind: "directRecipient", campaignId: "campaign-1", updatedAt: NOW});
  assert.deepEqual(docs.get("eventInviteLinkSecrets/sent"), {token: "t2", intendedRecipientContactId: "contact-1",
    campaignId: "campaign-1", openCount: 4, likelyHumanOpenCount: 3, updatedAt: NOW});

  // People who are gone aren't carried over.
  assert.equal(docs.get("eventInviteLinkSecrets/shared-by-gone").ownerUid, null);
  assert.equal(docs.get("eventInviteLinks/shared-by-gone").openCount, 4);
  assert.equal(docs.get("eventInviteLinkSecrets/sent-to-gone").intendedRecipientContactId, null);
  assert.equal(docs.get("eventInviteLinkSecrets/sent-to-gone").openCount, undefined);
  assert.equal(docs.get("eventInviteLinks/sent-to-gone").disabledAt, NOW);
  assert.doesNotMatch(JSON.stringify([...docs].filter(([at]) => at.startsWith("eventInviteLinks/") && !at.endsWith("no-secret"))),
    /guest-|contact-/u);

  const runs = [...docs].filter(([at]) => at.startsWith("dataToolRuns/"));
  assert.deepEqual([runs.length, runs[0][1].status], [1, "succeeded"]);
  assert.doesNotMatch(JSON.stringify(runs), /guest-|contact-/u);

  // The backup has each value the run changed, no token, and only its owner can read it.
  const saved = fs.readFileSync(file, "utf8");
  assert.deepEqual(JSON.parse(saved).links.find(({id}) => id === "referral").before,
    {ownerUid: "guest-1", ownerContactId: null, hostUid: "guest-1", openCount: 7, likelyHumanOpenCount: 6, disabledAt: null});
  assert.doesNotMatch(saved, /"t[0-4]"/u);
  assert.equal(fs.statSync(file).mode & 0o777, 0o600);
});

test("keeps a website guest's own link and a merged contact's invitation working", async () => {
  const admin = fakeAdmin({
    // This guest joined on the website, so there is no users/web-guest.
    "eventInviteLinks/web": {...base, linkKind: "attendeeReferrer", hostUid: "web-guest", ownerUid: "web-guest", ownerContactId: "contact-2"},
    "eventInviteLinkSecrets/web": {token: "t1"},
    "organizerContacts/merged": {organizerId: "org-1", deletedAt: "a while ago", identityState: "merged", mergedIntoContactId: "contact-2"},
    "eventInviteLinks/sent": {...base, linkKind: "directRecipient", intendedRecipientContactId: "merged", openCount: 2},
    "eventInviteLinkSecrets/sent": {token: "t2"},
  });
  const plan = await main(["--emulator", "--json", "--apply", "--backup-file", backupFile()], {admin, ...run});
  assert.deepEqual([plan.summary.peopleGone, plan.summary.invitationsEnded], [0, 0]);
  const {docs} = admin.db;
  assert.deepEqual([docs.get("eventInviteLinkSecrets/web").ownerUid, docs.get("eventInviteLinkSecrets/web").ownerContactId],
    ["web-guest", "contact-2"]);
  assert.equal(docs.get("eventInviteLinkSecrets/sent").intendedRecipientContactId, "merged");
  assert.equal(docs.get("eventInviteLinkSecrets/sent").openCount, 2);
  assert.equal(docs.get("eventInviteLinks/sent").disabledAt, null);
});

test("a second run finds nothing, and an open during the first isn't lost", async () => {
  let opened = false;
  const admin = fakeAdmin(world(), {beforeCommit: (docs) => {
    if (opened) return;
    opened = true;
    docs.get("eventInviteLinkSecrets/sent").openCount += 1;
  }});
  await main(["--emulator", "--json", "--apply", "--backup-file", backupFile()], {admin, ...run});
  assert.equal(admin.db.docs.get("eventInviteLinkSecrets/sent").openCount, 5);
  const again = await main(["--emulator", "--json"], {admin});
  assert.equal(again.summary.links, 0);
});

test("refuses to apply without a safe place for the backup", async () => {
  const admin = fakeAdmin(world());
  await assert.rejects(main(["--emulator", "--apply"], {admin, ...run}), /--backup-file/u);
  await assert.rejects(main(["--emulator", "--apply", "--backup-file", "backup.json"], {admin, ...run}), /outside the repository/u);
  await assert.rejects(main(["--apply", "--backup-file", backupFile()], {admin, ...run}), /Name the target/u);
  assert.deepEqual(Object.fromEntries(admin.db.docs), world());
});
