"use strict";

const HOUR = 3600000;
const PLACE = {name: "Sample Hall", address: "1 Sample Street", latitude: 22.7, longitude: 75.8};

module.exports = {HOUR, PLACE, newId, openEvent, typeAnAnswer, get ORGANIZER() {
  return idFor("organizerId");
}, get EVENT() {
  return idFor("eventId");
}, HASH: "a".repeat(64)};

const {PHONES, idFor} = require("../world.cjs");

let made = 0;
/** A request id nothing has used. */
function newId(what) {
  made += 1;
  return `story-${what}-${String(made).padStart(4, "0")}`;
}

/** A free event a week ahead, open for booking: the sample organizer's own event is five days ahead, in the evening. */
async function openEvent({step, now}, rest = {}) {
  const startTimeMillis = Math.floor(now.getTime() / HOUR) * HOUR + 7 * 24 * HOUR;
  const {eventId} = await step("createEvent", "owner", {organizerId: module.exports.ORGANIZER, name: "Open evening", startTimeMillis, endTimeMillis: startTimeMillis + 2 * HOUR, meetingPoint: PLACE.name, meetingLocation: PLACE,
    startingPointLat: PLACE.latitude, startingPointLng: PLACE.longitude, distanceKm: 0, pace: "easy", capacityLimit: 20, description: "Come as you are.", priceInPaise: 0, ...rest});
  return eventId;
}

/** An event's question where guests can type their own answer, answered "Board games" by the guest. */
async function typeAnAnswer(t, eventId) {
  const {step} = t;
  const at = {organizerId: module.exports.ORGANIZER};
  const {form, definition} = await step("createOrganizerForm", "owner", {...at, templateId: "event-application", requestId: newId("form"), title: "Before the night", defaultTargetKind: "event", defaultTargetId: eventId});
  const {formId, publicFormId} = form;
  const [{questions}] = definition.sections;
  const [name, phone, why] = questions;
  const options = ["Books", "Music"].map((label, index) => ({optionId: `option_story${index}`, label, value: label.toLowerCase()}));
  const taste = {...structuredClone(why), questionId: "question_storytaste", key: "taste", label: "What do you talk about?", kind: "singleChoice", required: false, options, allowsOther: true};
  taste.validation.maxLength = null;
  questions.push(taste);
  const drafted = await step("updateOrganizerFormDraft", "owner", {...at, formId, expectedRevision: form.draftRevision, definition});
  await step("publishOrganizerForm", "owner", {...at, formId, expectedRevision: drafted.form.draftRevision});
  const {activeVersionId: versionId} = (await t.db.doc(`organizerForms/${formId}`).get()).data();
  await step("configureEventAssignmentFeatures", "owner", {eventId, expectedRevision: 0, requestId: newId("rules"), rules: [{featureId: "taste", formId, versionId, questionId: taste.questionId, transformVersion: 1,
    kind: "category", mode: "preferSimilar", weight: 10, optionIds: options.map(({optionId}) => optionId)}]});

  const draft = await step("beginOrganizerFormResponse", "guest", {publicFormId, sourceToken: null, requestId: newId("begin-answers")});
  const on = {draftId: draft.draftId, draftToken: draft.draftToken ?? null};
  const saved = await step("saveOrganizerFormResponseDraft", "guest", {...on, expectedRevision: draft.revision, consentAccepted: true,
    answers: {[name.questionId]: "Sample Guest", [phone.questionId]: PHONES.guest, [why.questionId]: "To meet people", [taste.questionId]: "Board games"}});
  await step("submitOrganizerFormResponse", "guest", {...on, expectedRevision: saved.revision, requestId: newId("submit-answers")});
  return {formId, featureId: "taste"};
}
