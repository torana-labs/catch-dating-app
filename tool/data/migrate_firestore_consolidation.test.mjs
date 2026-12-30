import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import {MIGRATIONS, migrationsByName} from "./lib/firestore_consolidation_migrations.mjs";
import {createFunctionsRequire} from "../lib/repo_paths.mjs";
import {applyMigrationPlan, planMigration, writePlanBackup} from "./lib/copy_forward.mjs";

/** A finished migration, kept as the example the copy engine is tested with. */
const scheduleLocks = {
  name: "schedule-locks",
  steps: [
    {
      source: "organizerScheduleLocks",
      target: "scheduleLocks",
      targetId: (id) => `organizer_${id}`,
      transform: (data) => ({...data, ownerType: "organizer"}),
    },
    {
      source: "userEventScheduleLocks",
      target: "scheduleLocks",
      targetId: (id) => `user_${id}`,
      transform: (data) => ({...data, ownerType: "user"}),
    },
  ],
};

test("schedule-locks copies both lock collections with prefixed ids", async () => {
  const db = fakeDb({
    "organizerScheduleLocks/club-1_100": {ownerType: "club", ownerId: "club-1", slot: 100,
      eventId: "e1", organizerId: "club-1", startTimeMillis: 1, endTimeMillis: 2},
    "userEventScheduleLocks/runner-1_100": {ownerType: "user", ownerId: "runner-1", slot: 100,
      eventId: "e1", organizerId: "club-1", uid: "runner-1", startTimeMillis: 1, endTimeMillis: 2},
  });
  const plan = await planMigration(db, scheduleLocks);
  assert.deepEqual(plan.totals, {scanned: 2, toCreate: 2, alreadyCopied: 0, conflicts: 0, skipped: 0});
  await applyMigrationPlan(db, plan);
  assert.equal(db.data["scheduleLocks/organizer_club-1_100"].ownerType, "organizer");
  assert.equal(db.data["scheduleLocks/user_runner-1_100"].uid, "runner-1");
  // Sources are untouched.
  assert.equal(db.data["organizerScheduleLocks/club-1_100"].ownerType, "club");
  assert.ok(db.data["userEventScheduleLocks/runner-1_100"]);
});

test("a second run is a no-op and never overwrites", async () => {
  const db = fakeDb({
    "userEventScheduleLocks/runner-1_100": {ownerType: "user", ownerId: "runner-1", slot: 100,
      eventId: "e1", organizerId: "club-1", uid: "runner-1", startTimeMillis: 1, endTimeMillis: 2},
  });
  await applyMigrationPlan(db, await planMigration(db, scheduleLocks));
  const again = await planMigration(db, scheduleLocks);
  assert.deepEqual(again.totals, {scanned: 1, toCreate: 0, alreadyCopied: 1, conflicts: 0, skipped: 0});
  assert.deepEqual(await applyMigrationPlan(db, again), {migration: "schedule-locks", created: 0});
});

test("a differing existing target is a conflict and blocks apply", async () => {
  const db = fakeDb({
    "userEventScheduleLocks/runner-1_100": {ownerType: "user", eventId: "e1", uid: "runner-1"},
    "scheduleLocks/user_runner-1_100": {ownerType: "user", eventId: "e2", uid: "runner-1"},
  });
  const plan = await planMigration(db, scheduleLocks);
  assert.equal(plan.totals.conflicts, 1);
  await assert.rejects(applyMigrationPlan(db, plan), /already exist with different data/);
  assert.equal(db.data["scheduleLocks/user_runner-1_100"].eventId, "e2");
});

test("the backup file records every planned write before apply", async () => {
  const db = fakeDb({
    "organizerScheduleLocks/club-1_100": {ownerType: "club", eventId: "e1"},
  });
  const plan = await planMigration(db, scheduleLocks);
  const file = path.join(fs.mkdtempSync(path.join(os.tmpdir(), "copy-forward-")), "plan.json");
  writePlanBackup(file, [plan]);
  const saved = JSON.parse(fs.readFileSync(file, "utf8"));
  assert.equal(saved.plans[0].steps[0].toCreate[0].targetPath, "scheduleLocks/organizer_club-1_100");
});

test("guest-event-cards only fills what is missing and never replaces", async () => {
  const migration = MIGRATIONS.find((entry) => entry.name === "guest-event-cards");
  const db = fakeDb({
    "eventBookings/e1_a": {eventId: "e1", uid: "a", status: "waitlisted"},
    "guestEventStatuses/e2_b": {eventId: "e2", uid: "b",
      participationStatus: "signedUp", eventCard: {eventId: "e2"}},
    "savedEvents/c_e3": {uid: "c", eventId: "e3", eventCard: {eventId: "e3"}},
    "savedEvents/c_e4": {uid: "c", eventId: "e4"},
  });
  const [create, statusFill, savedFill] = migration.steps;
  // A waitlisted booking now creates its row, from the booking itself.
  assert.equal(await create.targetId("e1_a",
    db.data["eventBookings/e1_a"], db), "e1_a");
  // Complete rows and edges, and edges whose event is gone, are left alone
  // without reading anything else.
  assert.equal(await statusFill.fill(db.data["guestEventStatuses/e2_b"],
    "e2_b", db), null);
  assert.equal(await savedFill.fill(db.data["savedEvents/c_e3"], "c_e3", db),
    null);
  assert.equal(await savedFill.fill(db.data["savedEvents/c_e4"], "c_e4", db),
    null);
});

test("unknown migration names are rejected", () => {
  assert.throws(() => migrationsByName(["nope"]), /Unknown migration "nope"/);
  assert.equal(migrationsByName(["all"]).length, MIGRATIONS.length);
});

function clone(value) {
  if (value === null || typeof value !== "object") return value;
  if (typeof value.toMillis === "function") return value;
  if (Array.isArray(value)) return value.map(clone);
  return Object.fromEntries(Object.entries(value).map(([key, item]) => [key, clone(item)]));
}

function fakeDb(seed) {
  const data = clone(seed);
  const db = {
    data,
    collection: (name) => collection(name),
    collectionGroup: (name) => collectionGroup(name),
    doc: (docPath) => docRef(docPath),
    // Read-only transactions, as migration transforms use them.
    runTransaction: (body) => body({get: (ref) => ref.get()}),
    batch() {
      const ops = [];
      return {
        create: (ref, value) => ops.push(["create", ref.path, value]),
        update: (ref, value) => ops.push(["update", ref.path, value]),
        async commit() {
          for (const [kind, docPath] of ops) {
            if (kind === "create" && data[docPath] !== undefined) {
              throw new Error(`ALREADY_EXISTS ${docPath}`);
            }
            if (kind === "update" && data[docPath] === undefined) throw new Error(`NOT_FOUND ${docPath}`);
          }
          for (const [kind, docPath, value] of ops) {
            const {FieldValue} = createFunctionsRequire()("firebase-admin").firestore;
            const removed = Object.keys(value).filter((field) =>
              value[field] instanceof FieldValue && value[field].isEqual(FieldValue.delete()));
            const kept = Object.fromEntries(Object.entries(value)
              .filter(([field]) => !removed.includes(field)));
            data[docPath] = kind === "create" ? clone(value) :
              {...data[docPath], ...clone(kept)};
            for (const field of removed) delete data[docPath][field];
          }
        },
      };
    },
  };
  function docRef(docPath) {
    const segments = docPath.split("/");
    const collectionOf = (end) => end < 1 ? null : {
      id: segments[end - 1],
      parent: end < 2 ? null : {id: segments[end - 2], parent: collectionOf(end - 2)},
    };
    return {
      path: docPath,
      id: segments.at(-1),
      parent: collectionOf(segments.length - 1),
      async get() {
        const value = data[docPath];
        return {exists: value !== undefined, data: () => clone(value)};
      },
    };
  }
  function collectionGroup(name) {
    const query = (after) => ({
      orderBy: () => query(after),
      limit: () => query(after),
      startAfter: (doc) => query(doc.ref.path),
      async get() {
        const docs = Object.keys(data)
          .filter((key) => key.split("/").length % 2 === 0 && key.split("/").at(-2) === name)
          .sort()
          .filter((key) => after === undefined || key > after)
          .map((key) => ({id: key.split("/").at(-1), ref: docRef(key), data: () => clone(data[key])}));
        return {docs, empty: docs.length === 0};
      },
    });
    return query(undefined);
  }
  function collection(name) {
    const query = (after, limit, filters = []) => ({
      orderBy: () => query(after, limit, filters),
      limit: (value) => query(after, value, filters),
      startAfter: (doc) => query(doc.id, limit, filters),
      where: (field, op, value) => {
        assert.ok(["==", "in", "array-contains"].includes(op), op);
        return query(after, limit, [...filters, [field, value, op]]);
      },
      async get() {
        const docs = Object.keys(data)
          .filter((key) => key.startsWith(`${name}/`) && key.split("/").length === 2)
          .sort()
          .map((key) => ({id: key.split("/")[1], ref: docRef(key), data: () => clone(data[key])}))
          .filter((doc) => after === undefined || doc.id > after)
          .filter((doc) => filters.every(([field, value, op]) => {
            const actual = field.split(".").reduce((item, key) => item?.[key], doc.data());
            return op === "array-contains" ? Array.isArray(actual) && actual.includes(value) :
              op === "in" ? value.includes(actual) : actual === value;
          }))
          .slice(0, limit ?? Infinity);
        return {docs, empty: docs.length === 0};
      },
    });
    return {...query(undefined, undefined), doc: (id) => docRef(`${name}/${id}`)};
  }
  return db;
}
