import assert from "node:assert/strict";
import {createHash} from "node:crypto";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {AudienceTestStore} from "../audience/organizerAudienceTestStore";
import {createFormPaymentFixture} from
  "./formPayments/formPaymentTestStore";
import {getPublicOrganizerFormHandler, beginOrganizerFormResponseHandler,
  saveOrganizerFormResponseDraftHandler, submitOrganizerFormResponseHandler}
  from "./organizerFormResponses";

const now = Timestamp.fromMillis(1000);
function fixture() {
  const base = createFormPaymentFixture();
  delete base.version.definition.payment;
  base.version.definition.defaultTargetKind = "event";
  base.version.definition.defaultTargetId = "event";
  const store = new AudienceTestStore(Object.fromEntries(base.store.records));
  store.docs["events/event"] = {
    organizerId: "org", name: "Private event", publicationState: "private",
    setupRevision: 1, publicRegistrationEnabled: false,
    eventCityId: "city1", eventMarketId: "market1",
    eventLocalDate: "2026-10-02", eventLocalStartTime: "18:00",
    eventTimezone: "Asia/Kolkata", setupDefaults: {
      city: {value: {cityId: "city1", marketId: "market1"}, source: "event"},
      timezone: {value: "Asia/Kolkata", source: "event"},
      organizerDefaultsRevision: null, organizerDefaultsHash: "a".repeat(64),
    },
    startTime: Timestamp.fromMillis(1_000_000),
    bookedCount: 0, checkedInCount: 0, waitlistedCount: 0, status: "active",
    cancelledAt: null, cancellationReason: null, genderCounts: {},
    cohortCounts: {}, waitlistedCohortCounts: {},
  };
  const deps = {firestore: () => store.asFirestore(), timestamp: () => now,
    checkRateLimit: async () => undefined, storageBucket: () => {
      throw new Error("No external storage in fixture");
    }};
  const request = (data: object) => ({...base.request, data});
  const publicData = {publicFormId: base.draft.publicFormId, sourceToken: null};
  const open = (change: object = {}) => getPublicOrganizerFormHandler(
    request({...publicData, ...change}), deps);
  const begin = (change: object = {}) => beginOrganizerFormResponseHandler(
    request({...publicData, requestId: "begin-event-form-response",
      ...change}), deps);
  const save = (change: object = {}) =>
    saveOrganizerFormResponseDraftHandler(request({
      draftId: "draft", draftToken: null, expectedRevision: 1,
      answers: {name: "Sara Demo"}, consentAccepted: true, ...change}), deps);
  const submit = (change: object = {}) =>
    submitOrganizerFormResponseHandler(request({
      ...base.request.data as object, ...change}), deps);
  return {base, store, open, begin, save, submit};
}

test("public fixed-event forms close without disclosing unavailable targets",
  async () => {
    for (const change of [null, {organizerId: "foreign"}, {status: "cancelled"},
      {startTime: now}, {startTime: Timestamp.fromMillis(1)},
      {publicationState: "invalid"}]) {
      const h = fixture();
      assert.equal((await h.open()).availabilityStatus, "active");
      if (change === null) delete h.store.docs["events/event"];
      else Object.assign(h.store.docs["events/event"], change);
      const projection = await h.open();
      assert.equal(projection.availabilityStatus, "closed");
      assert.equal(projection.availabilityMessage,
        "This form is not accepting responses right now.");
      await assert.rejects(h.begin(), {code: "failed-precondition"});
      await assert.rejects(h.save());
      await assert.rejects(h.submit());
      assert.equal(Object.keys(h.store.docs).some((path) =>
        path.startsWith("organizerFormResponses/")), false);
      assert.equal(h.store.docs["organizerForms/form"]
        .submittedResponseCount, 0);
    }
  });

test("event cancellation after public resolution rejects the begin write",
  async () => {
    const h = fixture();
    const transaction = h.store.runTransaction.bind(h.store);
    h.store.runTransaction = async (body) => {
      h.store.docs["events/event"].status = "cancelled";
      return transaction(body);
    };
    await assert.rejects(h.begin(), {code: "failed-precondition"});
    assert.equal(Object.keys(h.store.docs).filter((path) =>
      path.startsWith("organizerFormResponseDrafts/")).length, 1);
  });

test("opens and starts count on the link the guest came by, once each",
  async () => {
    const h = fixture();
    const sourceToken = "poster-at-the-door-000001";
    const link = `organizerFormShareLinks/${sourceToken}`;
    h.store.docs[link] = {formId: "form", openCount: 0, startCount: 0,
      tokenHash: createHash("sha256").update(sourceToken).digest("hex")};
    await h.open({sourceToken});
    await h.begin({sourceToken});
    await h.begin({sourceToken});
    assert.equal(h.store.docs[link].openCount, 1);
    assert.equal(h.store.docs[link].startCount, 1);
  });

test("a guest gets the form and a draft when counting them fails",
  async () => {
    const h = fixture();
    const write = h.store.write.bind(h.store);
    let refused = 0;
    h.store.write = (ref, data, merge) => {
      if (ref.path.startsWith("organizerFormAggregates/")) {
        refused++;
        throw new Error("10 ABORTED: Too much contention on these documents.");
      }
      return write(ref, data, merge);
    };
    assert.equal((await h.open()).availabilityStatus, "active");
    const first = await h.begin();
    // The answer got lost: the same request finds the same draft.
    assert.equal((await h.begin()).draftId, first.draftId);
    assert.equal(refused, 2);
  });

test("completed response replay survives cancellation without duplicate writes",
  async () => {
    const h = fixture();
    const first = await h.submit();
    h.store.docs["events/event"].status = "cancelled";
    const before = JSON.stringify(h.store.docs);
    assert.deepEqual(await h.submit(), first);
    assert.equal(JSON.stringify(h.store.docs), before);
    assert.equal(h.store.docs["organizerForms/form"].submittedResponseCount, 1);
  });

test("immutable version target wins over an edited reusable form draft",
  async () => {
    const h = fixture();
    h.store.docs["organizerForms/form"].defaultTargetKind = "organizer";
    h.store.docs["organizerForms/form"].defaultTargetId = null;
    h.store.docs["events/event"].status = "cancelled";
    assert.equal((await h.open()).availabilityStatus, "closed");
    await assert.rejects(h.submit(), {code: "failed-precondition"});
  });

test("a guest's grouping choices reach the submitted response", async () => {
  const h = fixture();
  h.base.version.definition.sections[0].questions[0].required = false;
  h.base.version.definition.sections[0].questions.push({
    ...h.base.version.definition.sections[0].questions[0],
    questionId: "college", key: "college", kind: "singleChoice",
    canonicalFieldId: null, usedForGrouping: true, options: [
      {optionId: "north", label: "North", value: "north"},
      {optionId: "south", label: "South", value: "south"}],
  });
  const choices = {optedOut: true, allowedQuestionIds: []};
  await h.save({answers: {name: "Sara Demo", college: "north"},
    groupingChoices: choices});
  // An older page that sends no choices leaves the guest's own in place.
  await h.save({expectedRevision: 2,
    answers: {name: "Sara Demo", college: "south"}});
  await h.submit({expectedRevision: 3});
  const response = Object.entries(h.store.docs).find(([path]) =>
    path.startsWith("organizerFormResponses/"))![1];
  assert.deepEqual(response.groupingChoices, choices);
  assert.equal((response.answers as {college: string}).college, "south");
});

test("reusable intake remains open without an event and submits normally",
  async () => {
    const h = fixture();
    h.base.version.definition.defaultTargetKind = "organizer";
    h.base.version.definition.defaultTargetId = null;
    delete h.store.docs["events/event"];
    assert.equal((await h.open()).availabilityStatus, "active");
    await h.submit();
    assert.equal(h.store.docs["organizerForms/form"].submittedResponseCount, 1);
  });
