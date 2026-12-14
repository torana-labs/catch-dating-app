import assert from "node:assert/strict";
import test from "node:test";

import {
  applyReviewedSweeps,
  hardcodedReadLimits,
  loadTypeScript,
  unboundedCollectionReads,
  unboundedFunctionsReads,
  validateFunctionsReadLimits,
  validateReadLimits,
} from "./check_firestore_read_limits.mjs";

const ts = loadTypeScript();
const tsPath = "functions/src/example/example.ts";
const functionsReads = (source) =>
  unboundedFunctionsReads(source, tsPath, ts);

test("known-bad numeric repository limit is detected", () => {
  const findings = hardcodedReadLimits(
    "Future<void> load() async { query.limit(50); }",
    "lib/example/data/example_repository.dart"
  );
  assert.equal(findings.length, 1);
  assert.equal(findings[0].value, 50);
  assert.equal(findings[0].line, 1);
});

test("known-bad numeric limit default is detected", () => {
  const findings = validateReadLimits([
    {
      path: "lib/example/data/example_repository.dart",
      contents: "void load({int limit = 20}) {}",
    },
  ]);
  assert.equal(findings.length, 1);
  assert.equal(findings[0].value, 20);
});

test("ReadLimitPolicy references pass", () => {
  const findings = hardcodedReadLimits(
    "query.limit(ReadLimitPolicy.historyPage); " +
      "void load({int limit = ReadLimitPolicy.historyPage}) {}"
  );
  assert.deepEqual(findings, []);
});

test("unbounded collection reads are detected", () => {
  const findings = unboundedCollectionReads(`
    () => collection
      .where('uid', isEqualTo: uid)
      .snapshots()
  `);
  assert.equal(findings.length, 1);
  assert.equal(findings[0].kind, "unbounded");
});

test("bounded, point, and reviewed-exception reads pass", () => {
  const findings = unboundedCollectionReads(`
    () => collection.where('uid', isEqualTo: uid)
      .limit(ReadLimitPolicy.historyPage)
      .snapshots()
    () => collection.doc(uid).snapshots()
    // firestore-read-exception: READ-EXCEPTION-BOUNDED-SET
    () => collection.where('uid', isEqualTo: uid).get()
  `);
  assert.deepEqual(findings, []);
});

test("known-bad Functions query and collection reads are detected", () => {
  const findings = functionsReads(`
    export async function sweepBookings(db, eventId) {
      const rows = await db.collection("eventBookings")
        .where("eventId", "==", eventId)
        .get();
      const all = await db.collection("organizers").get();
      return [rows, all];
    }
  `);
  assert.deepEqual(findings.map((finding) => [
    finding.line, finding.function, finding.collection, finding.filters,
  ]), [
    [3, "sweepBookings", "eventBookings", ["eventId =="]],
    [6, "sweepBookings", "organizers", []],
  ]);
});

test("known-bad transaction, variable and subcollection reads are detected",
  () => {
    const findings = functionsReads(`
      class Ledger {
        async settle(db, tx, uid) {
          const query = db.collection("eventBookings").where("uid", "==", uid);
          const held = await tx.get(query);
          const items = await db.collection("users").doc(uid)
            .collection("items").get();
          return [held, items];
        }
      }
      const narrow = (query, uid) => query.where("uid", "==", uid).get();
    `);
    assert.deepEqual(findings.map((finding) => [
      finding.function, finding.collection, finding.expression,
    ]), [
      ["Ledger.settle", "eventBookings", ".get(query)"],
      ["Ledger.settle", "items", ".get()"],
      ["narrow", "query", ".get()"],
    ]);
  });

test("bounded, point, aggregate and non-Firestore Functions reads pass",
  () => {
    const findings = functionsReads(`
      export async function load(db, tx, cache, eventId, uid) {
        await db.collection("eventBookings").where("eventId", "==", eventId)
          .orderBy("createdAt").limit(50).get();
        await db.collection("users").doc(uid).get();
        await tx.get(db.collection("users").doc(uid));
        const ref = db.collection("events").doc(eventId);
        await tx.get(ref);
        await ref.get();
        await db.collection("eventBookings").where("eventId", "==", eventId)
          .count().get();
        cache.get(eventId);
        cache.get();
        let page = db.collection("events").orderBy("startTime").limit(100);
        let snap = await page.get();
        page = page.startAfter(snap.docs.at(-1));
        snap = await page.get();
      }
    `);
    assert.deepEqual(findings, []);
  });

test("a query variable resolves within its own function", () => {
  const findings = functionsReads(`
    async function bounded(db) {
      const query = db.collection("events").limit(10);
      return query.get();
    }
    async function unbounded(db) {
      const query = db.collection("events");
      return query.get();
    }
  `);
  assert.deepEqual(findings.map((finding) => finding.function),
    ["unbounded"]);
});

test("reviewed sweeps allow listed reads up to their count", () => {
  const findings = functionsReads(`
    async function eraseAccount(db, uid) {
      await db.collection("blocks").where("blockerUserId", "==", uid).get();
      await db.collection("blocks").where("blockedUserId", "==", uid).get();
    }
  `);
  const site = {path: tsPath, function: "eraseAccount", collection: "blocks",
    reason: "Account deletion must find every block of the account."};
  assert.deepEqual(applyReviewedSweeps(findings, {sites: [{...site,
    count: 2}]}), {unlisted: [], errors: []});
  const {unlisted, errors} = applyReviewedSweeps(findings, {sites: [site]});
  assert.deepEqual(errors, []);
  assert.equal(unlisted.length, 1, "a second read needs the count raised");
  assert.equal(unlisted[0].line, 4);
});

test("reviewed sweeps only shrink and need a reason", () => {
  const {unlisted, errors} = applyReviewedSweeps([], {sites: [
    {path: tsPath, function: "gone", collection: "events", reason: "Old."},
    {path: tsPath, function: "noReason", collection: "events"},
    {path: tsPath, function: "noReason", collection: "events",
      reason: "Twice."},
    {path: tsPath, function: "zero", collection: "events", count: 0,
      reason: "Zero."},
  ]});
  assert.deepEqual(unlisted, []);
  assert.equal(errors.length, 5, errors.join("\n"));
  assert.match(errors.join("\n"), /sites\[0\]: allows 1 read\(s\) of events .* finds 0; lower its count or remove it/u);
  assert.match(errors.join("\n"), /sites\[1\]: reason must be a non-empty string/u);
  assert.match(errors.join("\n"), /sites\[2\]: duplicates another entry/u);
  assert.match(errors.join("\n"), /sites\[3\]: count must be a positive integer/u);
});

test("validateFunctionsReadLimits reports unlisted reads across sources",
  () => {
    const {unlisted, errors} = validateFunctionsReadLimits([
      {path: "functions/src/a.ts",
        contents: "export const f = (db) => db.collection(\"a\").get();"},
      {path: "functions/src/b.ts",
        contents: "export const g = (db) => db.collection(\"b\").limit(1).get();"},
    ], {sites: []}, ts);
    assert.deepEqual(errors, []);
    assert.deepEqual(unlisted.map((finding) =>
      [finding.path, finding.function, finding.collection]),
    [["functions/src/a.ts", "f", "a"]]);
  });
