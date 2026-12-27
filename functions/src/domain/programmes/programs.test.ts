import assert from "node:assert/strict";
import test from "node:test";
import * as admin from "firebase-admin";
import {baseSeed, deps, request, now} from "../../platform/testing/programFixtures";
import {FakeFirestore} from "../../platform/testing/programFirestore";
import {
  createOrganizerProgramHandler,
  getOrganizerProgramHandler,
  updateOrganizerProgramHandler,
} from "./programs";
import {archiveProgramHandler, unarchiveProgramHandler} from
  "./programRetention";

const input = (extra: Record<string, unknown> = {}) => ({
  organizerId: "org-1", kind: "wedding", title: "Wedding weekend",
  timezone: "Asia/Kolkata", startsAtMillis: now.toMillis(),
  endsAtMillis: now.toMillis() + 86_400_000,
  capabilities: ["arrivalsTransport"],
  ...extra,
});
const code = (expected: string) => (error: unknown) =>
  (error as {code?: string}).code === expected;
const create = (db: FakeFirestore, extra: Record<string, unknown> = {},
  uid = "manager-1") => createOrganizerProgramHandler(
  request(input(extra), uid), deps(db));
function removeOrganizerRole(db: FakeFirestore): void {
  db.updateDoc("organizers/org-1", {ownerUserId: "replacement",
    hostUserId: "replacement", hostUserIds: ["replacement"], hostProfiles: []});
}

function grantProgramAdmin(db: FakeFirestore, deadline = now.toMillis() + 1000):
  void {
  db.setDoc("programStaffGrants/program-1__admin", {
    ...db.getDoc("programStaffGrants/program-1__dispatcher-1")!,
    uid: "admin", createdBy: "manager-1",
    expiresAt: admin.firestore.Timestamp.fromMillis(deadline),
    duties: [{duty: "programAdmin", pickupPointIds: [], hotelIds: [],
      functionIds: [], expiresAtMillis: deadline}],
  });
}

test("creator reopens and edits only their program after organizer-role loss",
  async () => {
    const seed = baseSeed();
    seed["organizerPrograms/other"] = {
      ...seed["organizerPrograms/program-1"], createdBy: "replacement",
    };
    const db = new FakeFirestore(seed);
    removeOrganizerRole(db);
    const detail = await getOrganizerProgramHandler(
      request({programId: "program-1"}, "manager-1"), deps(db));
    assert.equal(detail.program.programId, "program-1");
    const edited = await updateOrganizerProgramHandler(request({
      programId: "program-1", expectedRevision: 3, title: "Creator's update",
    }, "manager-1"), deps(db));
    assert.equal(db.getDoc("organizerPrograms/program-1")!.createdBy,
      "manager-1");
    assert.equal(db.getDoc("organizerPrograms/program-1")!.revision,
      edited.revision);
    const before = new Map(db.docs);
    await assert.rejects(updateOrganizerProgramHandler(request({
      programId: "program-1", expectedRevision: 3, title: "Stale update",
    }, "manager-1"), deps(db)), code("aborted"));
    await assert.rejects(getOrganizerProgramHandler(
      request({programId: "other"}, "manager-1"), deps(db)),
    code("permission-denied"));
    assert.deepEqual(db.docs, before);
  });

test("branding is set, read back and cleared through the update", async () => {
  const db = new FakeFirestore(baseSeed());
  const branding = {color: "marigold",
    coverImagePath: "programs/program-1/branding/cover.jpg",
    creditLine: "  Meher Shah Weddings "};
  await assert.rejects(updateOrganizerProgramHandler(request({
    programId: "program-1", expectedRevision: 3,
    branding: {...branding, coverImagePath: "programs/other/branding/x.jpg"},
  }, "manager-1"), deps(db)), code("invalid-argument"));
  const edited = await updateOrganizerProgramHandler(request({
    programId: "program-1", expectedRevision: 3, branding,
  }, "manager-1"), deps(db));
  const detail = await getOrganizerProgramHandler(
    request({programId: "program-1"}, "manager-1"), deps(db));
  assert.deepEqual(detail.program.branding, {...branding,
    creditLine: "Meher Shah Weddings"});
  await updateOrganizerProgramHandler(request({
    programId: "program-1", expectedRevision: edited.revision,
    branding: null,
  }, "manager-1"), deps(db));
  const cleared = await getOrganizerProgramHandler(
    request({programId: "program-1"}, "manager-1"), deps(db));
  assert.equal(cleared.program.branding, undefined);
});

test("a wedding binds its own WhatsApp number of the same organiser",
  async () => {
    const db = new FakeFirestore({...baseSeed(),
      "organizerSenderConnections/conn-own": {organizerId: "org-1",
        channel: "whatsapp", status: "pending"},
      "organizerSenderConnections/conn-other": {organizerId: "org-2",
        channel: "whatsapp", status: "active"},
    });
    await assert.rejects(updateOrganizerProgramHandler(request({
      programId: "program-1", expectedRevision: 3,
      whatsappSenderConnectionId: "conn-other",
    }, "manager-1"), deps(db)), code("failed-precondition"));
    const bound = await updateOrganizerProgramHandler(request({
      programId: "program-1", expectedRevision: 3,
      whatsappSenderConnectionId: "conn-own",
    }, "manager-1"), deps(db));
    assert.equal(db.getDoc("organizerPrograms/program-1")!
      .whatsappSenderConnectionId, "conn-own");
    await updateOrganizerProgramHandler(request({
      programId: "program-1", expectedRevision: bound.revision,
      whatsappSenderConnectionId: null,
    }, "manager-1"), deps(db));
    assert.equal(db.getDoc("organizerPrograms/program-1")!
      .whatsappSenderConnectionId, null);
  });

test("organizer-only managers keep setup but have no archive or restore action",
  async () => {
    const db = new FakeFirestore(baseSeed());
    removeOrganizerRole(db);
    const detail = await getOrganizerProgramHandler(
      request({programId: "program-1"}, "replacement"), deps(db));
    assert.equal(detail.counts.guests, 2);
    assert.equal(JSON.stringify(detail).includes("Rohan Sharma"), false);
    assert.equal(JSON.stringify(detail).includes("+919999900001"), false);
    const edited = await updateOrganizerProgramHandler(request({
      programId: "program-1", expectedRevision: 3, title: "Managed setup",
    }, "replacement"), deps(db));
    const before = new Map(db.docs);
    await assert.rejects(archiveProgramHandler(request({
      programId: "program-1", expectedRevision: edited.revision,
    }, "replacement"), deps(db)), code("permission-denied"));
    await assert.rejects(unarchiveProgramHandler(request({
      programId: "program-1", expectedRevision: edited.revision,
    }, "replacement"), deps(db)), code("permission-denied"));
    assert.deepEqual(db.docs, before);
  });

test("approved program admin can open and edit their exact program only",
  async () => {
    const db = new FakeFirestore(baseSeed());
    grantProgramAdmin(db);
    await getOrganizerProgramHandler(
      request({programId: "program-1"}, "admin"), deps(db));
    const edited = await updateOrganizerProgramHandler(request({
      programId: "program-1", expectedRevision: 3, title: "Admin setup",
    }, "admin"), deps(db));
    const before = new Map(db.docs);
    await assert.rejects(archiveProgramHandler(
      request({programId: "program-1", expectedRevision: edited.revision},
        "admin"), deps(db)), code("permission-denied"));
    await assert.rejects(unarchiveProgramHandler(
      request({programId: "program-1", expectedRevision: edited.revision},
        "admin"), deps(db)), code("permission-denied"));
    await assert.rejects(getOrganizerProgramHandler(
      request({programId: "program-1"}, "greeter-1"), deps(db)),
    code("permission-denied"));
    assert.deepEqual(db.docs, before);
  });

test("program admin expiry during setup reads returns no stale authorized view",
  async () => {
    const db = new FakeFirestore(baseSeed());
    grantProgramAdmin(db);
    let clock = now;
    const read = db.runQuery.bind(db);
    db.runQuery = async (query) => {
      const result = await read(query);
      if (query.collectionPath === "programStaffGrants") {
        clock = admin.firestore.Timestamp.fromMillis(now.toMillis() + 1000);
      }
      return result;
    };
    const before = new Map(db.docs);
    await assert.rejects(getOrganizerProgramHandler(
      request({programId: "program-1"}, "admin"),
      deps(db, {now: () => clock})), code("permission-denied"));
    assert.deepEqual(db.docs, before);
  });

test("program admin expiry before the setup write preserves the saved draft",
  async () => {
    const db = new FakeFirestore(baseSeed());
    grantProgramAdmin(db);
    let clock = now;
    const read = db.getDoc.bind(db);
    db.getDoc = (path) => {
      const result = read(path);
      if (path === "programStaffGrants/program-1__admin") {
        clock = admin.firestore.Timestamp.fromMillis(now.toMillis() + 1000);
      }
      return result;
    };
    const before = new Map(db.docs);
    await assert.rejects(updateOrganizerProgramHandler(request({
      programId: "program-1", expectedRevision: 3, title: "Expired edit",
    }, "admin"), deps(db, {now: () => clock})), code("permission-denied"));
    assert.deepEqual(db.docs, before);
  });

test("a creator who left the organizer archives and restores within the grace",
  async () => {
    const db = new FakeFirestore(baseSeed());
    removeOrganizerRole(db);
    const archived = await archiveProgramHandler(request({
      programId: "program-1", expectedRevision: 3,
    }, "manager-1"), deps(db));
    const before = new Map(db.docs);
    await assert.rejects(unarchiveProgramHandler(request({
      programId: "program-1", expectedRevision: 3,
    }, "manager-1"), deps(db)), code("aborted"));
    await assert.rejects(unarchiveProgramHandler(request({
      programId: "program-1", expectedRevision: archived.revision,
    }, "manager-1"), deps(db, {now: () =>
      admin.firestore.Timestamp.fromMillis(archived.anonymizeAtMillis)})),
    code("failed-precondition"));
    assert.deepEqual(db.docs, before);
    await unarchiveProgramHandler(request({programId: "program-1",
      expectedRevision: archived.revision}, "manager-1"), deps(db));
    const restored = db.getDoc("organizerPrograms/program-1")!;
    assert.equal(restored.status, "active");
    assert.equal(restored.anonymizeAt ?? null, null);
  });

test("create saves an active program under the ID it returns", async () => {
  const db = new FakeFirestore(baseSeed());
  const result = await create(db, {requestId: "program-create-request-1"});
  const saved = db.getDoc(`organizerPrograms/${result.entityId}`)!;
  assert.equal(saved.status, "active");
  assert.equal(saved.title, "Wedding weekend");
  assert.equal(saved.timezone, "Asia/Kolkata");
  assert.equal(saved.createdBy, "manager-1");
});

test(
  "missing required fields and equal/reversed dates write nothing",
  async () => {
    for (const extra of [
      {title: " "}, {kind: ""}, {timezone: " "},
      {timezone: "Not/AZone"},
      {startsAtMillis: undefined}, {endsAtMillis: undefined},
      {endsAtMillis: now.toMillis()},
      {endsAtMillis: now.toMillis() - 1},
    ]) {
      const db = new FakeFirestore(baseSeed());
      const before = new Map(db.docs);
      await assert.rejects(create(db, extra), code("invalid-argument"));
      assert.deepEqual(db.docs, before);
    }
  }
);

test("update rejects a non-IANA program timezone without writing", async () => {
  const db = new FakeFirestore(baseSeed());
  const before = new Map(db.docs);
  await assert.rejects(
    updateOrganizerProgramHandler(request({
      programId: "program-1",
      expectedRevision: 3,
      timezone: "Not/AZone",
    }, "manager-1"), deps(db)),
    code("invalid-argument")
  );
  assert.deepEqual(db.docs, before);
});

test(
  "lost-response replay and concurrent duplicate submits create one ID",
  async () => {
    const db = new FakeFirestore(baseSeed());
    const key = {requestId: "program-create-request-1"};
    const first = await create(db, key);
    const replay = await create(db, key);
    assert.equal(replay.entityId, first.entityId);
    assert.equal(replay.alreadyApplied, true);
    const concurrent = await Promise.all([create(db, key), create(db, key)]);
    assert.ok(concurrent.every((row) => row.entityId === first.entityId));
    assert.equal([...db.docs.keys()].filter((path) =>
      path.startsWith("organizerPrograms/")).length, 2);
  }
);

test(
  "request reuse with a changed body cannot overwrite or create",
  async () => {
    const db = new FakeFirestore(baseSeed());
    const key = {requestId: "program-create-request-1"};
    await create(db, key);
    const before = new Map(db.docs);
    await assert.rejects(create(db, {...key, title: "Different program"}),
      code("failed-precondition"));
    assert.deepEqual(db.docs, before);
  }
);

test(
  "same title is allowed for distinct requests; legacy IDs stay intact",
  async () => {
    const db = new FakeFirestore(baseSeed());
    const legacy = db.getDoc("organizerPrograms/program-1");
    const first = await create(db, {requestId: "program-create-request-1"});
    const second = await create(db, {requestId: "program-create-request-2"});
    const oldClient = await create(db);
    assert.notEqual(first.entityId, second.entityId);
    assert.notEqual(first.entityId, oldClient.entityId);
    assert.deepEqual(db.getDoc("organizerPrograms/program-1"), legacy);
  }
);

test(
  "create and receipt replay recheck current organizer authority",
  async () => {
    const db = new FakeFirestore(baseSeed());
    await assert.rejects(create(db, {}, "outsider"), code("permission-denied"));
    const key = {requestId: "program-create-request-1"};
    await create(db, key);
    db.updateDoc("organizers/org-1", {ownerUserId: "other",
      hostUserId: "other", hostUserIds: ["other"], hostProfiles: []});
    const before = new Map(db.docs);
    await assert.rejects(create(db, key), code("permission-denied"));
    assert.deepEqual(db.docs, before);
  }
);

test(
  "deleted accounts cannot create, replay or read a program",
  async () => {
    const db = new FakeFirestore(baseSeed());
    const key = {requestId: "program-create-request-1"};
    await create(db, key);
    db.setDoc("deletedUsers/manager-1", {status: "processing"});
    const before = new Map(db.docs);
    await assert.rejects(create(db, key), code("permission-denied"));
    await assert.rejects(getOrganizerProgramHandler(
      request({programId: "program-1"}, "manager-1"), deps(db)),
    code("permission-denied"));
    await assert.rejects(updateOrganizerProgramHandler(request({
      programId: "program-1", expectedRevision: 3, title: "Deleted actor edit",
    }, "manager-1"), deps(db)), code("permission-denied"));
    assert.deepEqual(db.docs, before);
  }
);

test("the same request key remains isolated to its organizer", async () => {
  const seed = baseSeed();
  seed["organizers/org-2"] = {...seed["organizers/org-1"]};
  const db = new FakeFirestore(seed);
  const key = {requestId: "program-create-request-1"};
  const first = await create(db, key);
  const second = await create(db, {...key, organizerId: "org-2"});
  assert.notEqual(first.entityId, second.entityId);
  assert.equal(db.getDoc(`organizerPrograms/${second.entityId}`)!.organizerId,
    "org-2");
});

test("a new programme is on every organizer manager's list, not only its " +
  "creator's", async () => {
  const db = new FakeFirestore(baseSeed());
  db.updateDoc("organizers/org-1", {
    hostUserIds: ["manager-1", "co-manager"]});
  const {entityId} = await create(db);
  const view = (uid: string) =>
    db.getDoc(`programAccessViews/${entityId}__${uid}`);
  assert.equal(view("manager-1")?.role, "manager");
  // Setup only: the list row and detail, with no duty.
  const coManager = view("co-manager");
  assert.equal(coManager?.organizerManager, true);
  assert.equal(coManager?.status, "inactive");
  assert.deepEqual(coManager?.duties, {});
  assert.equal(view("dispatcher-1"), undefined);
});
