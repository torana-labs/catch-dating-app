import {seedDoc} from
  "../../platform/testing/storedRecord";
import {getEmulatorFirestore} from "../../platform/testing/emulatorFirestore";
import assert from "node:assert/strict";
import {createRequire} from "node:module";
import {readFileSync} from "node:fs";
import {resolve} from "node:path";
import {randomUUID} from "node:crypto";
import test from "node:test";
import {deleteApp, initializeApp} from "firebase-admin/app";
import {syncOrganizerHostProfile} from "./syncPublicProfile";
import {addOrganizerManagerHandler, removeOrganizerManagerHandler,
  setOrganizerHostPermissionsHandler, transferOrganizerOwnershipHandler} from "../organizers/manageOrganizerTeam";
import {updateManagerEventSetupDefaults} from
  "../formats/eventSetupDefaults/service";
import {eventSetupDefaultsDependencies} from
  "../formats/eventSetupDefaults/dependencies";
import {isOrganizerManager} from "../../platform/access/organizerHosts";

// Load the browser rules client at runtime, as the existing CJS rules tests do;
// its Temporal types exceed the Functions ES2022 compilation target.
const requireTestClient = createRequire(__filename);
const {assertFails, assertSucceeds, initializeTestEnvironment} =
  requireTestClient("@firebase/rules-unit-testing");
const {doc, getDoc} = requireTestClient("firebase/firestore");

const emulator = process.env.FIRESTORE_EMULATOR_HOST;

function deferred() {
  let resolve!: () => void;
  const promise = new Promise<void>((done) => {
    resolve = done;
  });
  return {promise, resolve};
}

/** Pause sync's team query after capturing the real emulator snapshot. */
function delayedDiscovery(db: FirebaseFirestore.Firestore) {
  const captured = deferred();
  const release = deferred();
  const syncDb = {
    collection: (name: string) => {
      assert.equal(name, "organizers");
      return {
        where: (field: string, op: FirebaseFirestore.WhereFilterOp,
          value: unknown) => ({get: async () => {
          const snapshot = await db.collection(name).where(field, op, value)
            .get();
          if (field === "hostUserIds") {
            captured.resolve();
            await release.promise;
          }
          return snapshot;
        }}),
      };
    },
    batch: () => db.batch(),
    runTransaction: db.runTransaction.bind(db),
  } as unknown as FirebaseFirestore.Firestore;
  return {syncDb, captured: captured.promise, release: release.resolve};
}

test("removal and transfer fence stale sync and callable/rules access",
  {skip: !emulator, timeout: 60000}, async () => {
    assert.match(emulator!, /^(127\.0\.0\.1|localhost):[0-9]+$/u);
    const projectId = "demo-catch-profile-authority";
    const suffix = randomUUID();
    const organizerId = `org-${suffix}`;
    const owner = `owner-${suffix}`;
    const manager = `manager-${suffix}`;
    const app = initializeApp({projectId}, suffix);
    const db = getEmulatorFirestore(app);
    const [host, port] = emulator!.split(":");
    const env = await initializeTestEnvironment({projectId, firestore: {
      host, port: Number(port),
      rules: readFileSync(
        resolve(__dirname, "../../../../firestore.rules"), "utf8"),
    }});
    const organizerRef = db.collection("organizers").doc(organizerId);
    const teamRef = (uid: string) => db.collection("organizerTeamMemberships")
      .doc(`${organizerId}_${uid}`);
    const venueRef = db.collection("organizerEventVenues").doc(organizerId);
    const profileRef = (uid: string) => db.collection("hostProfiles").doc(uid);
    const deps = {firestore: () => db, checkRateLimit: async () => undefined};
    const request = (uid: string, target: string) => ({auth: {uid},
      data: {organizerId, uid: target}} as never);
    // Saving setup defaults checks the manager before the revision, so with a
    // stale revision a manager is told to reload and nothing is written.
    const canManage = async (uid: string) => {
      const error = await updateManagerEventSetupDefaults({
        actorUid: uid, deps: eventSetupDefaultsDependencies(db),
        command: {organizerId, requestId: "authority-probe",
          expectedRevision: 999, reviewedDefaultsHash: "0".repeat(64),
          changes: {offerValidityMinutes: {mode: "set", value: 30}}}})
        .then(() => null, (reason: {code?: string}) => reason);
      if (error?.code === "aborted") return true;
      assert.equal(error?.code, "permission-denied");
      return false;
    };
    const directRead = (uid: string) => getDoc(doc(
      env.authenticatedContext(uid).firestore(), venueRef.path));
    const seed = async () => {
      await seedDoc(organizerRef, {ownerUserId: owner, hostUserId: owner,
        hostUserIds: [owner, manager], status: "active", archived: false,
        hostName: "Owner", hostAvatarUrl: null, hostProfiles: [
          {uid: owner, displayName: "Owner", avatarUrl: null, role: "owner"},
          {uid: manager, displayName: "Manager", avatarUrl: null, role: "host"},
        ]});
      // The organiser's access documents, which every command writes with
      // the manager fields and the rules read (#2474 step 3).
      for (const [uid, role] of [[owner, "owner"], [manager, "manager"]]) {
        await seedDoc(db.collection("accessGrants")
          .doc(`organizer__${organizerId}__${uid}`), {scopeType: "organizer", scopeId: organizerId, uid,
          organizerId, role, status: "active", activeFromMillis: 0,
          expiresAtMillis: null, reach: {}, assignments: [],
          grantedBy: null, revision: 0, updatedAt: new Date(), version: 1});
      }
      await seedDoc(teamRef(manager), {organizerId, uid: manager,
        status: "active", role: "manager"});
      await seedDoc(teamRef(owner), {organizerId, uid: owner,
        status: "active", role: "owner"});
      await seedDoc(profileRef(manager), {displayName: "Manager", avatarUrl: null});
      await seedDoc(profileRef(owner), {displayName: "Owner", avatarUrl: null});
      await seedDoc(venueRef, {organizerId});
    };
    const runDelayed = async (uid: string, mutate: () => Promise<unknown>) => {
      const gate = delayedDiscovery(db);
      const syncing = syncOrganizerHostProfile(uid,
        {hostName: "Updated", hostAvatarUrl: null},
        {firestore: () => gate.syncDb});
      await gate.captured;
      try {
        await mutate();
      } finally {
        gate.release();
        await syncing;
      }
    };
    try {
      for (const syncingUid of [manager, owner]) {
        await seed();
        assert.equal(await canManage(manager), true);
        await assertSucceeds(directRead(manager));
        await runDelayed(syncingUid, () => removeOrganizerManagerHandler(
          request(owner, manager), deps));
        const organizer = (await organizerRef.get()).data()!;
        assert.equal((await teamRef(manager).get()).data()?.status, "removed");
        assert.deepEqual(organizer.hostUserIds, [owner]);
        await assertFails(directRead(manager));
        assert.equal(await canManage(manager), false);
        assert.equal(isOrganizerManager(organizer as never, manager), false);
        assert.equal(isOrganizerManager(organizer as never, manager), false);
        const profileIds = organizer.hostProfiles
          .map((p: {uid: string}) => p.uid);
        assert.deepEqual(profileIds, [owner]);
        assert.equal(await canManage(owner), true);
        await assertSucceeds(directRead(owner));

        // Even a pre-existing stale projection must grant no callable access.
        await organizerRef.update({hostProfiles: [...organizer.hostProfiles,
          {uid: manager, displayName: "Stale", avatarUrl: null,
            role: "host"}]});
        assert.equal(await canManage(manager), false);
        await assertFails(directRead(manager));
        await assert.rejects(transferOrganizerOwnershipHandler(
          request(owner, manager), deps), {code: "failed-precondition"});
        // A deliberate team add still restores the seat through its writer.
        await addOrganizerManagerHandler(request(owner, manager), deps);
        assert.equal((await teamRef(manager).get()).data()?.status, "active");
        // They come back with nothing on until the owner turns it on.
        assert.equal(await canManage(manager), false);
        await setOrganizerHostPermissionsHandler({auth: {uid: owner},
          data: {organizerId, uid: manager, permissions: ["events"],
            agentPermissions: null}} as never, deps);
        assert.equal(await canManage(manager), true);
        await assertSucceeds(directRead(manager));
      }
      await seed();
      await runDelayed(owner, () => transferOrganizerOwnershipHandler(
        request(owner, manager), deps));
      const transferred = (await organizerRef.get()).data()!;
      assert.equal(transferred.hostName, "Manager");
      const roles = transferred.hostProfiles
        .map((p: {uid: string; role: string}) => [p.uid, p.role]);
      assert.deepEqual(roles, [[manager, "owner"], [owner, "host"]]);
      assert.equal((await teamRef(manager).get()).data()?.role, "owner");
      assert.equal((await teamRef(owner).get()).data()?.role, "manager");
      await runDelayed(owner, () => removeOrganizerManagerHandler(
        request(manager, owner), deps));
      assert.equal(await canManage(owner), false);
      await assertFails(directRead(owner));
      assert.equal(await canManage(manager), true);
      await assertSucceeds(directRead(manager));
    } finally {
      await Promise.all([
        organizerRef, teamRef(owner), teamRef(manager), venueRef,
        profileRef(owner), profileRef(manager)].map((ref) => ref.delete()));
      await env.cleanup();
      await deleteApp(app);
    }
  });
