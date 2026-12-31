import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp, type Firestore} from "firebase-admin/firestore";
import {FakeFirestore} from "../../platform/testing/programFirestore";
import type {DispatchChange} from "../../platform/dispatch/runtime";
import {
  linkLeadsAtSignup, openCohortSales, ORGANIZER_SYNC_ACTOR,
  salesOrganizerProjections, syncSalesAccountIdentity,
} from "./organizerSync";
import {newSalesAccount} from "./account";

const AT = new Date("2026-12-18T10:00:00.000Z");
const at = (iso: string) => Timestamp.fromDate(new Date(iso));
const PHONE = "+919800001111";

const asDb = (db: FakeFirestore) => db as unknown as Firestore;

function lead(id: string, createdAt: string,
  patch: Record<string, unknown> = {}) {
  return {schemaVersion: 1, classification: "sales_private", revision: 1,
    intentId: id, status: "needs_identity_review", organizerId: null,
    source: "website", phone: PHONE, fullName: "Ira Fernhill",
    createdAt: at(createdAt), ...patch};
}

test("the Sales account's copy of the name and city follows the organizer",
  async () => {
    const db = new FakeFirestore({
      "organizers/org-1": {name: "Riverbend Socials", cityName: "Fernhill",
        locationMarketId: "fernhill"},
      "organizerSalesAccounts/org-1": newSalesAccount("org-1",
        {name: "Riverbend Run Club", cityName: "Oldtown"}, "staff-1",
        "2026-12-01T00:00:00.000Z") as unknown as Record<string, unknown>,
      "salesFitQueueEntries/org-1": {name: "Riverbend Run Club"},
    });
    await syncSalesAccountIdentity(asDb(db), "org-1", AT);
    const account = db.getDoc("organizerSalesAccounts/org-1")!;
    assert.equal(account.name, "Riverbend Socials");
    assert.equal(account.city, "Fernhill");
    assert.equal(account.market, "fernhill");
    assert.ok((account.searchTokens as string[]).includes("socials"));
    assert.equal((account.searchTokens as string[]).includes("oldtown"),
      false);
    assert.equal(account.revision, 1, "a copy is not a Sales edit");
    assert.equal(db.getDoc("salesFitQueueEntries/org-1"), undefined,
      "the fit queue rebuilds from the new name");

    db.setDoc("salesFitQueueEntries/org-1", {name: "Riverbend Socials"});
    await syncSalesAccountIdentity(asDb(db), "org-1", AT);
    assert.ok(db.getDoc("salesFitQueueEntries/org-1"),
      "an unchanged copy writes nothing");

    const none = new FakeFirestore({"organizers/org-2": {name: "No Sales"}});
    await syncSalesAccountIdentity(asDb(none), "org-2", AT);
    assert.equal(none.getDoc("organizerSalesAccounts/org-2"), undefined);
  });

test("a self-set-up organizer links its owner's open enquiries, earliest " +
  "first, and the earliest is credited", async () => {
  const db = new FakeFirestore({
    "organizers/org-1": {name: "Riverbend Socials", ownerUserId: "host-1",
      provenance: {origin: "userCreated"}, locationMarketId: "fernhill",
      createdAt: at("2026-12-18T09:00:00.000Z")},
    "salesInboundIntents/later": lead("later", "2026-12-12T00:00:00.000Z"),
    "salesInboundIntents/early": lead("early", "2026-12-08T00:00:00.000Z",
      {source: "partner", partnerUid: "partner-1"}),
    "salesInboundIntents/dismissed": lead("dismissed",
      "2026-12-01T00:00:00.000Z", {status: "dismissed"}),
    "salesInboundIntents/stranger": lead("stranger",
      "2026-12-01T00:00:00.000Z", {phone: "+919800002222"}),
  });
  const deps = {phoneOf: async (uid: string) =>
    uid === "host-1" ? PHONE : null};
  const linked = await linkLeadsAtSignup(asDb(db), "org-1", AT, deps);
  assert.deepEqual(linked, ["early", "later"]);
  for (const id of linked) {
    const intent = db.getDoc(`salesInboundIntents/${id}`)!;
    assert.deepEqual([intent.status, intent.organizerId, intent.linkedBy,
      intent.linkRequestId, intent.revision],
    ["linked", "org-1", "host-1", "signup:org-1", 2]);
  }
  assert.equal(db.getDoc("salesInboundIntents/dismissed")?.status,
    "dismissed");
  assert.equal(db.getDoc("salesInboundIntents/stranger")?.organizerId, null);
  const facts = db.getDoc("organizerGrowthFacts/org-1")!;
  assert.equal(facts.channel, "partner");
  assert.equal((facts.nominator as {uid: string}).uid, "partner-1");
  assert.deepEqual(facts.channelSource, {kind: "provenance",
    requestId: "early", originKind: "userCreated", campaign: null});

  assert.deepEqual(await linkLeadsAtSignup(asDb(db), "org-1", AT, deps), [],
    "a rerun links nothing more");
});

test("no verified phone, or an organizer someone else made, links nothing",
  async () => {
    const db = new FakeFirestore({
      "organizers/org-1": {ownerUserId: "host-1",
        provenance: {origin: "userCreated"}},
      "organizers/org-listed": {ownerUserId: "host-1",
        provenance: {origin: "supplyIntake"}},
      "salesInboundIntents/one": lead("one", "2026-12-08T00:00:00.000Z"),
    });
    assert.deepEqual(await linkLeadsAtSignup(asDb(db), "org-1", AT,
      {phoneOf: async () => null}), []);
    assert.deepEqual(await linkLeadsAtSignup(asDb(db), "org-listed", AT,
      {phoneOf: async () => PHONE}), []);
    assert.equal(db.getDoc("salesInboundIntents/one")?.status,
      "needs_identity_review");
  });

test("a claimed cohort organizer's Sales work opens once, owned by its " +
  "listing's approver", async () => {
  const seed = () => ({
    "organizers/org-1": {name: "Riverbend Socials", cityName: "Fernhill",
      ownership: {state: "claimed"}, ownerUserId: "host-1",
      listingProgram: {cohortId: "pilot-fernhill-1"}},
    "organizerIntakeCurationDecisions/approval-1": {entityId: "org-1",
      reviewedByUid: "staff-approver"},
    // The fake refuses to delete a missing document; Firestore does not.
    "salesFitQueueEntries/org-1": {},
  });
  const db = new FakeFirestore(seed());
  assert.equal(await openCohortSales(asDb(db), "org-1", AT), true);
  const account = db.getDoc("organizerSalesAccounts/org-1")!;
  assert.equal(account.assignedOwnerUid, "staff-approver");
  assert.equal(account.updatedBy, ORGANIZER_SYNC_ACTOR);
  const opportunity = db.getDoc(
    "salesOpportunities/cohort_org-1_opportunity")!;
  assert.deepEqual([opportunity.stage, opportunity.ownerUid],
    ["new_enquiry", "staff-approver"]);
  assert.equal(db.getDoc("salesTasks/cohort_org-1_welcome")?.title,
    "Welcome Riverbend Socials, who claimed their page");
  assert.equal(db.getDoc("salesActivities/cohort_org-1_opened")
    ?.opportunityId, "cohort_org-1_opportunity");
  assert.equal(await openCohortSales(asDb(db), "org-1", AT), false,
    "an existing account is never reopened");

  const noApprover = new FakeFirestore(seed());
  noApprover.deleteDoc("organizerIntakeCurationDecisions/approval-1");
  const restricted = new FakeFirestore({...seed(),
    "salesPrivacyRestrictions/org-1": {reason: "erasure"}});
  const unclaimed = new FakeFirestore(seed());
  unclaimed.setDoc("organizers/org-1", {...seed()["organizers/org-1"],
    ownership: {state: "programmatic"}});
  for (const other of [noApprover, restricted, unclaimed]) {
    assert.equal(await openCohortSales(asDb(other), "org-1", AT), false);
    assert.equal(other.getDoc("organizerSalesAccounts/org-1"), undefined);
  }
});

test("each projection runs only on the change it follows", () => {
  const spec = (id: string) =>
    salesOrganizerProjections.specs.find((entry) => entry.id === id)!;
  const change = (operation: DispatchChange["operation"],
    before: Record<string, unknown> | undefined,
    after: Record<string, unknown> | undefined) =>
    ({operation, before, after}) as unknown as DispatchChange;
  const identity = spec("salesAccountIdentity");
  assert.equal(identity.when(change("update", {name: "A"}, {name: "B"})),
    true);
  assert.equal(identity.when(change("update", {name: "A", x: 1},
    {name: "A", x: 2})), false);
  const signup = spec("salesLeadsAtSignup");
  assert.equal(signup.when(change("create", undefined,
    {provenance: {origin: "userCreated"}})), true);
  assert.equal(signup.when(change("update", {},
    {provenance: {origin: "userCreated"}})), false);
  const cohort = spec("salesCohortClaim");
  const claimed = {ownership: {state: "claimed"},
    listingProgram: {cohortId: "pilot-fernhill-1"}};
  assert.equal(cohort.when(change("update",
    {...claimed, ownership: {state: "programmatic"}}, claimed)), true);
  assert.equal(cohort.when(change("update", claimed, claimed)), false);
  assert.equal(cohort.when(change("update", {ownership: {state: "x"}},
    {ownership: {state: "claimed"}})), false);
});
