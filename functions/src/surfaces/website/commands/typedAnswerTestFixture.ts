import {Timestamp} from "firebase-admin/firestore";
import {type FakeData, FakeFirestore} from
  "../../../platform/testing/fakeFirestore";

// One event that groups by a college question where guests can type their own
// answer. The assistant's lookup and its sorting command are tested on it.

const stamp = Timestamp.fromMillis(1000);

const guest = (id: string, answer: string, optedOut = false):
  Record<string, FakeData> => ({
  [`eventBookings/event-1_${id}`]: {eventId: "event-1", uid: id,
    status: "signedUp"},
  [`organizerFormResponses/${id}`]: {organizerId: "org-1",
    formId: "form-1", versionId: "version-1", status: "submitted",
    respondentUid: id, identityKind: "phoneVerified",
    identity: {phoneE164: "+919900001111", displayName: `Name of ${id}`},
    withdrawnAt: null, submittedAt: stamp, answers: {college: answer},
    groupingChoices: {optedOut, allowedQuestionIds: []}},
});

/** host-1 owns org-1; events-only can't read guests' answers. */
export function typedAnswerFixture(): FakeFirestore {
  return new FakeFirestore({
    "organizers/org-1": {hostUserId: "host-1", ownerUserId: "host-1",
      hostUserIds: ["host-1", "events-only"], hostProfiles: [],
      hostPermissions: {"events-only": ["events"]}},
    "events/event-1": {organizerId: "org-1", status: "active",
      name: "Saturday build night", endTime: Timestamp.fromMillis(5000)},
    "eventSuccessPlans/event-1": {eventId: "event-1", organizerId: "org-1",
      status: "setup", structureConfig: {topology: "set"},
      assignmentFeatureRevision: 3,
      assignmentFeatureRules: [{featureId: "feature-1", formId: "form-1",
        versionId: "version-1", questionId: "college", transformVersion: 1,
        kind: "category", mode: "preferDifferent", weight: 5,
        optionIds: ["north", "south"]}]},
    "organizerForms/form-1": {organizerId: "org-1", title: "Sign up",
      activeVersionId: "version-1"},
    "organizerFormVersions/version-1": {organizerId: "org-1",
      formId: "form-1", publishedAt: stamp,
      definition: {sections: [{questions: [{questionId: "college",
        label: "Which college?", privacyClass: "organizerCustom",
        canonicalFieldId: null, usedForGrouping: true, allowsOther: true,
        kind: "singleChoice", options: [
          {optionId: "north", label: "North College", value: "north"},
          {optionId: "south", label: "South College", value: "south"},
        ]}]}]}},
    ...guest("guest-1", "north clg"), ...guest("guest-2", "North clg."),
    ...guest("guest-3", "Lakeside"), ...guest("guest-4", "south"),
    ...guest("guest-5", "Call 98000 00021"),
    ...guest("guest-6", "Secret school", true),
  });
}
