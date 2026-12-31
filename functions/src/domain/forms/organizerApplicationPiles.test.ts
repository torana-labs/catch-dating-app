import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {validateOrganizerApplicationDocument} from
  "../../platform/generated/validators/organizerApplicationDocument";
import {AudienceTestStore} from "../audience/organizerAudienceTestStore";
import {applicationPileField} from "./applicationPile";
import {sortOrganizerApplicationsHandler} from "./organizerApplicationPiles";

const now = Timestamp.fromMillis(1800000000000);

function application(patch: object = {}) {
  return {
    organizerId: "org-1", formId: "form-1", formVersionId: "version-1",
    targetKind: "organizer", targetId: null, linkedUid: null, contactId: null,
    applicantDisplayName: "Ada", applicantDisplayNameNormalized: "ada",
    reviewStatus: "submitted", latestResponseId: "response-1",
    source: {kind: "native", providerId: null, externalFormId: null,
      externalResponseId: "response-1", importReceiptId: null},
    assignedReviewerUid: null, reviewNote: null, revision: 3,
    submittedAt: now, updatedAt: now, reviewedAt: null, ...patch,
  };
}

function harness(applications: Record<string, object>) {
  const store = new AudienceTestStore({
    "organizers/org-1": {ownerUserId: "host-1",
      hostUserIds: ["host-1", "host-2"], hostProfiles: []},
    ...Object.fromEntries(Object.entries(applications).map(([id, patch]) =>
      [`organizerApplications/${id}`, application(patch)])),
  });
  const sort = async (rows: object[], uid = "host-1") =>
    (await sortOrganizerApplicationsHandler({auth: {uid},
      data: {organizerId: "org-1", applications: rows}} as
      CallableRequest<unknown>, {firestore: () => store.asFirestore(),
      timestamp: () => now, checkRateLimit: async () => undefined}))
      .applications.map((row) => row.outcome);
  const saved = (id: string) => {
    const doc = store.docs[`organizerApplications/${id}`];
    assert.ok(validateOrganizerApplicationDocument(doc),
      JSON.stringify(validateOrganizerApplicationDocument.errors));
    return doc;
  };
  return {store, sort, saved};
}

test("moves people between the team's piles without answering them",
  async () => {
    const h = harness({one: {}, two: {reviewStatus: "inReview"}});
    assert.deepEqual(await h.sort([{applicationId: "one", pile: "letIn"},
      {applicationId: "two", pile: "notNow"}]), ["saved", "saved"]);
    assert.equal(h.saved("one").pile, "letIn");
    assert.equal(h.saved("one").reviewStatus, "submitted");
    // Sorting never fails a review that is under way.
    assert.equal(h.saved("one").revision, 3);
    assert.equal(h.saved("two").pile, "notNow");
    // A teammate's later move wins, and null is back to sort.
    assert.deepEqual(await h.sort([{applicationId: "one", pile: null}],
      "host-2"), ["saved"]);
    assert.equal(h.saved("one").pile, null);
  });

test("says who was answered already, or is not there", async () => {
  const h = harness({in: {reviewStatus: "approved"}, open: {},
    left: {reviewStatus: "withdrawn"}, other: {organizerId: "org-2"}});
  assert.deepEqual(await h.sort(["in", "left", "other", "gone", "open"]
    .map((applicationId) => ({applicationId, pile: "maybe"}))),
  ["decided", "unavailable", "unavailable", "unavailable", "saved"]);
  assert.equal(h.saved("in").pile, undefined);
  assert.equal(h.saved("open").pile, "maybe");
});

test("a note never writes over one a teammate just changed", async () => {
  const h = harness({one: {}});
  const note = (reviewNote: string | null, expectedRevision: number) =>
    h.sort([{applicationId: "one", reviewNote, expectedRevision,
      pile: "maybe"}]);
  assert.deepEqual(await note(" Knows two regulars ", 3), ["saved"]);
  assert.equal(h.saved("one").reviewNote, "Knows two regulars");
  assert.equal(h.saved("one").revision, 4);
  assert.deepEqual(await note("Something else", 3), ["changed"]);
  assert.equal(h.saved("one").reviewNote, "Knows two regulars");
  // The same note again is no change, whichever revision it was read at.
  assert.deepEqual(await note("Knows two regulars", 3), ["saved"]);
  assert.equal(h.saved("one").revision, 4);
  assert.deepEqual(await note("  ", 4), ["saved"]);
  assert.equal(h.saved("one").reviewNote, null);
});

test("only someone who manages the guests can sort them", async () => {
  const h = harness({one: {}});
  await assert.rejects(h.sort([{applicationId: "one", pile: "letIn"}],
    "stranger"), {code: "permission-denied"});
  await assert.rejects(h.sort([]), {code: "invalid-argument"});
  assert.equal(h.saved("one").pile, undefined);
});

test("an answered application shows no pile", () => {
  assert.deepEqual(applicationPileField(
    {reviewStatus: "inReview", pile: "letIn"}), {pile: "letIn"});
  assert.deepEqual(applicationPileField(
    {reviewStatus: "submitted", pile: null}), {});
  assert.deepEqual(applicationPileField(
    {reviewStatus: "approved", pile: "letIn"}), {});
});
