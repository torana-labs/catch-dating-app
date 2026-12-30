import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {AudienceTestStore} from "../../audience/organizerAudienceTestStore";
import {configureEventAssignmentFeaturesHandler} from
  "./assignmentFeatureActions";
import {generateEventSuccessPodsHandler} from "./generateEventSuccessPods";
import {generateEventSuccessRotationsHandler} from
  "./generateEventSuccessRotations";
import {groupingRuleResults} from "./groupingResults";
import {seededRecords, seededRecord} from
  "../../../platform/testing/storedRecord";

// Guests here signed up on the web: they have an attendee record and a phone
// check, and no Catch profile or booking.

const start = Timestamp.fromMillis(Date.UTC(2027, 0, 9, 8));
const end = Timestamp.fromMillis(Date.UTC(2027, 0, 9, 9));
const TAG = "a".repeat(32);

interface Guest {
  uid: string;
  college?: "north" | "south";
  choices?: {optedOut: boolean; allowedQuestionIds: string[]} | null;
  contact?: {tagIds?: string[]; firstAttendedAt?: Timestamp};
}

const rule = {featureId: "college", formId: "form", versionId: "version",
  questionId: "college", transformVersion: 1, kind: "category",
  mode: "preferDifferent", weight: 3, optionIds: ["north", "south"]};
const teams = {unitKind: "teams", unitSize: 2, unitCount: 2};
const courts = {unitKind: "pairs", unitSize: 2, topology: "sequence",
  rotationIntervalMinutes: 30, resourceCapacity: {concurrentUnits: 2,
    resourceLabelId: "court", seatsPerUnit: null}};

function event(guests: Guest[], plan: object = {}) {
  const docs: Record<string, object> = seededRecords({
    "events/event": {organizerId: "org", status: "active", startTime: start,
      endTime: end, eventFormat: {version: 1, activityKind: "pickleball",
        interactionModel: "pairedRotations"}},
    "organizers/org": {hostUserId: "host", hostUserIds: [], hostProfiles: []},
    "eventSuccessPlans/event": {eventId: "event", organizerId: "org",
      status: "setup", selectedModuleIds: ["micro_pods", "guided_rotations"],
      liveControlRevision: 0, publishedRotationRoundIndex: -1,
      assignmentFeatureRules: [rule], assignmentFeatureRevision: 1,
      assignmentFeatureConfigHash: "a".repeat(64), structureConfig: teams, ...plan},
    "organizerFormVersions/version": {organizerId: "org", formId: "form",
      definition: {sections: [{questions: [{questionId: "college",
        label: "College", kind: "singleChoice", usedForGrouping: true,
        privacyClass: "organizerCustom", canonicalFieldId: null,
        options: ["north", "south"].map((id) =>
          ({optionId: id, value: id, label: id}))}]}]}},
    "organizerContactTagVocabularies/org": {organizerId: "org",
      tags: [{tagId: TAG, label: "Volunteer"}]},
  });
  for (const {uid, college, choices, contact} of guests) {
    docs[`eventRuntimeParticipants/event_${uid}`] = seededRecord(`eventRuntimeParticipants/event_${uid}`, {eventId: "event", uid,
      accessStatus: "ready", eventAttendeeId: `attendee_${uid}`,
      runtimeProfile: {displayName: uid, gender: null,
        interestedInGenders: [], relationshipGoal: null, dateOfBirth: null,
        paceBand: null, skillBand: null}});
    docs[`eventAttendees/attendee_${uid}`] = seededRecord(`eventAttendees/attendee_${uid}`, {eventId: "event",
      linkedUid: uid, status: "registered", arrivalGroup: null,
      checkedInAt: null});
    if (college) {
      docs[`organizerFormResponses/response_${uid}`] = seededRecord(`organizerFormResponses/response_${uid}`, {organizerId: "org",
        formId: "form", versionId: "version", respondentUid: uid,
        identityKind: "phoneVerified", status: "submitted",
        withdrawnAt: null, submittedAt: start, answers: {college},
        ...(choices === null ? {} : {groupingChoices: choices ??
          {optedOut: false, allowedQuestionIds: []}})});
    }
    if (contact) {
      docs[`organizerContacts/contact_${uid}`] = seededRecord(`organizerContacts/contact_${uid}`, {organizerId: "org",
        linkedUid: uid, manualTagIds: contact.tagIds ?? []});
      docs[`organizerContactTraits/contact_${uid}`] =
        seededRecord(`organizerContactTraits/contact_${uid}`, {firstAttendedAt: contact.firstAttendedAt ?? null});
    }
  }
  const store = new AudienceTestStore(docs as never);
  const deps = {firestore: () => store.asFirestore(), nowMillis: () => 0,
    serverTimestamp: () => start as unknown as FirebaseFirestore.FieldValue,
    checkRateLimit: async () => undefined};
  const request = (data: object) =>
    ({auth: {uid: "host", token: {}}, data}) as CallableRequest<unknown>;
  const partners = (collection: string, moduleId: string) =>
    Object.fromEntries(guests.map(({uid}) => {
      const saved = store.docs[`${collection}/event_${moduleId}_${uid}`];
      const made = (saved?.assignment ?? saved) as
        {peerUids?: string[]; rotationSlots?: Array<{peerUid: string}>} |
        undefined;
      // In the order they meet, for rounds.
      return [uid, made?.rotationSlots?.map((slot) => slot.peerUid) ??
        made?.peerUids ?? []];
    }));
  return {
    store,
    makeTeams: async () => {
      const {ruleResults} = await generateEventSuccessPodsHandler(
        request({eventId: "event"}), deps);
      return {ruleResults,
        with: partners("eventSuccessAssignments", "micro_pods")};
    },
    makeRounds: async () => {
      const {ruleResults} = await generateEventSuccessRotationsHandler(
        request({eventId: "event", expectedRevision: 0}), deps);
      return {ruleResults,
        with: partners("eventSuccessAssignmentDrafts", "guided_rotations")};
    },
    configure: (mode: string) => configureEventAssignmentFeaturesHandler(
      request({eventId: "event", expectedRevision: 1, requestId: "r1",
        rules: [{...rule, mode}]}), {db: () => store.asFirestore(),
        now: () => start, rateLimit: async () => undefined}),
  };
}

const four = (ann: Partial<Guest> = {}): Guest[] => [
  {uid: "ann", college: "north", ...ann}, {uid: "ben", college: "north"},
  {uid: "cam", college: "south"}, {uid: "dee", college: "south"},
];

test("a web guest's college answer decides who they team up with",
  async () => {
    const south = ["cam", "dee"];
    const made = await event(four()).makeTeams();
    assert.ok(south.includes(made.with.ann[0]), JSON.stringify(made.with));
    assert.ok(south.includes(made.with.ben[0]));
    assert.deepEqual(made.ruleResults, [{ruleId: "college",
      summary: "College: 2 of 2 groups are mixed."}]);

    // The same people, with only Ann's and Dee's answers the other way.
    const swapped = four({college: "south"});
    swapped[3].college = "north";
    const again = await event(swapped).makeTeams();
    assert.ok(["ben", "dee"].includes(again.with.ann[0]),
      JSON.stringify(again.with));
    assert.ok(["ben", "dee"].includes(again.with.cam[0]));
  });

test("an answer kept out of groups, or never told about, has no effect",
  async () => {
    const without = await event(four({college: undefined})).makeTeams();
    for (const choices of [{optedOut: true, allowedQuestionIds: []}, null]) {
      for (const college of ["north", "south"] as const) {
        const made = await event(four({college, choices})).makeTeams();
        assert.deepEqual(made, without);
        assert.match(made.ruleResults![0].summary,
          /No answer to use for 1 person\.$/u);
      }
    }
  });

test("two people who blocked each other stay apart whatever the rule wants",
  async () => {
    const blocked = event([{uid: "ann", college: "north"},
      {uid: "ben", college: "north"}, {uid: "cam", college: "south"},
      {uid: "dee", college: "north"}]);
    blocked.store.docs["blocks/b1"] =
      seededRecord("blocks/b1", {blockerUserId: "ann", blockedUserId: "cam"});
    const made = await blocked.makeTeams();
    assert.equal(made.with.ann.includes("cam"), false);
  });

test("one-on-one rounds meet the people the rule asks for first",
  async () => {
    const north = ["ann", "ben"];
    const mixed = await event(four(), {structureConfig: courts}).makeRounds();
    assert.equal(north.includes(mixed.with.ann[0]), false);
    assert.match(mixed.ruleResults![0].summary, /^College: \d of \d pairs/u);
    const alike = await event(four(), {structureConfig: courts,
      assignmentFeatureRules: [{...rule, mode: "preferSimilar"}],
    }).makeRounds();
    assert.equal(alike.with.ann[0], "ben");
  });

test("one-on-one rounds refuse a rule about whole groups, with the reason",
  async () => {
    const courtsEvent = () => event(four(), {structureConfig: courts});
    await assert.rejects(courtsEvent().configure("balanceAcrossGroups"),
      /alike or people who are different/u);
    assert.equal((await courtsEvent().configure("preferSimilar")).revision, 2);
    await assert.rejects(event(four(), {structureConfig: courts,
      assignmentFeatureRules: [{...rule, mode: "coverAcrossGroups"}],
    }).makeRounds(), /alike or people who are different/u);
  });

const settings = (source: string, key: string, mode: string,
  strength = "strong") => ({
  runSettings: {version: 1, entry: {kind: "person", minMembers: 1,
    maxMembers: 1, placeSolo: true}, progression: {kind: "continuous"},
  result: {kind: "none"},
  rules: [{fact: {source, key}, mode, strength}]},
});

test("a contact tag and past events group people like an answer does",
  async () => {
    const before = Timestamp.fromMillis(start.toMillis() - 9e8);
    const tonight = Timestamp.fromMillis(start.toMillis() + 60_000);
    const guests: Guest[] = [
      {uid: "ann", contact: {tagIds: [TAG], firstAttendedAt: before}},
      {uid: "ben", contact: {tagIds: [TAG], firstAttendedAt: before}},
      {uid: "cam", contact: {firstAttendedAt: tonight}}, {uid: "dee"}];
    for (const [source, key, label] of [["contactTag", TAG, "Volunteer"],
      ["attendance", "returning", "Been before"]]) {
      const split = await event(guests, settings(source, key, "split"))
        .makeTeams();
      assert.notDeepEqual(split.with.ann, ["ben"]);
      assert.equal(split.ruleResults![0].summary,
        `${label}: 2 of 2 groups are mixed.`);
      const together = await event(guests, settings(source, key, "together"))
        .makeTeams();
      assert.deepEqual(together.with.ann, ["ben"]);
      assert.equal(together.ruleResults![0].summary,
        `${label}: 2 of 2 groups are alike.`);
    }
  });

test("one-on-one rounds hold saved rules of any strength to the same limits",
  async () => {
    const saved = (mode: string) => event(four(), {structureConfig: courts,
      ...settings("activity", "skillBand", mode, "medium")});
    await assert.rejects(saved("balance").makeRounds(),
      /alike or people who are different/u);
    assert.match((await saved("together").makeRounds()).ruleResults![0]
      .summary, /^Skill level: Not enough answers to compare\./u);
  });

test("saved run settings choose how a form question counts", async () => {
  const made = await event(four(), settings("form", "college", "together"))
    .makeTeams();
  assert.deepEqual(made.with.ann, ["ben"]);
});

test("a result reads as a sentence, however many there are", () => {
  const category = (value: string) => ({kind: "category" as const, value});
  const say = (groups: string[][], values: Record<string, string>) =>
    groupingRuleResults({groups, guestUids: ["a", "b", "c", "d"],
      noun: {one: "group", many: "groups"}, rules: [{ruleId: "r",
        label: "College", mode: "preferDifferent",
        valuesByUid: new Map(Object.entries(values).map(([uid, value]) =>
          [uid, category(value)]))}]})[0].summary;
  assert.equal(say([["a", "b"], ["c", "d"]], {a: "n", b: "s", c: "n",
    d: "n"}), "College: 1 of 2 groups is mixed.");
  assert.equal(say([["a", "b", "c", "d"]], {a: "n", b: "s"}),
    "College: 1 of 1 group is mixed. No answer to use for 2 people.");
  assert.equal(say([["a", "b"]], {a: "n"}),
    "College: Not enough answers to compare. " +
    "No answer to use for 3 people.");
});
