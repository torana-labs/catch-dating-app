import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {AudienceTestStore} from "../audience/organizerAudienceTestStore";
import {balanceOrganizerApplicationsHandler} from
  "./organizerApplicationBalance";
import {genericFormApplicationId} from "./organizerApplicationAccess";

const now = Timestamp.fromMillis(1800000000000);

function question(questionId: string, patch: object = {}) {
  return {questionId, key: questionId, label: `Your ${questionId}`,
    kind: "singleChoice", privacyClass: "organizerCustom",
    canonicalFieldId: null, hostPresentation: "detailOnly",
    options: ["a", "b"].map((value) => ({optionId: value, value,
      label: value.toUpperCase()})), ...patch};
}

/** Each person: their answer to "side", and what stands on their row. */
function harness(people: Record<string, {side?: string; row?: object}> = {}) {
  const store = new AudienceTestStore({
    "organizers/org-1": {ownerUserId: "host-1", hostUserIds: ["host-1"],
      hostProfiles: []},
    "organizerForms/form-1": {organizerId: "org-1", draftRevision: 4,
      activeVersionId: "form-1_v1", updatedAt: now,
      defaultTargetKind: "event", defaultTargetId: "event-1"},
    "organizerFormVersions/form-1_v1": {organizerId: "org-1",
      formId: "form-1", definition: {sections: [{questions: [
        question("side", {privacyClass: "sensitive"}),
        question("many", {kind: "multiChoice"}),
        question("phone", {privacyClass: "contact"}),
        question("one", {options: []}),
      ]}]}},
    "events/event-1": {organizerId: "org-1", capacityLimit: 24,
      bookedCount: 6},
  });
  for (const [name, {side, row}] of Object.entries(people)) {
    const responseId = `response-${name}`;
    store.docs[`organizerFormResponses/${responseId}`] = {
      organizerId: "org-1", formId: "form-1", versionId: "form-1_v1",
      status: "submitted", identity: {phoneE164: null, email: null},
      respondentUid: null,
      answerSnapshots: side ? [{questionId: "side", key: "side",
        label: "Your side", kind: "singleChoice", answer: side}] : []};
    store.docs[`organizerApplications/${id(name)}`] = {
      organizerId: "org-1", formId: "form-1", formVersionId: "form-1_v1",
      linkedUid: null, reviewStatus: "submitted", latestResponseId: responseId,
      source: {kind: "native", externalResponseId: responseId},
      ...row};
  }
  const balance = (chosen?: object | null, uid = "host-1") =>
    balanceOrganizerApplicationsHandler({auth: {uid}, data: {
      organizerId: "org-1", formId: "form-1",
      ...(chosen === undefined ? {} : {balance: chosen})}} as
      CallableRequest<unknown>, {firestore: () => store.asFirestore(),
      checkRateLimit: async () => undefined});
  return {store, balance};
}

const id = (name: string) => genericFormApplicationId(`response-${name}`);

test("counts by nothing until the team picks a question", async () => {
  const h = harness({ada: {side: "a"}});
  const read = await h.balance();
  assert.equal(read.balance, null);
  assert.deepEqual(read.questions.map((item) => item.questionId), ["side"]);
  assert.deepEqual(read.people, [
    {applicationId: id("ada"), alreadyIn: false, answer: null}]);
  assert.deepEqual(read.event, {eventId: "event-1", capacity: 24, booked: 6});
  assert.equal(h.store.docs["organizerForms/form-1"].applicationBalance,
    undefined, "reading writes nothing");
});

test("a chosen question answers for everyone waiting or in", async () => {
  const h = harness({
    ada: {side: "a", row: {pile: "maybe"}},
    ben: {side: "b", row: {reviewStatus: "approved", pile: "letIn"}},
    cat: {},
    dee: {side: "a", row: {reviewStatus: "declined"}},
    eve: {side: "a", row: {reviewStatus: "withdrawn"}},
    fay: {side: "a", row: {formId: "form-2"}},
  });
  const chosen = {questionId: "side", goals: [{value: "a", people: 12}]};
  const read = await h.balance(chosen);
  assert.deepEqual(read.balance, chosen);
  assert.deepEqual(new Map(read.people.map(({applicationId, ...rest}) =>
    [applicationId, rest])), new Map<string, object>([
      [id("ada"), {alreadyIn: false, pile: "maybe", answer: "a"}],
      [id("ben"), {alreadyIn: true, answer: "b"}],
      [id("cat"), {alreadyIn: false, answer: null}],
    ]));
  const form = h.store.docs["organizerForms/form-1"];
  assert.deepEqual(form.applicationBalance, chosen);
  assert.equal(form.draftRevision, 4, "it is not the form's content");
  assert.equal(form.updatedAt, now);
  // The next read, and a teammate's, count by it too.
  assert.deepEqual((await h.balance()).balance, chosen);
  assert.equal((await h.balance(null)).balance, null);
});

test("an answer someone took back is not counted", async () => {
  const h = harness({ada: {side: "a"}});
  await h.balance({questionId: "side", goals: []});
  h.store.docs["organizerFormResponses/response-ada"].status = "withdrawn";
  assert.equal((await h.balance()).people[0].answer, null);
});

test("only a question the live form asks can be counted by", async () => {
  const h = harness();
  for (const chosen of [
    {questionId: "many", goals: []},
    {questionId: "phone", goals: []},
    {questionId: "gone", goals: []},
    {questionId: "side", goals: [{value: "z", people: 3}]},
    {questionId: "side", goals: [{value: "a", people: 3},
      {value: "a", people: 4}]},
  ]) {
    await assert.rejects(h.balance(chosen), {code: "invalid-argument"});
  }
  // A question the form stopped asking counts nothing, and says so.
  h.store.docs["organizerForms/form-1"].applicationBalance =
    {questionId: "gone", goals: []};
  assert.equal((await h.balance()).balance, null);
});

test("only the organizer's guest managers can count", async () => {
  const h = harness();
  await assert.rejects(h.balance(undefined, "stranger"),
    {code: "permission-denied"});
  h.store.docs["organizerForms/form-1"].organizerId = "org-2";
  await assert.rejects(h.balance(), {code: "not-found"});
});
