import assert from "node:assert/strict";
import test from "node:test";
import {CATCH_ENDPOINT_STOPS} from
  "../../../domain/messaging/catchMessaging/whatsappEndpointStops";
import {catchEndpointHash, catchStopId} from
  "../../../domain/messaging/catchMessaging/whatsappReply";
import {runCallable} from "../../../platform/callables/callable";
import {FakeFirestore} from "../../../platform/testing/fakeFirestore";
import {adminDeps, mark, ownerRequest, testPhone} from
  "../testRecords/testRecordsFixture";
import {adminListStoppedDraftsSpec} from "./adminListStoppedDrafts";

const number = {wabaId: "1", phoneNumberId: "2"};
const phones = new Map([["told", "+919000000001"], ["old", "+919000000002"],
  ["stopped", "+919000000003"], ["tester", testPhone]]);
const notice = {page: "/run-clubs/", helpNotice: "try-it-help-v1"};

const draft = (uid: string, expiresAt: string | null,
  extra: Record<string, unknown> = {}) => [`tryItWorkspaces/${uid}`, {
    uid, organizerId: `org-${uid}`, state: expiresAt ? "active" : "kept",
    keptReason: null, createdAt: "2026-12-20T10:00:00.000Z",
    lastCommandAt: "2026-12-21T10:00:00.000Z", expiresAt, ...extra}] as const;
const organizer = (uid: string) => [`organizers/org-${uid}`, {
  name: "Sunrise Social Club", ownerUserId: uid,
  locationMarketId: "in-mh-mumbai",
  publicPage: {publishStatus: "draft"}}] as const;

function list(seed: Iterable<readonly [string, Record<string, unknown>]>,
  data: Record<string, unknown> = {}) {
  const db = new FakeFirestore(Object.fromEntries(seed));
  return runCallable(adminListStoppedDraftsSpec({
    ...adminDeps(db, {[testPhone]: "tester"}),
    phonesByUid: async (uids) => new Map(uids.flatMap((uid) =>
      phones.has(uid) ? [[uid, phones.get(uid)!] as [string, string]] : [])),
    whatsappNumber: () => number}), ownerRequest(data));
}

test("lists unclaimed drafts, soonest deleted first, with their last step",
  async () => {
    const result = await list([
      draft("told", "2027-01-20T10:00:00.000Z", {source: notice,
        commandIds: ["workspace.ensure", "guests.import-list",
          "event.import-from-link"]}),
      draft("old", "2027-01-02T09:00:00.000Z", {tryItFormIds: ["f1"]}),
      draft("claimed", null, {keptReason: "owner_kept"}),
      draft("here", null, {keptReason: "existing_organizer"}),
      ...["told", "old", "claimed", "here"].map(organizer),
    ]);
    assert.deepEqual(result.rows.map((row) => [row.organizerId, row.tool,
      row.tools, row.daysLeft, row.contact, row.phone]), [
      ["org-old", "form", ["form"], 1, "notTold", null],
      ["org-told", "event", ["guests", "event"], 20, "mayMessage",
        "+919000000001"]]);
    assert.equal(result.rows[1].cityLabel, "Mumbai");
    assert.equal(result.rows[1].page, "/run-clubs/");
    assert.deepEqual(result.totals, {unclaimed: 2, mayMessage: 1, claimed: 1,
      test: 0});
  });

test("a number that said STOP, and one we can't find, are never given",
  async () => {
    const stopId = catchStopId(number, catchEndpointHash("+919000000003"));
    const result = await list([
      draft("stopped", "2027-01-10T10:00:00.000Z", {source: notice}),
      draft("gone", "2027-01-11T10:00:00.000Z", {source: notice}),
      [`${CATCH_ENDPOINT_STOPS}/${stopId}`, {stopId}]]);
    assert.deepEqual(result.rows.map((row) => [row.contact, row.phone]),
      [["optedOut", null], ["noNumber", null]]);
  });

test("a draft opened in the Host app reads as claimed, on request",
  async () => {
    const seed = [draft("told", "2027-01-20T10:00:00.000Z"),
      organizer("told"),
      ["users/told/pushInstallations/1", {appRole: "host"}] as const];
    assert.equal((await list(seed)).rows.length, 0);
    const [row] = (await list(seed, {includeClaimed: true})).rows;
    assert.equal(row.claimed, true);
  });

test("drafts from a test phone stay out unless asked for", async () => {
  const seed = [draft("tester", "2027-01-20T10:00:00.000Z"),
    organizer("tester"), mark("phone", testPhone)];
  const result = await list(seed);
  assert.equal(result.rows.length, 0);
  assert.equal(result.totals.test, 1);
  assert.equal((await list(seed, {includeTest: true})).rows.length, 1);
});
