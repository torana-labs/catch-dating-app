import assert from "node:assert/strict";
import test from "node:test";
import {FakeFirestore, type FakeData} from
  "../../platform/testing/fakeFirestore";
import {policySignals, qualificationPolicyHash} from "./qualificationPolicy";
import {executeSalesAction, executeSalesRead, type SalesServiceDeps} from
  "./service";
import type {SalesPrincipal} from "./types";

const employee: SalesPrincipal = {uid: "admin-1", roles: ["admin"]};
const rules = [{ruleId: "active", claimKey: "recurrence" as const,
  sourceTypes: ["public_web"], confidence: ["high"], minimumCount: 1,
  distinctSignalIds: false, distinctSourceRoots: false, maxAgeDays: 30,
  signalIds: ["event-seen"]}];
const holds = [{holdId: "watched", claimKey: "other", signalIds: ["watch-a"],
  confidence: ["high", "medium", "low"]}];
const identity = {policyId: "synthetic-signals", version: "v1", rules, holds};
const policy = {schemaVersion: 1, classification: "sales_private",
  status: "active", ...identity,
  policyHash: qualificationPolicyHash(identity)};

function fixture(extra: Record<string, FakeData> = {}) {
  const db = new FakeFirestore({
    "organizers/org-1": {name: "Example Harbor Run Club", cityName: "Mumbai"},
    "organizers/org-2": {name: "Example Harbor Supper Club",
      cityName: "Mumbai"},
    "salesSettings/qualificationPolicy": policy, ...extra});
  const deps: SalesServiceDeps = {
    firestore: () => db as unknown as FirebaseFirestore.Firestore,
    now: () => new Date("2026-12-22T00:00:00.000Z")};
  return {db, deps};
}

test("the policy's labels say which ones hold, and a bad policy names none",
  () => {
    assert.deepEqual(policySignals(policy), [
      {claimKey: "recurrence", signalId: "event-seen", holds: false},
      {claimKey: "other", signalId: "watch-a", holds: true}]);
    assert.deepEqual(policySignals(undefined), []);
    assert.deepEqual(policySignals({...policy, rules: []}), []);
  });

test("a reviewer's label on a suggestion holds the account", async () => {
  const {db, deps} = fixture();
  await executeSalesAction(employee, "hosts.create",
    {organizerId: "org-1", requestId: "req-create-0001"}, deps);
  const listed = await executeSalesRead(employee, "evidence.list",
    {organizerId: "org-1"}, deps);
  assert.equal((listed.signals as unknown[]).length, 2);
  const {proposal} = await executeSalesAction(employee, "evidence.propose", {
    organizerId: "org-1", requestId: "req-propose-01", claimKey: "other",
    signalId: "wach-a", sourceType: "public_web",
    sourceRef: "https://example.com/about", confidence: "low",
    observedAt: "2026-12-21T00:00:00.000Z"}, deps) as {
      proposal: {proposalId: string}};
  const reviewed = await executeSalesAction(employee,
    "evidence.reviewProposal", {organizerId: "org-1",
      requestId: "req-review-001", proposalId: proposal.proposalId,
      expectedRevision: 1, decision: "accept", reason: "Checked the page",
      signalId: "watch-a"}, deps);
  assert.equal((reviewed.evidence as FakeData).signalId, "watch-a");
  const account = (await db.doc("organizerSalesAccounts/org-1").get()).data();
  assert.equal(account?.suppressionStatus, "held");
});

test("a name search takes several words", async () => {
  const {deps} = fixture();
  for (const [index, organizerId] of ["org-1", "org-2"].entries()) {
    await executeSalesAction(employee, "hosts.create",
      {organizerId, requestId: `req-create-000${index}`}, deps);
  }
  const search = async (query: string) => ((await executeSalesRead(employee,
    "hosts.search", {query, limit: 25}, deps)).rows as FakeData[])
    .map((row) => row.organizerId);
  assert.deepEqual(await search("harbor"), ["org-1", "org-2"]);
  assert.deepEqual(await search("Example Harbor Run Club"), ["org-1"]);
  assert.deepEqual(await search("harbor sup"), ["org-2"], "still typing");
  assert.deepEqual(await search("harbor chess"), []);
  await assert.rejects(search("- !"));
});
