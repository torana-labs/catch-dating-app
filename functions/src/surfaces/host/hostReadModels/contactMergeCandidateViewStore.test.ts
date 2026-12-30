import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {contractValidator} from "../../../platform/testing/contractTestValidators";
import {AudienceTestStore} from "../../../domain/audience/organizerAudienceTestStore";
import {organizerContactMergeCandidateId} from
  "../../../domain/audience/organizerContactMergeReview";
import {
  reconcileContactMergeCandidates,
  reconcileContactMergeCandidateView,
} from "./contactMergeCandidateViewStore";

const validate = contractValidator("HostContactMergeCandidateViewDocument");
const at = (millis: number) => Timestamp.fromMillis(millis);

function contact(id: string, extra: Record<string, unknown> = {}) {
  return {organizerId: "org", contactId: id, displayName: `Guest ${id}`,
    displayNameOverride: null, phoneE164: null,
    email: `${id}@example.com`, linkedUid: id === "c1" ? "uid-1" : null,
    primarySource: "hostImport", revision: 3, deletedAt: null,
    hiddenAt: null, identityState: "unlinked", ...extra};
}

function link(contactId: string, kind: string, identityHash: string,
  confidence: string, updatedAtMillis: number, source = "hostImport") {
  return {organizerId: "org", contactId, kind, identityHash,
    hashVersion: "hmac-sha256-v1", confidence, source,
    createdAt: at(updatedAtMillis), updatedAt: at(updatedAtMillis)};
}

function store() {
  return new AudienceTestStore({
    "organizers/org": {ownerUserId: "manager-1",
      hostUserIds: ["manager-1", "manager-2"], hostProfiles: []},
    "organizerContacts/c1": contact("c1"),
    "organizerContacts/c2": contact("c2", {displayNameOverride: "Asha R",
      primarySource: "catchBooking"}),
    "organizerContacts/c3": contact("c3"),
    "organizerContacts/c4": contact("c4"),
    "organizerContacts/c9": contact("c9", {organizerId: "other"}),
    // A verified phone the contacts c1 and c2 both claim.
    "organizerContactIdentityClaims/claim-1": {organizerId: "org",
      kind: "phone", identityHash: "a".repeat(64), hashVersion: "hmac-sha256-v1",
      state: "conflicted", verifiedContactId: "c1",
      originVerifiedContactId: "c1", conflictingContactIds: ["c2"],
      revision: 1, createdAt: at(1_000), updatedAt: at(2_000)},
    // An imported email c3 and c4 share, and a confirmed one of c4.
    "organizerContactIdentityLinks/l3": link("c3", "email", "b".repeat(64),
      "proposed", 3_000),
    "organizerContactIdentityLinks/l4": link("c4", "email", "b".repeat(64),
      "proposed", 4_000, "hostForm"),
    "organizerContactIdentityLinks/l9": link("c9", "email", "b".repeat(64),
      "proposed", 9_000),
    "organizerContactEventEdges/e1": {organizerId: "org", contactId: "c1",
      eventId: "event-1"},
    "organizerContactEventEdges/e2": {organizerId: "org", contactId: "c2",
      eventId: "event-1"},
    "organizerContactEventEdges/e3": {organizerId: "org", contactId: "c2",
      eventId: "event-2"},
  });
}

const viewPath = (pair: [string, string]) => "hostContactMergeCandidateViews/" +
  organizerContactMergeCandidateId("org", pair);

test("each pair's view holds its evidence and who can reopen it",
  async () => {
    const fake = store();
    fake.docs["organizerContactMergeReviewDecisions/" +
      organizerContactMergeCandidateId("org", ["c1", "c2"])] = {
      schemaVersion: 1, decisionId: organizerContactMergeCandidateId("org",
        ["c1", "c2"]), organizerId: "org", contactIds: ["c1", "c2"],
      state: "differentPeople", reviewedByUid: "manager-1",
      reviewedAt: at(5_000), reopenedByUid: null, reopenedAt: null,
      revision: 5_000, updatedAt: at(5_000)};
    const db = fake.asFirestore();
    for (const id of ["c1", "c2", "c3", "c4"]) {
      await reconcileContactMergeCandidates(db, "org", id);
    }
    const views = Object.entries(fake.docs).filter(([path]) =>
      path.startsWith("hostContactMergeCandidateViews/"));
    assert.equal(views.length, 2);
    for (const [, view] of views) {
      assert.equal(validate(view), true, JSON.stringify(validate.errors));
    }
    const person = (id: string, extra: object = {}) => ({contactId: id,
      displayName: `Guest ${id}`, phoneE164: null,
      email: `${id}@example.com`, linkedAccount: false,
      primarySource: "hostImport", revision: 3, ...extra});
    assert.deepEqual(fake.docs[viewPath(["c1", "c2"])], {organizerId: "org",
      candidateId: organizerContactMergeCandidateId("org", ["c1", "c2"]),
      contactIds: ["c1", "c2"], contacts: [
        person("c1", {linkedAccount: true}),
        person("c2", {displayName: "Asha R", primarySource: "catchBooking"})],
      matchKinds: ["sameVerifiedPhone"], confidence: "verified",
      sourceKinds: ["catchBooking", "hostImport"],
      sharedEventIds: ["event-1"], sharedEventCount: 1, updatedAtMillis: 2_000,
      decisionState: "differentPeople", decisionRevision: 5_000,
      reviewedByUid: "manager-1", version: 1});
    assert.deepEqual(fake.docs[viewPath(["c3", "c4"])], {organizerId: "org",
      candidateId: organizerContactMergeCandidateId("org", ["c3", "c4"]),
      contactIds: ["c3", "c4"], contacts: [person("c3"), person("c4")],
      matchKinds: ["sameEmail"], confidence: "proposed",
      sourceKinds: ["hostForm", "hostImport"],
      // Dated by the newest link that carries the email, here c9's.
      sharedEventIds: [], sharedEventCount: 0, updatedAtMillis: 9_000,
      decisionState: "none", decisionRevision: null,
      reviewedByUid: null, version: 1});
    const json = JSON.stringify(Object.fromEntries(views));
    for (const hidden of ["a".repeat(64), "b".repeat(64), "uid-1"]) {
      assert.equal(json.includes(hidden), false, hidden);
    }
  });

test("a pair leaves when a contact is hidden and returns when shown",
  async () => {
    const fake = store();
    const db = fake.asFirestore();
    await reconcileContactMergeCandidates(db, "org", "c4");
    assert.ok(fake.docs[viewPath(["c3", "c4"])]);
    fake.docs["organizerContacts/c3"].hiddenAt = at(6_000);
    await reconcileContactMergeCandidates(db, "org", "c3");
    assert.equal(fake.docs[viewPath(["c3", "c4"])], undefined);
    fake.docs["organizerContacts/c3"].hiddenAt = null;
    await reconcileContactMergeCandidates(db, "org", "c3");
    assert.ok(fake.docs[viewPath(["c3", "c4"])]);
  });

test("a pair that nothing joins any more is removed", async () => {
  const fake = store();
  const db = fake.asFirestore();
  await reconcileContactMergeCandidateView(db, "org", ["c2", "c1"]);
  assert.ok(fake.docs[viewPath(["c1", "c2"])]);
  fake.docs["organizerContactIdentityClaims/claim-1"].state = "verified";
  await reconcileContactMergeCandidateView(db, "org", ["c1", "c2"]);
  assert.equal(fake.docs[viewPath(["c1", "c2"])], undefined);
  // Contacts with no claim or proposed link in common never pair.
  await reconcileContactMergeCandidateView(db, "org", ["c1", "c3"]);
  assert.equal(fake.docs[viewPath(["c1", "c3"])], undefined);
});
