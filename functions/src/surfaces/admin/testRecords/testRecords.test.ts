import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {runCallable} from "../../../platform/callables/callable";
import {loadTestRecords, testRecordId} from
  "../../../platform/records/testRecords";
import {FakeFirestore} from "../../../platform/testing/fakeFirestore";
import {contractValidator} from
  "../../../platform/testing/contractTestValidators";
import {adminListEventDirectoryHandler} from "../eventDirectory";
import {adminListInboxItemsHandler} from "../inbox/callables";
import {adminListOrganizerDirectoryHandler} from "../organizerDirectory";
import {
  adminListTestRecordsSpec, adminMarkTestRecordSpec, readsLikeTest,
} from "./callables";
import {adminDeps, mark, now, ownerRequest, testPhone} from
  "./testRecordsFixture";

const validMark = contractValidator("TestRecordDocument");
const organizer = (name: string, extra: Record<string, unknown> = {}) =>
  ({name, status: "active", createdAt: Timestamp.fromDate(now), ...extra});
const item = (itemId: string, title: string,
  extra: Record<string, unknown> = {}) => ({itemId, type: "enquiry",
  sourceKind: "salesInboundIntent", sourceId: itemId.slice(8),
  sourcePath: `salesInboundIntents/${itemId.slice(8)}`, title, subtitle: null,
  cameFrom: null, nominatorUid: null, city: "indore",
  state: {code: "new", label: "New", tone: "neutral"}, status: "waiting",
  waitingSince: "2026-12-01T00:00:00.000Z", doneAt: null, assigneeUid: null,
  snoozedUntil: null, recommendation: null, ...extra});

test("test is a whole word, not a part of a name", () => {
  for (const name of ["Payments TEST fixture", "Synthetic QA — Do Not Contact",
    "cat-prod-test-2026", "Test draft, safe to delete", "test1"]) {
    assert.equal(readsLikeTest(name), true, name);
  }
  for (const name of ["Testament Readers", "Driftwood Bay Runners",
    "Contest Night", "Qadir Supper Club", null]) {
    assert.equal(readsLikeTest(name), false, String(name));
  }
});

test("a marked phone covers the organizers its account owns", async () => {
  const db = new FakeFirestore(Object.fromEntries([
    mark("phone", testPhone), mark("organizer", "org-marked"),
    ["organizers/org-owned", organizer("Sunrise Social Club",
      {ownerUserId: "tester"})],
    ["organizers/org-real", organizer("Driftwood Bay Runners",
      {ownerUserId: "someone"})]]));
  const tests = await loadTestRecords(db as never,
    adminDeps(db, {[testPhone]: "tester"}).accountsByPhone);
  assert.deepEqual([...tests.organizerIds].sort(), ["org-marked",
    "org-owned"]);
  assert.deepEqual([...tests.uids], ["tester"]);
});

test("nothing marked costs one read and never looks up an account",
  async () => {
    const tests = await loadTestRecords(new FakeFirestore() as never,
      async () => assert.fail("looked up an account"));
    assert.equal(tests.organizerIds.size, 0);
  });

test("the dry run suggests, changes nothing, and drops what is marked",
  async () => {
    const seed = Object.fromEntries([
      ["organizers/org-named", organizer("Payments TEST fixture")],
      ["organizers/org-events", organizer("Lantern Lane Social")],
      ["organizers/org-real", organizer("Driftwood Bay Runners")],
      ["organizers/org-gone", organizer("Test club", {status: "archived"})],
      ["events/e1", {name: "Test draft, safe to delete",
        organizerId: "org-events",
        startTime: Timestamp.fromMillis(now.getTime() + 1000)}],
      ["adminInboxItems/enquiry-a", item("enquiry-a", "Synthetic QA")],
      ["adminInboxItems/enquiry-b", item("enquiry-b", "Asha Rao")],
      ["adminInboxItems/enquiry-c", item("enquiry-c", "Neha Shah")],
      ["salesInboundIntents/b", {status: "needs_identity_review",
        fullName: "Asha Rao", email: "asha@example.com"}],
      ["salesInboundIntents/c", {status: "needs_identity_review",
        fullName: "Neha Shah", phone: testPhone}],
    ]);
    const db = new FakeFirestore(seed);
    const deps = adminDeps(db);
    const before = JSON.stringify(db.children("testRecords"));
    const list = () => runCallable(adminListTestRecordsSpec(deps),
      ownerRequest({}));
    const first = await list();
    assert.equal(JSON.stringify(db.children("testRecords")), before);
    assert.deepEqual(first.suggested.map(({value, reason}) =>
      [value, reason]).sort(), [["enquiry-a", "named_as_test"],
      ["enquiry-b", "test_address"], ["org-events", "test_event"],
      ["org-named", "named_as_test"]]);

    const change = (data: unknown) => runCallable(
      adminMarkTestRecordSpec(deps), ownerRequest(data));
    const marked = await change({kind: "organizer", value: "org-named",
      test: true});
    assert.deepEqual([marked.changed, marked.test], [true, true]);
    const stored = db.get(`testRecords/${marked.recordId}`);
    assert.equal(validMark(stored), true, JSON.stringify(validMark.errors));
    assert.equal(stored?.label, "Payments TEST fixture");
    assert.equal((await change({kind: "organizer", value: "org-named",
      test: true})).changed, false);
    const after = await list();
    assert.deepEqual(after.marked.map((row) => row.value), ["org-named"]);
    assert.equal(after.suggested.some((row) => row.value === "org-named"),
      false);
    // Taking the mark off removes it, and the organizer was never touched.
    await change({kind: "organizer", value: "org-named", test: false});
    assert.equal(db.get(`testRecords/${marked.recordId}`), undefined);
    assert.equal(db.get("organizers/org-named")?.status, "active");
  });

test("a mark needs a real record or a full phone number", async () => {
  const db = new FakeFirestore();
  const change = (data: unknown) => runCallable(
    adminMarkTestRecordSpec(adminDeps(db)), ownerRequest(data));
  await assert.rejects(change({kind: "organizer", value: "nobody",
    test: true}), {code: "not-found"});
  await assert.rejects(change({kind: "phone", value: "9000000099",
    test: true}), {code: "invalid-argument"});
  const phone = await change({kind: "phone", value: "+1 650-555-0100",
    test: true});
  assert.equal(phone.recordId, testRecordId("phone", "+16505550100"));
  const [[, log]] = db.children("adminAuditLogs");
  assert.equal(JSON.stringify(log).includes("6505550100"), false);
  await assert.rejects(runCallable(adminMarkTestRecordSpec(adminDeps(db)),
    {...ownerRequest({kind: "phone", value: testPhone, test: true}),
      auth: {uid: "ops", token: {support: true}}} as never),
  {code: "permission-denied"});
});

test("the inbox leaves tests out of its rows and every total", async () => {
  const db = new FakeFirestore(Object.fromEntries([
    mark("inboxItem", "enquiry-a"), mark("phone", testPhone),
    ["salesInboundIntents/c", {phone: testPhone}],
    ["adminInboxItems/enquiry-a", item("enquiry-a", "Synthetic QA",
      {waitingSince: "2026-10-01T00:00:00.000Z"})],
    ["adminInboxItems/enquiry-b", item("enquiry-b", "Asha Rao")],
    ["adminInboxItems/enquiry-c", item("enquiry-c", "Neha Shah")],
    ["adminInboxItems/enquiry-d", item("enquiry-d", "Kabir Rao",
      {waitingSince: "2026-12-02T00:00:00.000Z"})],
  ]));
  const list = (extra: Record<string, unknown>) => adminListInboxItemsHandler(
    ownerRequest({scope: "waiting", type: null, city: null, limit: 1,
      cursor: null, ...extra}),
    adminDeps(db));
  const first = await list({});
  assert.deepEqual(first.items.map((row) => row.itemId), ["enquiry-b"]);
  assert.equal(first.totals.scopes.waiting, 2);
  assert.equal(first.totals.types.all, 2);
  assert.equal(first.totals.types.enquiry, 2);
  assert.equal(first.oldestWaitingSince, "2026-12-01T00:00:00.000Z");
  const second = await list({cursor: first.nextCursor});
  assert.deepEqual(second.items.map((row) => row.itemId), ["enquiry-d"]);
  assert.equal(second.nextCursor, null);
  assert.equal((await list({includeTest: true, limit: 10})).items.length, 4);
});

test("the directories leave test organizers and their events out",
  async () => {
    const start = Timestamp.fromMillis(now.getTime() + 60_000);
    const event = (organizerId: string) => ({name: "Tempo 5k", organizerId,
      startTime: start, status: "active", publicationState: "private",
      bookedCount: 0});
    const db = new FakeFirestore(Object.fromEntries([
      mark("organizer", "org-test"),
      ["organizers/org-test", organizer("Payments TEST fixture")],
      ["organizers/org-real", organizer("Driftwood Bay Runners")],
      ["events/e1", event("org-test")], ["events/e2", event("org-real")],
    ]));
    const deps = {...adminDeps(db), staffNames: async () => new Map(),
      count: async (query: FirebaseFirestore.Query) =>
        (await query.count().get()).data().count};
    const organizers = (data: unknown) => adminListOrganizerDirectoryHandler(
      ownerRequest(data), deps);
    const events = (data: unknown) => adminListEventDirectoryHandler(
      ownerRequest(data), deps);
    assert.deepEqual((await organizers({})).rows.map((row) =>
      row.organizerId), ["org-real"]);
    assert.equal((await organizers({})).views.all, 1);
    assert.equal((await organizers({includeTest: true})).views.all, 2);
    const listed = await events({});
    assert.deepEqual(listed.rows.map((row) => row.eventId), ["e2"]);
    assert.equal(listed.views.upcoming, 1);
    assert.equal((await events({includeTest: true})).views.upcoming, 2);
  });
