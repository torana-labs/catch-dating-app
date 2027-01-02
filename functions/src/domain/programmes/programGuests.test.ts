import {seedWorkspaceFieldAssertions} from
  "./workspaces/workspaceFieldFixture";
import assert from "node:assert/strict";
import test from "node:test";
import * as admin from "firebase-admin";
import {baseSeed, deps, request, now} from "../../platform/testing/programFixtures";
import {FakeFirestore, type FakeData} from
  "../../platform/testing/programFirestore";
import {listProgramHouseholdsHandler, upsertProgramGuestHandler,
  upsertProgramHouseholdHandler} from "./programGuests";
import {importProgramManifestHandler} from "./programManifestImport";
import {contractValidator} from "../../platform/testing/contractTestValidators";

const validateProgramHouseholdDocument =
  contractValidator("ProgramHouseholdDocument");

const household = (members: string[]): FakeData => ({
  programId: "program-1", organizerId: "org-1", label: "Family",
  primaryContactName: "Household contact", primaryPhoneE164: "+919900000000",
  primaryEmail: null, memberGuestIds: members, deliveryPreference: "none",
  createdAt: now, updatedAt: now, revision: 1,
});
const seed = (): Record<string, FakeData> =>
  seedWorkspaceFieldAssertions({...baseSeed(),
    "programHouseholds/first": household(["guest-1"]),
    "programHouseholds/second": household(["guest-2"]),
    "programGuests/guest-1": {...baseSeed()["programGuests/guest-1"],
      householdId: "first", externalReference: "person-one"},
    "programGuests/guest-2": {...baseSeed()["programGuests/guest-2"],
      householdId: "second"},
  });
const members = (db: FakeFirestore, id: string) =>
  db.getDoc(`programHouseholds/${id}`)!.memberGuestIds;
const guestEdit = (db: FakeFirestore, patch: object = {}, uid = "manager-1") =>
  upsertProgramGuestHandler(request({programId: "program-1",
    guestId: "guest-1", displayName: "Rohan Sharma", expectedRevision: 1,
    ...patch}, uid), deps(db));
const householdEdit = (db: FakeFirestore, patch: object = {},
  uid = "manager-1") =>
  upsertProgramHouseholdHandler(request({programId: "program-1",
    householdId: "first", label: "Updated family",
    primaryContactName: "Household contact", expectedRevision: 1,
    memberGuestIds: ["guest-1"], ...patch}, uid), deps(db));

function assertHouseholdContracts(db: FakeFirestore) {
  for (const [path, doc] of db.docs) {
    if (!path.startsWith("programHouseholds/")) continue;
    assert.ok(validateProgramHouseholdDocument(doc),
      `${path}: ${JSON.stringify(validateProgramHouseholdDocument.errors)}`);
  }
}

test("guest moves update both households and retain the empty contact record",
  async () => {
    const db = new FakeFirestore(seed());
    await guestEdit(db, {householdId: "second"});
    assert.deepEqual(members(db, "first"), []);
    assert.deepEqual(members(db, "second"), ["guest-1", "guest-2"]);
    assert.equal(db.getDoc("programGuests/guest-1")!.householdId, "second");
    assert.equal(db.getDoc("programHouseholds/first")!.primaryPhoneE164,
      "+919900000000");
    assertHouseholdContracts(db);
  });

test("clearing a household removes the guest from canonical membership",
  async () => {
    const db = new FakeFirestore(seed());
    await guestEdit(db, {householdId: null});
    assert.deepEqual(members(db, "first"), []);
    assert.equal(db.getDoc("programGuests/guest-1")!.householdId, null);
  });

test("profile edits preserve membership without advancing household revision",
  async () => {
    const db = new FakeFirestore(seed());
    const before = db.getDoc("programHouseholds/first");
    await guestEdit(db, {displayName: "Updated name"});
    assert.deepEqual(db.getDoc("programHouseholds/first"), before);
  });

test("a member chosen as the contact brings their own details", async () => {
  const db = new FakeFirestore(seed());
  await householdEdit(db, {memberGuestIds: ["guest-1", "guest-2"],
    primaryContactName: undefined, primaryContactGuestId: "guest-2"});
  const guest = db.getDoc("programGuests/guest-2")!;
  const saved = db.getDoc("programHouseholds/first")!;
  assert.equal(saved.primaryContactGuestId, "guest-2");
  assert.equal(saved.primaryContactName, guest.displayName);
  assert.equal(saved.primaryPhoneE164, guest.phoneE164 ?? null);
  assert.equal(saved.primaryEmail, guest.email ?? null);
  assertHouseholdContracts(db);

  // A rename says nothing about the contact, so it stays.
  await householdEdit(db, {label: "Renamed", primaryContactName: undefined,
    memberGuestIds: ["guest-1", "guest-2"],
    expectedRevision: saved.revision});
  const renamed = db.getDoc("programHouseholds/first")!;
  assert.equal(renamed.label, "Renamed");
  assert.equal(renamed.primaryContactGuestId, "guest-2");
  assert.equal(renamed.primaryContactName, guest.displayName);

  // Once they leave, the household no longer names them as its contact.
  await householdEdit(db, {primaryContactName: undefined,
    memberGuestIds: ["guest-1"], expectedRevision: renamed.revision});
  assert.equal(db.getDoc("programHouseholds/first")!.primaryContactGuestId,
    null);
  assertHouseholdContracts(db);
});

test("a contact's new number reaches their household in the same save",
  async () => {
    const db = new FakeFirestore(seed());
    await householdEdit(db, {primaryContactName: undefined,
      primaryContactGuestId: "guest-1"});
    const before = db.getDoc("programHouseholds/first")!;
    const guest = db.getDoc("programGuests/guest-1")!;
    await guestEdit(db, {phoneE164: "+919911111111",
      expectedRevision: guest.revision});
    const after = db.getDoc("programHouseholds/first")!;
    assert.equal(after.primaryPhoneE164, "+919911111111");
    assert.equal(after.primaryContactGuestId, "guest-1");
    assert.ok(Number(after.revision) > Number(before.revision));
    assertHouseholdContracts(db);
  });

test("a second number stays, moves off and never repeats the first",
  async () => {
    const db = new FakeFirestore(seed());
    const saved = () => db.getDoc("programGuests/guest-1")!;
    const edit = (patch: object) =>
      guestEdit(db, {expectedRevision: undefined, ...patch});
    await edit({phoneE164: "+919911111111"});
    assert.equal("backupPhoneE164" in saved(), false);
    await edit({backupPhoneE164: "+919922222222"});
    await edit({displayName: "Renamed"});
    assert.equal(saved().backupPhoneE164, "+919922222222");
    // Making it the first number leaves no second.
    await edit({phoneE164: "+919922222222"});
    assert.equal(saved().backupPhoneE164, null);
    await edit({backupPhoneE164: "+919911111111"});
    await edit({phoneE164: null});
    assert.equal(saved().backupPhoneE164, null);
  });

test("an edit keeps what it leaves out, whatever changed meanwhile",
  async () => {
    const db = new FakeFirestore(seed());
    const before = db.getDoc("programGuests/guest-1")!;
    // An answer arrives while a host has the guest's details open.
    db.setDoc("programGuests/guest-1", {...before, rsvpStatus: "attending",
      invitationStatus: "responded", revision: Number(before.revision) + 1});
    await guestEdit(db, {displayName: undefined, expectedRevision: undefined,
      phoneE164: "+919922222222"});
    const after = db.getDoc("programGuests/guest-1")!;
    assert.equal(after.displayName, before.displayName);
    assert.equal(after.householdId, before.householdId);
    assert.equal(after.phoneE164, "+919922222222");
    assert.equal(after.rsvpStatus, "attending");
    assert.equal(after.invitationStatus, "responded");
  });

test("a new guest needs a name", async () => {
  const db = new FakeFirestore(seed());
  await assert.rejects(upsertProgramGuestHandler(request({
    programId: "program-1"}, "manager-1"), deps(db)),
  {code: "invalid-argument"});
  assert.equal(db.transactionCommits, 0);
});

test("a rename keeps a contact who was typed by name", async () => {
  const db = new FakeFirestore(seed());
  await householdEdit(db, {label: "Renamed", primaryContactName: undefined});
  const saved = db.getDoc("programHouseholds/first")!;
  assert.equal(saved.primaryContactName, "Household contact");
  assert.equal(saved.primaryPhoneE164, "+919900000000");
  assert.equal(saved.primaryContactGuestId, null);
});

test("a contact is a member, and a new household has one", async () => {
  const db = new FakeFirestore(seed());
  await assert.rejects(householdEdit(db, {primaryContactGuestId: "guest-2"}),
    {code: "invalid-argument"});
  await assert.rejects(upsertProgramHouseholdHandler(request({
    programId: "program-1", label: "New family",
    memberGuestIds: ["guest-1"]}, "manager-1"), deps(db)),
  {code: "invalid-argument"});
  assert.equal(db.transactionCommits, 0);
  const created = await upsertProgramHouseholdHandler(request({
    programId: "program-1", label: "New family",
    primaryContactGuestId: "guest-1", memberGuestIds: ["guest-1"],
  }, "manager-1"), deps(db));
  assert.equal(db.getDoc(`programHouseholds/${created.entityId}`)!
    .primaryContactGuestId, "guest-1");
  assert.deepEqual(members(db, "first"), []);
});

test("household replacement detaches removed guests and moves new members",
  async () => {
    const db = new FakeFirestore(seed());
    await householdEdit(db, {memberGuestIds: ["guest-2"]});
    assert.deepEqual(members(db, "first"), ["guest-2"]);
    assert.deepEqual(members(db, "second"), []);
    assert.equal(db.getDoc("programGuests/guest-1")!.householdId, null);
    assert.equal(db.getDoc("programGuests/guest-2")!.householdId, "first");
    assertHouseholdContracts(db);
  });

test("household can release its final member without deleting contact details",
  async () => {
    const db = new FakeFirestore(seed());
    await householdEdit(db, {memberGuestIds: []});
    assert.deepEqual(members(db, "first"), []);
    assert.equal(db.getDoc("programGuests/guest-1")!.householdId, null);
    assertHouseholdContracts(db);
  });

test("a new guest joins its household in the same transaction", async () => {
  const db = new FakeFirestore(seed());
  const result = await upsertProgramGuestHandler(request({
    programId: "program-1", displayName: "New guest", householdId: "first",
  }, "manager-1"), deps(db));
  assert.deepEqual(new Set(members(db, "first") as string[]),
    new Set(["guest-1", result.entityId]));
});

for (const edit of [guestEdit, householdEdit]) {
  test(`${edit.name} rechecks revoked program authority on contention`,
    async () => {
      const db = new FakeFirestore(seed());
      const before = db.getDoc("programGuests/guest-1");
      db.setDoc("programStaffGrants/program-1__coordinator-1",
        guestDeskGrant("coordinator-1", "programCoordinator"));
      db.beforeCommit = async () => {
        db.beforeCommit = undefined;
        db.updateDoc("programStaffGrants/program-1__coordinator-1",
          {status: "revoked"});
      };
      await assert.rejects(edit(db, {}, "coordinator-1"),
        /active program access/);
      assert.equal(db.transactionCommits, 0);
      assert.deepEqual(db.getDoc("programGuests/guest-1"), before);
      assert.deepEqual(members(db, "first"), ["guest-1"]);
    });
  test(`${edit.name} preserves creator authority after organizer removal`,
    async () => {
      const db = new FakeFirestore(seed());
      db.updateDoc("organizers/org-1", {ownerUserId: "other",
        hostUserId: "other", hostUserIds: ["other"], hostProfiles: []});
      await edit(db);
      assert.equal(db.transactionCommits, 1);
      assert.equal(db.getDoc("organizerPrograms/program-1")!.createdBy,
        "manager-1");
    });
}

for (const path of ["programHouseholds/first", "programHouseholds/second",
  "programGuests/guest-2"]) {
  test(`foreign ownership at ${path} blocks household replacement`,
    async () => {
      const db = new FakeFirestore(seed());
      db.updateDoc(path, {organizerId: "foreign-org"});
      const before = new Map(db.docs);
      await assert.rejects(householdEdit(db, {memberGuestIds: ["guest-2"]}));
      assert.deepEqual(db.docs, before);
    });
}

test("changed related guest ownership causes a transaction retry and rejection",
  async () => {
    const db = new FakeFirestore(seed());
    db.beforeCommit = async () => {
      db.beforeCommit = undefined;
      db.updateDoc("programGuests/guest-2", {programId: "foreign-program"});
    };
    await assert.rejects(householdEdit(db, {memberGuestIds: ["guest-2"]}),
      /guest list has a mistake/u);
    assert.deepEqual(members(db, "first"), ["guest-1"]);
    assert.deepEqual(members(db, "second"), ["guest-2"]);
  });

test("full destination household rejects a guest move atomically", async () => {
  const db = new FakeFirestore(seed());
  db.updateDoc("programHouseholds/second", {
    memberGuestIds: Array.from({length: 50}, (_, i) => `member-${i}`),
  });
  const before = new Map(db.docs);
  await assert.rejects(guestEdit(db, {householdId: "second"}), /50 guests/);
  assert.deepEqual(db.docs, before);
});

test("missing household with an expected revision is not recreated",
  async () => {
    const db = new FakeFirestore(seed());
    await assert.rejects(householdEdit(db, {householdId: "missing"}),
      /does not exist/);
    assert.equal(db.getDoc("programHouseholds/missing"), undefined);
  });

test("stale household revision withholds all membership updates", async () => {
  const db = new FakeFirestore(seed());
  db.updateDoc("programHouseholds/first", {revision: 5});
  const before = new Map(db.docs);
  await assert.rejects(householdEdit(db, {memberGuestIds: ["guest-2"]}),
    /Record changed/);
  assert.deepEqual(db.docs, before);
});

test("removing a stale member cannot clear another household's guest pointer",
  async () => {
    const db = new FakeFirestore(seed());
    db.updateDoc("programGuests/guest-1", {householdId: "second"});
    const before = new Map(db.docs);
    await assert.rejects(householdEdit(db, {memberGuestIds: []}), /guest list has a mistake/u);
    assert.deepEqual(db.docs, before);
  });

test("imports use the same membership move and retain an empty old household",
  async () => {
    const db = new FakeFirestore(seed());
    db.updateDoc("programHouseholds/second", {label: "Other family"});
    const result = await importProgramManifestHandler(request({
      programId: "program-1", mode: "commit", clientOperationId: "move-import",
      rows: [{displayName: "Rohan Sharma", externalReference: "person-one",
        householdLabel: "Other family"}],
    }, "manager-1"), deps(db));
    assert.equal(result.guestsUpdated, 1);
    assert.deepEqual(members(db, "first"), []);
    assert.deepEqual(members(db, "second"), ["guest-1", "guest-2"]);
    assertHouseholdContracts(db);
  });

test("household inventory reports overflow instead of silently dropping rows",
  async () => {
    const db = new FakeFirestore(baseSeed());
    for (let i = 0; i < 501; i++) {
      db.setDoc(`programHouseholds/group-${i}`, household([]));
    }
    await assert.rejects(listProgramHouseholdsHandler(request({
      programId: "program-1",
    }, "manager-1"), deps(db)), /more than 500 households/u);
  });

const guestDeskGrant = (uid: string, duty: string): FakeData => ({
  programId: "program-1", organizerId: "org-1", uid,
  displayName: "Staff", phoneLastFour: "0000",
  duties: [{
    duty, expiresAtMillis: now.toMillis() + 60_000,
    pickupPointIds: [], hotelIds: [],
  }],
  status: "active", createdBy: "manager-1", createdAt: now,
  expiresAt: admin.firestore.Timestamp.fromMillis(
    now.toMillis() + 3_600_000),
  revokedBy: null, revokedAt: null, updatedAt: now, revision: 1,
});

{
  const read = listProgramHouseholdsHandler;
  test(`${read.name} retries a revoked grant before returning private rows`,
    async () => {
      const db = new FakeFirestore({...seed(),
        "programStaffGrants/program-1__desk-1":
          guestDeskGrant("desk-1", "guestRelations")});
      db.beforeCommit = async () => {
        db.beforeCommit = undefined;
        db.updateDoc("programStaffGrants/program-1__desk-1",
          {status: "revoked"});
      };
      await assert.rejects(read(request({programId: "program-1"}, "desk-1"),
        deps(db)), /active program access/);
      assert.equal(db.transactionCommits, 0);
    });

  test(`${read.name} rejects duty expiry while resolving private rows`,
    async () => {
      const db = new FakeFirestore({...seed(),
        "programStaffGrants/program-1__desk-1":
          guestDeskGrant("desk-1", "guestRelations")});
      let clockReads = 0;
      await assert.rejects(read(request({programId: "program-1"}, "desk-1"),
        deps(db, {now: () => ++clockReads === 1 ? now :
          admin.firestore.Timestamp.fromMillis(now.toMillis() + 60_000)})),
      (error: unknown) =>
        (error as {code?: string}).code === "permission-denied");
      assert.equal(db.transactionCommits, 0);
    });

  test(`${read.name} requires program authority beyond organizer ownership`,
    async () => {
      const fixture = seed();
      fixture["organizerPrograms/program-1"].createdBy = "program-creator";
      const db = new FakeFirestore(fixture);
      await assert.rejects(read(request({programId: "program-1"}, "manager-1"),
        deps(db)), /active program access/);
      const page = await read(request({programId: "program-1"},
        "program-creator"), deps(db));
      assert.equal(page.programId, "program-1");
    });

  for (const scope of [
    {pickupPointIds: ["pp-t3"], hotelIds: [], functionIds: []},
    {pickupPointIds: [], hotelIds: ["hotel-1"], functionIds: []},
    {pickupPointIds: ["pp-t3"], hotelIds: ["hotel-1"], functionIds: []},
  ]) {
    test(`${read.name} denies station-scoped whole-program contact reads ` +
      JSON.stringify(scope), async () => {
      const grant = guestDeskGrant("desk-1", "guestRelations");
      grant.duties = [{duty: "guestRelations", ...scope,
        expiresAtMillis: now.toMillis() + 60_000}];
      const db = new FakeFirestore({...seed(),
        "programStaffGrants/program-1__desk-1": grant});
      await assert.rejects(read(request({programId: "program-1"}, "desk-1"),
        deps(db)), /Program-wide guest relations/);
    });
  }

  test(`${read.name} denies organizer-issued legacy contact access`,
    async () => {
      const fixture = seed();
      fixture["organizerPrograms/program-1"].createdBy = "program-creator";
      fixture["programStaffGrants/program-1__desk-1"] =
        guestDeskGrant("desk-1", "guestRelations");
      const db = new FakeFirestore(fixture);
      await assert.rejects(read(request({programId: "program-1"}, "desk-1"),
        deps(db)), /program owner must approve/);
    });
}

test("guestRelations staff read households while greeters stay locked out",
  async () => {
    const db = new FakeFirestore({...seed(),
      "programStaffGrants/program-1__desk-1": guestDeskGrant(
        "desk-1", "guestRelations"),
      "programStaffGrants/program-1__greeter-1": guestDeskGrant(
        "greeter-1", "airportGreeter"),
    });
    const households = await listProgramHouseholdsHandler(request({
      programId: "program-1",
    }, "desk-1"), deps(db));
    assert.equal(households.households.length, 2);
    await assert.rejects(listProgramHouseholdsHandler(request({
      programId: "program-1",
    }, "greeter-1"), deps(db)), /guestRelations/);
  });

test("missing previous households cannot be silently replaced by guest edits",
  async () => {
    const db = new FakeFirestore(seed());
    db.updateDoc("programGuests/guest-1", {householdId: "missing"});
    const before = new Map(db.docs);
    await assert.rejects(guestEdit(db, {householdId: "second"}),
      /This household isn’t in this program any more/u);
    assert.deepEqual(db.docs, before);
  });

test("invalid household membership fails before loading an unbounded roster",
  async () => {
    const db = new FakeFirestore(seed());
    db.updateDoc("programHouseholds/first", {
      memberGuestIds: Array.from({length: 51}, (_, i) => `guest-${i}`),
    });
    await assert.rejects(householdEdit(db), /guest list has a mistake/u);
    assert.equal(db.transactionCommits, 0);
  });

for (const create of [false, true]) {
  for (const deadline of ["grant", "duty"]) {
    test(`household ${create ? "create" : "update"} rejects ${deadline} expiry`,
      async () => {
        const boundary = now.toMillis() + 60_000;
        const run = async (finalMillis: number, reject: boolean) => {
          const data = seed();
          const grant = guestDeskGrant("coordinator-1", "programCoordinator");
          grant.expiresAt = admin.firestore.Timestamp.fromMillis(
            deadline === "grant" ? boundary : boundary + 60_000);
          grant.duties = [{duty: "programCoordinator", pickupPointIds: [],
            hotelIds: [], expiresAtMillis: deadline === "duty" ?
              boundary : boundary + 60_000}];
          if (deadline === "grant") {
            // The duty outlives neither the admitted grant nor its authority.
            (grant.duties as Array<{expiresAtMillis: number}>)[0]
              .expiresAtMillis = boundary;
          }
          const db = new FakeFirestore({...data,
            "programStaffGrants/program-1__coordinator-1": grant});
          const before = new Map(db.docs);
          let clockMillis = now.toMillis();
          let advancedOnRead = false;
          const readDoc = db.getDoc.bind(db);
          db.getDoc = (path) => {
            const document = readDoc(path);
            if (create ? path === "programHouseholds/second" :
              path.startsWith("workspaceFieldAssertions/")) {
              clockMillis = finalMillis;
              advancedOnRead = true;
            }
            return document;
          };
          const mutation = upsertProgramHouseholdHandler(request({
            programId: "program-1", label: "Updated family",
            primaryContactName: "Changed contact", memberGuestIds: ["guest-2"],
            ...(create ? {} : {householdId: "first", expectedRevision: 1}),
          }, "coordinator-1"), deps(db, {now: () =>
            admin.firestore.Timestamp.fromMillis(clockMillis)}));
          if (reject) {
            await assert.rejects(mutation, {code: "permission-denied"});
            assert.equal(db.transactionCommits, 0);
            assert.deepEqual(db.docs, before);
          } else {
            await mutation;
            assert.equal(db.transactionCommits, 1);
          }
          assert.equal(advancedOnRead, true);
        };
        await run(boundary - 1, false);
        await run(boundary, true);
      });
  }
}
