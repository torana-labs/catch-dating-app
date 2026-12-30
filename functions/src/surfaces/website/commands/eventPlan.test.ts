/* eslint-disable max-len */
import {seededRecord} from "../../../platform/testing/storedRecord";
import assert from "node:assert/strict";
import {test} from "node:test";
import type {FakeData} from "../../../platform/testing/fakeFirestore";
import {eventPlanPresets} from "../../../platform/generated/eventPlanPresets";
import {contractValidator} from "../../../platform/testing/contractTestValidators";
import {assignmentFeatureRuleMatchesVersion} from "../../../domain/live/eventSuccess/assignmentFeatureConsent";
import {harness, UID} from "./eventPlanTestFixture";

// The two example prompts, from preview to a public event, and what a plan
// asks for, refuses and offers instead. Every name is made up.

/** "Host a doubles pickleball tournament on Saturday, 9 to 1, 32 players, 4 courts, ₹800 each. Pools, then knockout." */
const TOURNAMENT = {name: "Harbor Lane Doubles", localDate: "2027-01-09", localStartTime: "09:00", durationMinutes: 240,
  activity: "pickleball", venueName: "Harbor Lane Courts", description: "Doubles for every level.", capacity: 32,
  priceMinor: 80000, cancellationPolicy: "standard", startFrom: "tournament", courts: 4};
/** "Host a 24-hour hackathon for 60 students, teams of 4. People can bring a team. Mix colleges, and put a designer on every team. Five minutes each on stage at the end." */
const HACKATHON = {name: "Lantern Build Day", localDate: "2027-01-16", localStartTime: "10:00", durationMinutes: 1440,
  activity: "openActivity", venueName: "Lantern Hall", description: "Build something in a day.", capacity: 60,
  priceMinor: 0, startFrom: "hackathon", questions: [{key: "college", options: ["Northfield", "Eastbrook", "Westlake"]}]};

const plan = (h: ReturnType<typeof harness>, id: string) => h.db.get(`eventSuccessPlans/${id}`) as FakeData;
const forms = (h: ReturnType<typeof harness>) => h.db.children("organizerForms");
/** A person picks the exact place and makes the organizer's page public. */
function finishByHand(h: ReturnType<typeof harness>, eventId: string) {
  const event = h.event(eventId);
  h.db.put(`events/${eventId}`, {...event, meetingLocation: {name: event.meetingPoint, address: "1 Harbor Lane",
    placeId: "place-one", latitude: 18.9, longitude: 72.8, notes: null}, locationDetails: null,
  startingPointLat: 18.9, startingPointLng: 72.8});
  h.db.put("organizers/org-one", seededRecord("organizers/org-one", {...h.db.get("organizers/org-one") as FakeData,
    appVisibility: "discoverable", publicPage: {publishStatus: "published"}}));
}

test("the tournament prompt becomes a plan, and one approval makes it public with booking open", async () => {
  const h = harness();
  const {preview, applied, eventId} = await h.save(TOURNAMENT);
  const shown = preview.result.plan!;
  assert.deepEqual(shown.entry, {kind: "pair", minMembers: 2, maxMembers: 2, placeSolo: true});
  assert.equal(shown.progression.kind, "poolsThenKnockout");
  assert.equal(shown.courts, 4);
  assert.equal(shown.schedule?.entryCount, 16);
  // Four pools of four play 24 matches; quarters, semis, the final and third place make 8 more.
  assert.equal(shown.schedule?.contestCount, 32);
  assert.ok(shown.schedule!.endsAtMillis <= shown.schedule!.startsAtMillis + 240 * 60_000);
  assert.deepEqual(applied.result.plan, shown);
  assert.deepEqual(applied.effects.map(({kind}) => kind), ["draft_event", "draft_plan"]);
  const saved = plan(h, eventId);
  assert.ok(contractValidator("EventSuccessPlanDocument")(saved), JSON.stringify(contractValidator("EventSuccessPlanDocument").errors));
  assert.deepEqual((saved.structureConfig as FakeData).balanceActivityAttributes, ["skillBand"]);
  assert.equal((saved.structureConfig as FakeData).unitKind, "pairs");
  assert.equal((saved.structureConfig as FakeData).rotationIntervalMinutes, null);
  assert.equal(h.event(eventId).publicationState, "private");
  assert.equal(forms(h).length, 0);

  // The page shows what a person still has to do, and refuses until they have.
  const early = await h.approve("preview", eventId);
  assert.deepEqual(early.result.missing, ["organizerVisibility", "venue"]);
  const tooSoon = await h.approve("apply", eventId, {confirm: {commandId: "event.approve-plan", previewHash: early.previewHash}});
  assert.equal(tooSoon.status, "refused");
  assert.equal(h.event(eventId).publicationState, "private");

  finishByHand(h, eventId);
  const noPayments = await h.approve("preview", eventId, {}, {paymentsReady: async () => false});
  assert.deepEqual(noPayments.result.missing, ["payments"]);
  const ready = await h.approve("preview", eventId);
  assert.deepEqual(ready.result.missing, []);
  assert.equal(ready.result.booking, "paid");
  assert.deepEqual(ready.result.plan, shown);
  let opened: FakeData | null = null;
  const answered: unknown[] = [];
  const approved = await h.approve("apply", eventId, {confirm: {commandId: "event.approve-plan", previewHash: ready.previewHash}},
    {openBooking: async (request) => {
      opened = request.data as FakeData;
    }, answerRequests: async (_, uid, event) => {
      answered.push([uid, event]);
    }});
  assert.equal(approved.status, "applied");
  // An assistant's waiting request for this event is answered by it.
  assert.deepEqual(answered, [[UID, {organizerId: "org-one", eventId}]]);
  assert.equal(approved.result.bookingOpen, true);
  assert.equal(opened!.mode, "paid");
  assert.equal(h.event(eventId).publicationState, "published");
  assert.deepEqual(plan(h, eventId).progression, eventPlanPresets.tournament.progression);
});

test("the hackathon prompt asks for the colleges, then saves its teams, form, rules and stage turns", async () => {
  const h = harness();
  const asked = await h.send("preview", {...HACKATHON, questions: undefined});
  assert.equal(asked.status, "needs_input");
  assert.deepEqual(asked.result.reasons, ["question_options_needed"]);
  assert.match(asked.summary.lines[0], /Which college are you at\?/u);
  assert.equal(h.events(), 0);

  const {preview, applied, eventId} = await h.save(HACKATHON);
  const shown = preview.result.plan!;
  assert.equal(shown.schedule?.entryCount, 15);
  assert.equal(shown.schedule?.contestCount, 15);
  // Turns finish with the event: 15 of 5 minutes and 14 changeovers of 2.
  assert.equal(shown.schedule!.endsAtMillis - shown.schedule!.startsAtMillis, 103 * 60_000);
  assert.deepEqual(shown.questions.map(({key, kind, usedForGrouping, allowsOther}) => [key, kind, usedForGrouping, allowsOther]), [
    ["displayName", "shortText", false, false], ["college", "singleChoice", true, true],
    ["major", "singleChoice", false, true], ["role", "singleChoice", true, false]]);
  assert.deepEqual(applied.effects.map(({kind}) => kind), ["draft_event", "draft_form", "draft_plan"]);
  const saved = plan(h, eventId);
  assert.ok(contractValidator("EventSuccessPlanDocument")(saved), JSON.stringify(contractValidator("EventSuccessPlanDocument").errors));
  assert.deepEqual((saved.assignmentFeatureRules as FakeData[]).map(({featureId, mode, weight}) => [featureId, mode, weight]),
    [["college", "preferDifferent", 3], ["role", "coverAcrossGroups", 3]]);
  const [[formId, form]] = forms(h);
  assert.ok(contractValidator("OrganizerFormDocument")(form));
  assert.ok(contractValidator("OrganizerFormDraftDocument")(h.db.get(`organizerFormDrafts/${formId}`)));
  assert.equal((form as FakeData).status, "draft");

  finishByHand(h, eventId);
  const ready = await h.approve("preview", eventId);
  assert.deepEqual(ready.result.missing, []);
  assert.equal(ready.result.booking, "form");
  const approved = await h.approve("apply", eventId, {confirm: {commandId: "event.approve-plan", previewHash: ready.previewHash}});
  assert.equal(approved.status, "applied");
  assert.equal(approved.result.bookingOpen, true);
  assert.equal(h.event(eventId).publicationState, "published");
  assert.equal(h.event(eventId).publicRegistrationEnabled, false);
  const open = h.db.get(`organizerForms/${formId}`) as FakeData;
  assert.equal(open.status, "published");
  const version = h.db.get(`organizerFormVersions/${open.activeVersionId as string}`);
  for (const rule of plan(h, eventId).assignmentFeatureRules as FakeData[]) {
    assert.ok(assignmentFeatureRuleMatchesVersion(rule as never, open.activeVersionId as string, version as never, "org-one"));
  }
});

test("a repeated save or approval never makes a second event, plan or form", async () => {
  const h = harness();
  const preview = await h.send("preview", HACKATHON);
  const once = {idempotencyKey: "plan-retry-key-0001", confirm: {commandId: "event.plan", previewHash: preview.previewHash}};
  const applied = await h.send("apply", HACKATHON, once);
  const replayed = await h.send("apply", HACKATHON, once);
  assert.equal(replayed.status, "replayed");
  assert.deepEqual(replayed.result, applied.result);
  // Someone who may no longer manage it can't read it back either.
  const organizer = h.db.get("organizers/org-one") as FakeData;
  h.db.put("organizers/org-one", {...organizer, hostUserIds: ["owner-uid"]});
  await assert.rejects(h.send("apply", HACKATHON, once), {code: "permission-denied"});
  h.db.put("organizers/org-one", organizer);
  // As if the last write never landed.
  const drop = async (command: string) => {
    for (const [id, data] of h.db.children("commandReceipts")) {
      if (JSON.stringify(data).includes(command)) await h.db.collection("commandReceipts").doc(id).delete();
    }
  };
  await drop("event.plan");
  assert.equal((await h.send("apply", HACKATHON, once)).result.eventId, applied.result.eventId);
  assert.deepEqual([h.events(), h.db.children("eventSuccessPlans").length, forms(h).length], [1, 1, 1]);

  const eventId = applied.result.eventId!;
  finishByHand(h, eventId);
  const ready = await h.approve("preview", eventId);
  const yes = {idempotencyKey: "approve-retry-key-01", confirm: {commandId: "event.approve-plan", previewHash: ready.previewHash}};
  // The form opened, then publishing failed: the same approval finishes.
  await assert.rejects(h.approve("apply", eventId, yes, {publishEvent: async () => {
    throw new Error("unavailable");
  }}), /unavailable/u);
  assert.equal(h.event(eventId).publicationState, "private");
  assert.equal((await h.approve("apply", eventId, yes)).status, "applied");
  assert.equal((await h.approve("apply", eventId, yes)).status, "replayed");
  // The event is public but the receipt was lost: it finishes without publishing again.
  await drop("event.approve-plan");
  assert.equal((await h.approve("apply", eventId, yes, {publishEvent: async () => assert.fail("published twice")})).status, "applied");
  assert.equal(h.db.children("organizerFormVersions").length, 1);
});

test("matches that don't fit are refused with fixes that work", async () => {
  const h = harness();
  const short = {...TOURNAMENT, durationMinutes: 120, courts: 2};
  const refused = await h.send("preview", short);
  assert.equal(refused.status, "refused");
  const [problem] = refused.result.problems;
  assert.equal(problem.reason, "schedule_runs_over");
  assert.ok(problem.fixes.length > 0);
  assert.match(refused.summary.lines.join(" "), /You could: /u);
  for (const {label, input} of problem.fixes) {
    assert.equal((await h.send("preview", {...short, ...input})).status, "previewed", label);
  }
  const turns = await h.send("preview", {...HACKATHON, durationMinutes: 90});
  assert.deepEqual(turns.result.reasons, ["schedule_runs_over"]);
  assert.deepEqual(turns.result.problems[0].fixes[0].input, {progression: {kind: "turns", turnMinutes: 4, changeoverMinutes: 2}});
  assert.equal(h.events(), 0);
});

test("missing facts are asked for, and settings that can't run together are refused", async () => {
  const h = harness();
  const reasons = async (input: FakeData) => (await h.send("preview", input)).result;
  const bare = await h.send("preview", {name: "Harbor Lane Doubles", localDate: "2027-01-09", localStartTime: "09:00", startFrom: "tournament"});
  assert.equal(bare.status, "needs_input");
  assert.deepEqual(bare.result.reasons, ["activity_needed", "duration_needed", "capacity_needed", "courts_needed"]);
  assert.deepEqual((await reasons({...HACKATHON, courts: 3})).reasons, ["courts_not_used"]);
  assert.deepEqual((await reasons({...TOURNAMENT, result: {kind: "judged", minimumMark: 1, maximumMark: 10}})).reasons, ["settings_dont_fit"]);
  assert.deepEqual((await reasons({...TOURNAMENT, rules: [{fact: {source: "form", key: "college"}, mode: "split", strength: "strong"}]})).reasons, ["rule_question_needed"]);
  assert.deepEqual((await reasons({...TOURNAMENT, rules: [{fact: {source: "contactTag", key: "regular"}, mode: "split", strength: "strong"}]})).reasons, ["rule_not_supported"]);
  assert.deepEqual((await reasons({...TOURNAMENT, entry: {kind: "person", minMembers: 1, maxMembers: 1, placeSolo: true}})).reasons, ["rules_need_groups"]);
  assert.deepEqual((await reasons({...TOURNAMENT, capacity: 600})).reasons, ["too_many_entries"]);
  assert.equal(h.events(), 0);
});

test("a preset is only its values: sending them by hand makes the same plan", async () => {
  const h = harness();
  const byName = await h.send("preview", TOURNAMENT);
  const byHand = await h.send("preview", {...TOURNAMENT, ...eventPlanPresets.tournament, startFrom: undefined, questions: undefined});
  assert.equal(byName.previewHash, byHand.previewHash);
});

test("an edit changes only what it names, keeps the host's own form changes, and is checked again", async () => {
  const h = harness();
  const {eventId} = await h.save(HACKATHON);
  const [[formId]] = forms(h);
  const draft = h.db.get(`organizerFormDrafts/${formId}`) as FakeData;
  const definition = structuredClone(draft.definition) as {title: string; sections: Array<{questions: Array<{label: string}>}>};
  definition.title = "Join us at Lantern Hall";
  h.db.put(`organizerFormDrafts/${formId}`, {...draft, definition});
  await h.save({eventId, messages: ["results"]});
  assert.deepEqual(plan(h, eventId).messages, ["results"]);
  assert.equal(((h.db.get(`organizerFormDrafts/${formId}`) as FakeData).definition as FakeData).title, "Join us at Lantern Hall");
  await h.save({eventId, questions: [{key: "college", options: ["Northfield", "Eastbrook"]}, {key: "role", options: ["Designer", "Developer"]}]});
  const after = (h.db.get(`organizerFormDrafts/${formId}`) as FakeData).definition as FakeData;
  assert.equal(after.title, "Join us at Lantern Hall");
  assert.equal((after.sections as FakeData[]).length, 2);
  assert.equal(((plan(h, eventId).assignmentFeatureRules as FakeData[])[0].optionIds as string[]).length, 2);
  const shorter = await h.send("preview", {eventId, durationMinutes: 60});
  assert.deepEqual(shorter.result.reasons, ["schedule_runs_over"]);
  assert.deepEqual((await h.send("preview", {eventId, guestPhotos: true})).result.reasons, ["nothing_to_change"]);
});

test("only a person approves, with the plan they read", async () => {
  const h = harness();
  const {eventId} = await h.save(HACKATHON);
  finishByHand(h, eventId);
  const ready = await h.approve("preview", eventId, {surface: "agent"});
  const confirm = {commandId: "event.approve-plan", previewHash: ready.previewHash};
  await assert.rejects(h.approve("apply", eventId, {surface: "agent", confirm}), /Only the person you work for/u);
  await assert.rejects(h.approve("apply", eventId), /Review the plan/u);
  await h.save({eventId, name: "Lantern Build Weekend"});
  await assert.rejects(h.approve("apply", eventId, {confirm}), /changed since your preview/u);
  assert.equal(h.event(eventId).publicationState, "private");
  assert.equal((await h.approve("preview", "missing")).status, "refused");
});

test("the approval says messages aren't switched on, and a free event with no form opens for booking", async () => {
  const h = harness();
  const hackathon = await h.save(HACKATHON);
  assert.equal(hackathon.preview.result.plan?.messagesOn, false);
  // Every setting has its line, from the date to what is still missing.
  const {lines} = (await h.approve("preview", hackathon.eventId)).summary;
  assert.equal(lines.length, 12);
  assert.match(lines[0], /2027-01-16 at 10:00/u);
  assert.match(lines.join(" "), /aren't switched on yet/u);
  assert.match(lines[11], /Before it can go public/u);
  const {eventId} = await h.save({name: "Harbor Lane Supper", localDate: "2027-01-20", localStartTime: "19:00", durationMinutes: 120,
    activity: "dinner", venueName: "Harbor Table", capacity: 12, priceMinor: 0});
  finishByHand(h, eventId);
  const ready = await h.approve("preview", eventId);
  assert.equal(ready.result.plan, null);
  assert.equal(ready.result.booking, "free");
  await h.approve("apply", eventId, {confirm: {commandId: "event.approve-plan", previewHash: ready.previewHash}});
  assert.equal(h.event(eventId).publicRegistrationMode, "free");
});

test("the longest plan still fits its receipt", async () => {
  const h = harness();
  const choices = Array.from({length: 12}, (_, index) => `${"c".repeat(50)} ${index}`);
  const {applied} = await h.save({...HACKATHON, name: "n".repeat(100), description: "d".repeat(2000), venueName: "v".repeat(100),
    questions: [{key: "college", options: choices}, ...Array.from({length: 10}, (_, index) =>
      ({key: `extra${index}`, label: `${"q".repeat(90)} ${index}`, kind: "singleChoice", options: choices}))]});
  assert.equal(applied.status, "applied");
});
