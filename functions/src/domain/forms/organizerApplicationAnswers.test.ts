import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {AudienceTestStore} from "../audience/organizerAudienceTestStore";
import {answerOrganizerApplicationsHandler} from
  "./organizerApplicationAnswers";
import {genericFormApplicationId} from "./organizerApplicationAccess";

const now = Timestamp.fromMillis(1800000000000);
const id = (name: string) => genericFormApplicationId(`response-${name}`);

function harness(people: Record<string, {phone?: string; row?: object}>) {
  const store = new AudienceTestStore({
    "organizers/org-1": {ownerUserId: "host-1", hostUserIds: ["host-1"],
      hostProfiles: []},
    "organizerFormVersions/version-1": {organizerId: "org-1",
      formId: "form-1", definition: {purpose: "application", sections: []}},
  });
  for (const [name, {phone, row}] of Object.entries(people)) {
    const responseId = `response-${name}`;
    store.docs[`organizerFormResponses/${responseId}`] = {
      organizerId: "org-1", formId: "form-1", versionId: "version-1",
      status: "submitted", respondentUid: null, answerSnapshots: [],
      identity: {phoneE164: phone ?? null, email: null}};
    store.docs[`organizerApplications/${id(name)}`] = {
      organizerId: "org-1", formId: "form-1", formVersionId: "version-1",
      targetKind: "organizer", targetId: null, linkedUid: null,
      contactId: null, applicantDisplayName: name,
      applicantDisplayNameNormalized: name, reviewStatus: "submitted",
      latestResponseId: responseId, reviewNote: null, revision: 2,
      source: {kind: "native", providerId: null, externalFormId: null,
        externalResponseId: responseId, importReceiptId: null},
      assignedReviewerUid: null, submittedAt: now, updatedAt: now,
      reviewedAt: null, ...row};
  }
  const send = async (rows: Array<[string, string]>, uid = "host-1") =>
    (await answerOrganizerApplicationsHandler({auth: {uid}, data: {
      organizerId: "org-1", applications: rows.map(([name, pile]) =>
        ({applicationId: id(name), pile}))}} as CallableRequest<unknown>,
    {firestore: () => store.asFirestore(), timestamp: () => now,
      checkRateLimit: async () => undefined,
      identitySecret: () => "test-secret-".repeat(4)}))
      .applications.map((row) => row.outcome);
  const saved = (name: string) => store.docs[`organizerApplications/${id(name)}`];
  const contacts = () => Object.keys(store.docs)
    .filter((path) => path.startsWith("organizerContacts/"));
  return {store, send, saved, contacts};
}

test("answers a pile, each person on their own", async () => {
  const h = harness({
    ada: {phone: "+919876543210", row: {pile: "letIn",
      reviewNote: "Knows two regulars"}},
    ben: {phone: "+919876543211", row: {pile: "notNow"}},
    cat: {row: {pile: "letIn"}},
    dee: {phone: "+919876543213", row: {pile: "letIn"}},
  });
  // Cat left no phone or email, and that holds up nobody.
  assert.deepEqual(await h.send([["ada", "letIn"], ["cat", "letIn"],
    ["ben", "notNow"], ["dee", "letIn"]]),
  ["sent", "noContact", "sent", "sent"]);
  assert.equal(h.saved("ada").reviewStatus, "approved");
  assert.equal(h.saved("ada").pile, null);
  assert.equal(h.saved("ada").reviewNote, "Knows two regulars");
  assert.equal(h.saved("ada").revision, 3);
  assert.deepEqual(h.saved("ada").approvalNotificationBasis,
    {revision: 3, approvedAtMillis: now.toMillis()});
  assert.equal(h.saved("ben").reviewStatus, "declined");
  assert.equal(h.saved("ben").approvalNotificationBasis, undefined);
  assert.equal(h.saved("cat").reviewStatus, "submitted");
  assert.equal(h.saved("cat").pile, "letIn");
  assert.equal(h.contacts().length, 2, "only those let in join People");
});

test("leaves alone who a teammate moved or answered", async () => {
  const h = harness({
    moved: {phone: "+919876543210", row: {pile: "maybe"}},
    back: {phone: "+919876543211"},
    answered: {row: {reviewStatus: "declined"}},
    left: {row: {reviewStatus: "withdrawn", pile: "letIn"}},
    other: {row: {organizerId: "org-2", pile: "letIn"}},
  });
  assert.deepEqual(await h.send([["moved", "letIn"], ["back", "letIn"],
    ["answered", "letIn"], ["left", "letIn"], ["other", "letIn"],
    ["gone", "notNow"]]),
  ["moved", "moved", "answered", "unavailable", "unavailable", "unavailable"]);
  assert.deepEqual(h.contacts(), []);
  assert.equal(h.saved("moved").pile, "maybe");
});

test("sending twice answers nobody twice", async () => {
  const h = harness({ada: {phone: "+919876543210", row: {pile: "letIn"}}});
  assert.deepEqual(await h.send([["ada", "letIn"]]), ["sent"]);
  assert.deepEqual(await h.send([["ada", "letIn"]]), ["answered"]);
  assert.equal(h.saved("ada").revision, 3);
});

test("someone who matches two people waits for the host", async () => {
  const h = harness({ada: {phone: "+919876543210", row: {pile: "letIn"}}});
  for (const contact of ["one", "two"]) {
    h.store.docs[`organizerContacts/${contact}`] = {organizerId: "org-1",
      phoneE164: "+919876543210", linkedUid: null, deletedAt: null,
      hiddenAt: null, mergedIntoContactId: null};
  }
  assert.deepEqual(await h.send([["ada", "letIn"]]), ["duplicate"]);
  assert.equal(h.saved("ada").reviewStatus, "submitted");
});

test("only the organizer's guest managers can answer", async () => {
  const h = harness({ada: {row: {pile: "notNow"}}});
  await assert.rejects(h.send([["ada", "notNow"]], "stranger"),
    {code: "permission-denied"});
  await assert.rejects(h.send([["ada", "maybe"]]), {code: "invalid-argument"});
  assert.equal(h.saved("ada").reviewStatus, "submitted");
});
