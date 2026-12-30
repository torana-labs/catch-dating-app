import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {contractValidator} from "../../../platform/testing/contractTestValidators";
import {AudienceTestStore} from "../../../domain/audience/organizerAudienceTestStore";
import {reconcileAudienceSourceView} from "./audienceSourceViewStore";
import {seededRecords} from
  "../../../platform/testing/storedRecord";

const validate = contractValidator("HostAudienceSourceViewDocument");

const question = (questionId: string, extra: Record<string, unknown> = {}) =>
  ({questionId, label: `Question ${questionId}`, kind: "singleChoice",
    hostPresentation: "filterable", privacyClass: "organizerCustom",
    options: [{label: "Yes", value: "yes"}, {label: "No", value: "no"}],
    ...extra});

function store(extra: Record<string, Record<string, unknown>> = {}) {
  return new AudienceTestStore(seededRecords({
    "organizers/org": {ownerUserId: "host", hostUserIds: ["host"],
      hostProfiles: []},
    "organizerForms/form-1": {organizerId: "org", title: "Supper club",
      activeVersionId: "form-1_v1"},
    "organizerApplicationForms/legacy-1": {organizerId: "org",
      title: "Imported application"},
    "organizerFormVersions/form-1_v1": {organizerId: "org", formId: "form-1",
      version: 1, definition: {title: "Supper club", sections: [{questions: [
        question("diet"), question("member", {kind: "boolean"}),
        question("health", {privacyClass: "sensitive"})]}]}},
    "events/event-1": {organizerId: "org", name: "Lantern walk"},
    "events/event-2": {organizerId: "other", name: "Not ours"},
    "organizerContactTagVocabularies/org": {organizerId: "org",
      tags: [{tagId: "a".repeat(32), label: "Regular",
        normalizedLabel: "regular", createdByUid: "host",
        createdAt: Timestamp.fromMillis(1)}],
      updatedAt: Timestamp.fromMillis(1)},
    ...extra,
  }));
}

test("the view holds what audiences can name, nothing more",
  async () => {
    const fake = store();
    const db = fake.asFirestore();
    await reconcileAudienceSourceView(db, "org");
    const view = fake.docs["hostAudienceSourceViews/org"];
    assert.equal(validate(view), true, JSON.stringify(validate.errors));
    const named = (questionId: string, kind: string, options: unknown[]) => ({
      formId: "form-1", versionId: "form-1_v1", activeVersion: true,
      version: 1, formTitle: "Supper club", questionId,
      label: `Question ${questionId}`, kind, options});
    assert.deepEqual(view, {organizerId: "org", version: 1,
      unavailableReason: null,
      forms: [{formId: "legacy-1", title: "Imported application"},
        {formId: "form-1", title: "Supper club"}],
      questions: [
        named("diet", "singleChoice", [{label: "Yes", value: "yes"},
          {label: "No", value: "no"}]),
        named("member", "boolean", [{label: "Yes", value: true},
          {label: "No", value: false}])],
      events: [{eventId: "event-1", title: "Lantern walk"}],
      tags: [{tagId: "a".repeat(32), label: "Regular"}]});
  });

test("over the source bounds the view keeps its reason, no options",
  async () => {
    const many = Array.from({length: 101}, (_, index) =>
      question(`q${index}`));
    const fake = store(seededRecords({"organizerFormVersions/form-1_v1": {
      organizerId: "org", formId: "form-1", version: 1,
      definition: {title: "Supper club", sections: [
        {questions: many.slice(0, 60)}, {questions: many.slice(60)}]}}}));
    await reconcileAudienceSourceView(fake.asFirestore(), "org");
    const view = fake.docs["hostAudienceSourceViews/org"];
    assert.equal(validate(view), true, JSON.stringify(validate.errors));
    assert.deepEqual(view.questions, []);
    assert.match(String(view.unavailableReason), /100 filterable/);
  });

test("an organizer that is gone has no view", async () => {
  const fake = store();
  await reconcileAudienceSourceView(fake.asFirestore(), "org");
  delete fake.docs["organizers/org"];
  await reconcileAudienceSourceView(fake.asFirestore(), "org");
  assert.equal(fake.docs["hostAudienceSourceViews/org"], undefined);
});
