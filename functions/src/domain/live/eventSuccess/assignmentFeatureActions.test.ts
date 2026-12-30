import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import {AudienceTestStore} from
  "../../audience/organizerAudienceTestStore";
import {assignmentFeatureConsentId, loadAuthorizedAssignmentFeatures,
  recheckAssignmentFeatureSnapshots} from "./assignmentFeatureConsent";
import type {AssignmentFeatureRule} from "./assignmentFeatureScoring";
import {configureEventAssignmentFeaturesHandler,
  listEventAssignmentFeatureChoicesHandler,
  previewEventAssignmentFeaturesHandler,
  setEventAssignmentFeatureConsentHandler} from
  "./assignmentFeatureActions";
import type {PreviewEventAssignmentFeaturesCallableResponse} from
  "../../../platform/generated/previewEventAssignmentFeaturesCallableResponse";
import {contractValidator} from "../../../platform/testing/contractTestValidators";
import {seededRecord} from "../../../platform/testing/storedRecord";

const validatePreviewEventAssignmentFeaturesCallableResponse =
  contractValidator<PreviewEventAssignmentFeaturesCallableResponse>(
    "PreviewEventAssignmentFeaturesCallableResponse"
  );

const stamp = Timestamp.fromMillis(1000);
const rule = {featureId: "feature-1", formId: "form-1",
  versionId: "version-1", questionId: "question-1",
  transformVersion: 1, kind: "category", mode: "preferSimilar",
  weight: 5, optionIds: ["option-1"]};

function fixture() {
  const store = new AudienceTestStore({
    "events/event-1": {organizerId: "org-1", status: "active",
      endTime: Timestamp.fromMillis(0)},
    "organizers/org-1": {hostUserId: "host-1", hostUserIds: [],
      hostProfiles: []},
    "eventSuccessPlans/event-1": {eventId: "event-1", organizerId: "org-1",
      status: "setup", structureConfig: {topology: "set"}},
    "organizerFormVersions/version-1": {organizerId: "org-1",
      formId: "form-1", publishedAt: stamp,
      definition: {sections: [{questions: [{questionId: "question-1",
        label: "Favorite activity",
        privacyClass: "organizerCustom", kind: "singleChoice",
        options: [{optionId: "option-1", label: "Hiking",
          value: "answer-1"}]}, {questionId: "question-2",
        label: "Pace", privacyClass: "organizerCustom", kind: "number",
        validation: {minNumber: 0, maxNumber: 100}, options: []}]}]}},
    "organizerForms/form-1": {organizerId: "org-1",
      title: "Event choices", activeVersionId: "version-1"},
    "eventBookings/event-1_user-1": {eventId: "event-1",
      uid: "user-1", status: "signedUp"},
    "organizerFormResponses/response-1": {organizerId: "org-1",
      formId: "form-1", versionId: "version-1", status: "submitted",
      respondentUid: "user-1", identityKind: "phoneVerified",
      identity: {phoneE164: "+919900001111"}, withdrawnAt: null,
      submittedAt: stamp,
      answers: {"question-1": "answer-1", "question-2": 99}},
  });
  const docs = store.docs as Record<string,
    Record<string, unknown> | undefined>;
  const deps = {db: () => store.asFirestore(), now: () => stamp,
    rateLimit: async () => {}};
  return {store, docs, deps};
}

test("Host mapping does not grant use; verified owner can grant and revoke",
  async () => {
    const {docs, deps} = fixture();
    const host = {auth: {uid: "host-1"}, data: {eventId: "event-1",
      expectedRevision: 0, requestId: "config-1", rules: [rule]}};
    const configured = await configureEventAssignmentFeaturesHandler(
      host as never, deps as never);
    assert.equal(configured.revision, 1);
    assert.equal((await configureEventAssignmentFeaturesHandler(
      host as never, deps as never)).replayed, true);
    const consentPath = `eventAssignmentFeatureConsents/${
      assignmentFeatureConsentId("event-1", "user-1", "feature-1")}`;
    assert.equal(Object.hasOwn(docs, consentPath), false);

    const grant = {auth: {uid: "user-1",
      token: {phone_number: "+919900001111"}},
    data: {eventId: "event-1", featureId: "feature-1",
      responseId: "response-1", decision: "grant",
      expectedRevision: 0, requestId: "grant-1"}};
    const granted = await setEventAssignmentFeatureConsentHandler(
      grant as never, deps as never);
    assert.equal(granted.status, "granted");
    assert.equal((await setEventAssignmentFeatureConsentHandler(
      grant as never, deps as never)).replayed, true);
    assert.equal(docs[consentPath]?.purpose,
      "eventAssignmentMatching");

    const withdraw = {auth: {uid: "user-1", token: {}},
      data: {...grant.data, decision: "withdraw", expectedRevision: 1,
        requestId: "withdraw-1"}};
    const withdrawn = await setEventAssignmentFeatureConsentHandler(
      withdraw as never, deps as never);
    assert.equal(withdrawn.status, "withdrawn");
    assert.equal(docs[consentPath]?.status, "withdrawn");
  });

test("mismatched endpoint cannot grant matching answer use", async () => {
  const {docs, deps} = fixture();
  docs["eventSuccessPlans/event-1"]!.assignmentFeatureRules = [rule];
  const request = {auth: {uid: "user-1",
    token: {phone_number: "+919900002222"}},
  data: {eventId: "event-1", featureId: "feature-1",
    responseId: "response-1", decision: "grant",
    expectedRevision: 0, requestId: "grant-1"}};
  await assert.rejects(() => setEventAssignmentFeatureConsentHandler(
    request as never, deps as never), (error: unknown) =>
    error instanceof HttpsError && error.code === "permission-denied");
  assert.equal(docs[`eventAssignmentFeatureConsents/${
    assignmentFeatureConsentId("event-1", "user-1", "feature-1")}`],
  undefined);
});

test("preview uses exact published catalog and returns aggregate coverage",
  async () => {
    const {docs, deps} = fixture();
    const request = {auth: {uid: "host-1"},
      data: {eventId: "event-1", sourceFormIds: ["form-1"],
        rules: [rule]}};
    const before = await previewEventAssignmentFeaturesHandler(
      request as never, deps as never);
    assert.equal(validatePreviewEventAssignmentFeaturesCallableResponse(
      before), true);
    assert.equal(before.rosterCount, 1);
    assert.deepEqual(before.rows[0], {featureId: "feature-1",
      kind: "category", mode: "preferSimilar", weight: 5,
      grantedCount: 0, usableCount: 0, missingCount: 1,
      unsortedGuestCount: 0, unsortedAnswers: []});
    assert.equal(before.sources[0].versionId, "version-1");
    assert.deepEqual(before.sources[0].questions[0].options,
      [{optionId: "option-1", label: "Hiking"}]);
    assert.equal(JSON.stringify(before).includes("answer-1"), false);

    const consentPath = `eventAssignmentFeatureConsents/${
      assignmentFeatureConsentId("event-1", "user-1", "feature-1")}`;
    docs[consentPath] = {eventId: "event-1", organizerId: "org-1",
      uid: "user-1", responseId: "response-1", featureId: "feature-1",
      formId: "form-1", versionId: "version-1",
      questionId: "question-1", transformVersion: 1,
      purpose: "eventAssignmentMatching", status: "granted",
      receiptId: "receipt-1", revision: 1, lastRequestId: "grant-1",
      createdAt: stamp, updatedAt: stamp};
    const after = await previewEventAssignmentFeaturesHandler(
      request as never, deps as never);
    assert.equal(after.rows[0].grantedCount, 1);
    assert.equal(after.rows[0].usableCount, 1);
    assert.equal(after.rows[0].missingCount, 0);
    assert.equal(JSON.stringify(after).includes("answer-1"), false);
    assert.equal(JSON.stringify(after).includes("user-1"), false);
  });

test("out-of-range number is granted but missing from usable coverage",
  async () => {
    const {docs, deps} = fixture();
    const numericRule = {featureId: "feature-2", formId: "form-1",
      versionId: "version-1", questionId: "question-2",
      transformVersion: 1, kind: "number", mode: "preferSimilar",
      weight: 1, minimum: 0, maximum: 10};
    docs[`eventAssignmentFeatureConsents/${assignmentFeatureConsentId(
      "event-1", "user-1", "feature-2")}`] = seededRecord(`eventAssignmentFeatureConsents/${assignmentFeatureConsentId(
      "event-1", "user-1", "feature-2")}`, {eventId: "event-1",
      organizerId: "org-1", uid: "user-1", responseId: "response-1",
      featureId: "feature-2", formId: "form-1", versionId: "version-1",
      questionId: "question-2", transformVersion: 1,
      purpose: "eventAssignmentMatching", status: "granted",
      receiptId: "receipt-2", revision: 1, lastRequestId: "grant-2",
      createdAt: stamp, updatedAt: stamp});
    const preview = await previewEventAssignmentFeaturesHandler({
      auth: {uid: "host-1"}, data: {eventId: "event-1",
        sourceFormIds: ["form-1"], rules: [numericRule]},
    } as never, deps as never);
    assert.deepEqual(preview.rows[0], {featureId: "feature-2",
      kind: "number", mode: "preferSimilar", weight: 1,
      grantedCount: 1, usableCount: 0, missingCount: 1,
      unsortedGuestCount: 0, unsortedAnswers: []});
    const question = preview.sources[0].questions.find((item) =>
      item.questionId === "question-2");
    assert.equal(question?.minNumber, 0);
    assert.equal(question?.maxNumber, 100);
  });

test("preview caps roster query before loading profile or answer documents",
  async () => {
    const {docs, deps} = fixture();
    for (let i = 0; i < 1001; i++) {
      docs[`eventBookings/event-1_extra-${i}`] = seededRecord(`eventBookings/event-1_extra-${i}`, {
        eventId: "event-1", uid: `extra-${i}`, status: "signedUp"});
    }
    await assert.rejects(() => previewEventAssignmentFeaturesHandler({
      auth: {uid: "host-1"}, data: {eventId: "event-1", rules: []},
    } as never, deps as never), (error: unknown) =>
      error instanceof HttpsError &&
      error.code === "failed-precondition" &&
      /roster exceeds|guest list is too long/u.test(error.message));
  });

test("participant can find own answer and old grant after mapping removal",
  async () => {
    const {docs, deps} = fixture();
    docs["eventSuccessPlans/event-1"]!.assignmentFeatureRules = [rule];
    const request = {auth: {uid: "user-1",
      token: {phone_number: "+919900001111"}},
    data: {eventId: "event-1"}};
    const offered = await listEventAssignmentFeatureChoicesHandler(
      request as never, deps as never);
    assert.deepEqual(offered.choices, [{featureId: "feature-1",
      responseId: "response-1", questionLabel: "Favorite activity",
      answerLabel: "Hiking", status: "notGranted", revision: 0,
      canGrant: true}]);
    const consentPath = `eventAssignmentFeatureConsents/${
      assignmentFeatureConsentId("event-1", "user-1", "feature-1")}`;
    docs[consentPath] = {eventId: "event-1", organizerId: "org-1",
      uid: "user-1", responseId: "response-1", featureId: "feature-1",
      formId: "form-1", versionId: "version-1",
      questionId: "question-1", transformVersion: 1,
      purpose: "eventAssignmentMatching", status: "granted",
      receiptId: "receipt-1", revision: 1, lastRequestId: "grant-1",
      createdAt: stamp, updatedAt: stamp};
    docs["eventSuccessPlans/event-1"]!.assignmentFeatureRules = [];
    const retained = await listEventAssignmentFeatureChoicesHandler(
      {auth: {uid: "user-1", token: {}},
        data: {eventId: "event-1"}} as never, deps as never);
    assert.deepEqual(retained.choices, [{featureId: "feature-1",
      responseId: "response-1", questionLabel: null,
      answerLabel: null, status: "granted", revision: 1,
      canGrant: false}]);
    const withdrawn = await setEventAssignmentFeatureConsentHandler({
      auth: {uid: "user-1", token: {}}, data: {eventId: "event-1",
        featureId: "feature-1", responseId: "response-1",
        decision: "withdraw", expectedRevision: 1,
        requestId: "withdraw-after-removal"},
    } as never, deps as never);
    assert.equal(withdrawn.status, "withdrawn");
  });

/** The fixture's form, now saying beside the question that groups use it. */
function tellingFixture(choices?: object, question: object = {}) {
  const base = fixture();
  const {docs} = base;
  docs["eventSuccessPlans/event-1"]!.assignmentFeatureRules = [rule];
  const definition = docs["organizerFormVersions/version-1"]!.definition as {
    sections: Array<{questions: object[]}>};
  Object.assign(definition.sections[0].questions[0],
    {usedForGrouping: true, canonicalFieldId: null, ...question});
  if (choices) {
    docs["organizerFormResponses/response-1"]!.groupingChoices = choices;
  }
  const load = () => loadAuthorizedAssignmentFeatures({
    db: base.store.asFirestore(), eventId: "event-1", organizerId: "org-1",
    eligibleUids: ["user-1"], rules: [rule as AssignmentFeatureRule]});
  const guest = {auth: {uid: "user-1",
    token: {phone_number: "+919900001111"}}};
  const list = async () => (await listEventAssignmentFeatureChoicesHandler(
    {...guest, data: {eventId: "event-1"}} as never,
    base.deps as never)).choices;
  const decide = (decision: string, expectedRevision: number,
    requestId: string) => setEventAssignmentFeatureConsentHandler({
      ...guest, data: {eventId: "event-1", featureId: "feature-1",
        responseId: "response-1", decision, expectedRevision, requestId},
    } as never, base.deps as never);
  return {...base, load, list, decide};
}

const toldYes = {optedOut: false, allowedQuestionIds: []};

test("the form's line is the yes, and an opt-out or an old answer is not",
  async () => {
    assert.equal((await tellingFixture(toldYes).load()).length, 1);
    assert.equal((await tellingFixture({...toldYes, optedOut: true}).load())
      .length, 0);
    assert.equal((await tellingFixture().load()).length, 0);
  });

test("an answer about the guest needs its own yes on the form", async () => {
  const gender = {privacyClass: "sensitive", canonicalFieldId: "gender"};
  assert.equal((await tellingFixture(toldYes, gender).load()).length, 0);
  assert.equal((await tellingFixture({optedOut: false,
    allowedQuestionIds: ["question-1"]}, gender).load()).length, 1);
});

test("a guest can take back the form's yes, and it stays taken back",
  async () => {
    const h = tellingFixture(toldYes);
    assert.equal((await h.list())[0].status, "granted");
    assert.equal((await h.list())[0].revision, 0);
    const out = await h.decide("withdraw", 0, "first-no");
    assert.deepEqual([out.status, out.revision], ["withdrawn", 1]);
    assert.equal((await h.load()).length, 0);
    assert.equal((await h.list())[0].status, "withdrawn");

    // The organizer removes the rule and adds it again under a new id.
    const again = {...rule, featureId: "feature-9"};
    h.docs["eventSuccessPlans/event-1"]!.assignmentFeatureRules = [again];
    assert.equal((await loadAuthorizedAssignmentFeatures({
      db: h.store.asFirestore(), eventId: "event-1", organizerId: "org-1",
      eligibleUids: ["user-1"],
      rules: [again as AssignmentFeatureRule]})).length, 0);
    assert.equal((await h.list()).find((choice) =>
      choice.featureId === "feature-9")?.status, "notGranted");

    h.docs["eventSuccessPlans/event-1"]!.assignmentFeatureRules = [rule];
    assert.equal((await h.decide("grant", 1, "yes-again")).status, "granted");
    assert.equal((await h.load()).length, 1);
  });

test("nobody can take back a yes the form never gave", async () => {
  await assert.rejects(tellingFixture().decide("withdraw", 0, "no"),
    {code: "permission-denied"});
});

test("only the latest response speaks for a guest", async () => {
  const h = tellingFixture(toldYes);
  const first = h.docs["organizerFormResponses/response-1"]!;
  first.submittedAt = Timestamp.fromMillis(1000);
  h.docs["organizerFormResponses/response-2"] = seededRecord("organizerFormResponses/response-2", {...first,
    submittedAt: Timestamp.fromMillis(2000),
    groupingChoices: {...toldYes, optedOut: true}});
  assert.equal((await h.load()).length, 0);
});

test("saving refuses when the guest opted out since the groups were made",
  async () => {
    const h = tellingFixture(toldYes);
    const snapshots = await h.load();
    const db = h.store.asFirestore();
    const recheck = () => db.runTransaction((tx) =>
      recheckAssignmentFeatureSnapshots({tx, db, eventId: "event-1",
        organizerId: "org-1", rules: [rule as AssignmentFeatureRule],
        snapshots}));
    await recheck();
    h.docs["organizerFormResponses/response-1"]!.groupingChoices =
      {...toldYes, optedOut: true};
    await assert.rejects(recheck(), {code: "aborted"});
  });

test("typed answers wait to be sorted, and only some hosts may read them",
  async () => {
    const {docs, deps, list} = tellingFixture(toldYes, {allowsOther: true});
    docs["organizerFormResponses/response-1"]!.answers = {
      "question-1": "Night hikes"};
    const preview = async (uid: string, rules: object[],
      typedAnswers?: object[]) =>
      previewEventAssignmentFeaturesHandler({auth: {uid}, data: {
        eventId: "event-1", rules, ...(typedAnswers ? {typedAnswers} : {}),
      }} as never, deps as never);
    const waiting = await preview("host-1", [rule]);
    assert.equal(validatePreviewEventAssignmentFeaturesCallableResponse(
      waiting), true);
    assert.equal(waiting.sources[0].questions[0].allowsOther, true);
    assert.equal(waiting.rows[0].grantedCount, 1);
    assert.equal(waiting.rows[0].usableCount, 0);
    assert.equal(waiting.rows[0].unsortedGuestCount, 1);
    assert.deepEqual(waiting.rows[0].unsortedAnswers,
      [{answer: "Night hikes", guestCount: 1}]);

    // A host who runs events but can't open guests' answers gets the count.
    Object.assign(docs["organizers/org-1"]!, {hostUserIds: ["host-2"],
      hostPermissions: {"host-2": ["events"]}});
    const limited = await preview("host-2", [rule]);
    assert.equal(limited.rows[0].unsortedGuestCount, 1);
    assert.equal(limited.rows[0].unsortedAnswers, null);

    const typedAnswers = [{featureId: "feature-1", groups: [{
      groupId: "walks", label: "Walks", answers: ["night hikes"]}]}];
    const after = await preview("host-1", [rule], typedAnswers);
    assert.equal(after.rows[0].usableCount, 1);
    assert.equal(after.rows[0].unsortedGuestCount, 0);
    // Trying answers out would tell the limited host who gave what.
    await assert.rejects(() => preview("host-2", [rule], typedAnswers),
      /can't see guests' answers/u);

    const save = (uid: string, expectedRevision: number, extra: object) =>
      configureEventAssignmentFeaturesHandler({auth: {uid}, data: {
        eventId: "event-1", expectedRevision, rules: [rule],
        requestId: `save-${expectedRevision}`, ...extra}} as never,
      deps as never);
    await assert.rejects(() => save("host-2", 0, {typedAnswers}),
      /can't see guests' answers/u);
    await save("host-1", 0, {typedAnswers});
    assert.equal((await save("host-1", 0, {typedAnswers})).replayed, true);
    await assert.rejects(() => save("host-1", 0, {typedAnswers: []}));
    assert.equal((await list())[0].answerLabel, "Walks");

    // Guests can read the plan, so nothing anyone typed is in it.
    const plan = JSON.stringify(docs["eventSuccessPlans/event-1"]);
    assert.equal(/night hikes|walks/iu.test(plan), false);

    // The limited host changes how the rule is used and the sorting stays.
    await save("host-2", 1, {rules: [{...rule, weight: 9}]});
    assert.equal((await list())[0].answerLabel, "Walks");
    assert.equal((await preview("host-2", [rule])).savedTypedAnswers, null);
    assert.deepEqual((await preview("host-1", [rule])).savedTypedAnswers,
      typedAnswers);

    await save("host-1", 2, {rules: []});
    assert.equal(docs["eventTypedAnswerSortings/event-1"], undefined);
  });

test("a typed answer stays private once its guest opts out", async () => {
  const {docs, deps} = tellingFixture({optedOut: true,
    allowedQuestionIds: []}, {allowsOther: true});
  docs["organizerFormResponses/response-1"]!.answers = {
    "question-1": "Night hikes"};
  const preview = await previewEventAssignmentFeaturesHandler({
    auth: {uid: "host-1"}, data: {eventId: "event-1", rules: [rule]},
  } as never, deps as never);
  assert.equal(preview.rows[0].unsortedGuestCount, 0);
  assert.equal(JSON.stringify(preview).includes("Night hikes"), false);
});
