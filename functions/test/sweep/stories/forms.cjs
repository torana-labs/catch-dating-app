"use strict";

// An organizer's forms: made, published, answered and acted on.

const {EVENT, HASH, ORGANIZER, newId} = require("./common.cjs");

const at = {organizerId: ORGANIZER};
const longId = (what) => `${newId(what)}-000000000000`.slice(0, 40);

/** A published application form for the practice event, with a file question. */
async function openForm({step}) {
  const {form, definition} = await step("createOrganizerForm", "owner", {...at, templateId: "event-application", requestId: newId("form"),
    title: "Join us", defaultTargetKind: "event", defaultTargetId: EVENT});
  const {formId, publicFormId} = form;
  const [{questions}] = definition.sections;
  const file = {...structuredClone(questions[2]), questionId: "question_storyfile", key: "photo", label: "A photo", kind: "file", required: false};
  Object.assign(file.validation, {maxLength: null, maxFileCount: 1, maxFileSizeBytes: 1000000, allowedMimeTypes: ["image/png"]});
  questions.push(file);
  const drafted = await step("updateOrganizerFormDraft", "owner", {...at, formId, expectedRevision: form.draftRevision, definition});
  await step("validateOrganizerFormDraft", "owner", {...at, formId, definition});
  await step("publishOrganizerForm", "owner", {...at, formId, expectedRevision: drafted.form.draftRevision});
  return {formId, publicFormId, questions, file};
}

/** The guest answers it, photo included. */
async function answerForm({step, db, upload}, {publicFormId, questions, file}) {
  await step("getPublicOrganizerForm", "guest", {publicFormId, sourceToken: null});
  const draft = await step("beginOrganizerFormResponse", "guest", {publicFormId, sourceToken: null, requestId: longId("begin")});
  const on = {draftId: draft.draftId, draftToken: draft.draftToken ?? null};
  const bytes = Buffer.from("a small picture");
  const intent = await step("createOrganizerFormAssetIntent", "guest", {...on, questionId: file.questionId, requestId: newId("photo"), originalFileName: "me.png",
    contentType: "image/png", sizeBytes: bytes.length, sha256: HASH});
  const {storagePath} = (await db.doc(`organizerFormAssets/${intent.assetId}`).get()).data();
  upload(storagePath, {bytes, contentType: "image/png", metadata: {"sha256": HASH, "asset-id": intent.assetId}});
  await step("finalizeOrganizerFormAsset", "guest", {...on, assetId: intent.assetId, uploadToken: intent.uploadToken});
  const [name, phone, why] = questions;
  const saved = await step("saveOrganizerFormResponseDraft", "guest", {...on, expectedRevision: draft.revision, consentAccepted: true,
    answers: {[name.questionId]: "Sample Guest", [phone.questionId]: "+919000000003", [why.questionId]: "To meet people", [file.questionId]: [intent.assetId]}});
  const sent = await step("submitOrganizerFormResponse", "guest", {...on, expectedRevision: saved.revision, requestId: longId("submit")});
  return {...sent, assetId: intent.assetId};
}

module.exports = {
  "a form is made, answered and reviewed": async (t) => {
    const {step} = t;
    const form = await openForm(t);
    const {responseId} = await answerForm(t, form);
    await step("getOrganizerFormResponseDetail", "owner", {...at, responseId});
    await step("listOrganizerFormResponses", "owner", {...at, formId: form.formId, versionId: null, statuses: [], identityKinds: [], sourceLinkId: null, query: null, fromMillis: null, toMillis: null, cursor: null, limit: 10, includeApplications: true});
    await step("createOrganizerFormAutomation", "owner", {...at, formId: form.formId, ruleId: null, requestId: newId("rule"), expectedRevision: null, name: "Tell the team", enabled: true, trigger: "responseSubmitted", condition: null,
      actions: [{actionId: "tell-team", kind: "notifyTeam", tagId: null, eventId: null, webhookUrl: null, webhookSecret: null, channel: null}]});
  },
  "a form nobody published is deleted": async ({step}) => {
    const {form} = await step("createOrganizerForm", "owner", {...at, templateId: "blank", requestId: newId("form"), title: "Not yet", defaultTargetKind: "organizer", defaultTargetId: null});
    await step("deleteOrganizerFormDraft", "owner", {...at, formId: form.formId, expectedRevision: form.draftRevision});
  },
};
