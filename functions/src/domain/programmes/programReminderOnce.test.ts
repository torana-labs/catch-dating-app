import {seedWorkspaceFieldAssertions} from
  "./workspaces/workspaceFieldFixture";
import assert from "node:assert/strict";
import test from "node:test";
import type {Firestore} from "firebase-admin/firestore";
import {FakeFirestore} from "../../platform/testing/programFirestore";
import type {AnchorFacts, MomentAction, MomentDefinition,
  RunRecord} from "../messaging/moments/momentModel";
import type {ResolvedRecipient} from "../messaging/moments/momentDocuments";
import {deliverProgramReminder} from "./programReminderDelivery";

const NOW = 1_000_000;

/** 7 pm in Udaipur, the evening the Sangeet is first planned for. */
const EVENING = Date.parse("2027-02-12T19:00:00+05:30");
const HOUR = 3_600_000;

/** The cars message as the Host app saves it. */
const cars: MomentDefinition = {
  momentId: "cars",
  scope: {kind: "program", programId: "prog"},
  name: "Cars for Sangeet",
  initiation: {kind: "anchored", anchorKind: "functionStart",
    anchorId: "sangeet", offsetMinutes: -30},
  sense: "audience",
  audience: {kind: "functionGuests", functionId: "sangeet",
    rsvp: ["attending"], householdDedupe: true, travelTimeLead: true},
  action: {kind: "sendTemplate", connectionId: "conn1",
    templateId: "program_transport_ready", variables: {}},
  status: "armed",
  approval: {approvedByUid: "mgr", approvedAtMillis: 1},
  origin: "organizer",
  revision: 3,
};

/** A run as the planner names it: by function revision and due time. */
function runAt(due: number, revision = 1, momentId = "cars"): RunRecord {
  return {runId: `${momentId}_${revision}_${due}`, momentId,
    dueAtMillis: due, nominalDueAtMillis: due, occurrenceVersion: 2,
    anchorRevision: revision, status: "planned"};
}

const facts: AnchorFacts = {
  scope: {startsAtMillis: NOW + 90 * 86_400_000, endsAtMillis: null,
    rsvpDeadlineAtMillis: null, revision: 1, messagingEnabled: true,
    cancelled: false, organizerId: "org-1"},
  functions: {}, travelLegs: {},
};

/** The facts once the Sangeet starts at this time. */
function startingAt(startsAtMillis: number): AnchorFacts {
  return {...facts, functions: {sangeet: {startsAtMillis,
    endsAtMillis: startsAtMillis + 3 * HOUR, revision: 1,
    cancelled: false}}};
}

const recipient: ResolvedRecipient = {
  recipientKey: "household:hh1",
  endpoint: {kind: "phone", e164: "+911234567001"},
  householdId: "hh1",
};

function seedProgram(db: FakeFirestore): void {
  db.setDoc("organizerPrograms/prog", {
    organizerId: "org-1", kind: "wedding", title: "Mehta × Rao",
    status: "active", revision: 2,
  });
  db.setDoc("organizerMoments/cars", {...cars});
  db.setDoc("organizerSenderConnections/conn1", {
    organizerId: "org-1", status: "active", phoneNumberId: "2002",
    wabaId: "1001", secretVersionResource: "sec/1", revision: 2,
  });
  db.setDoc("organizerMessageTemplates/program_transport_ready", {
    organizerId: "org-1", status: "APPROVED", name: "reminder",
    language: "en", parameterBindings: [],
  });
  db.setDoc("programHouseholds/hh1", {
    programId: "prog", organizerId: "org-1", label: "Sharma",
    primaryPhoneE164: "+911234567001", memberGuestIds: ["g1"],
    messagingConsent: {granted: true}, revision: 4,
  });
  const acquired = seedWorkspaceFieldAssertions(Object.fromEntries(db.docs));
  for (const [path, doc] of Object.entries(acquired)) db.setDoc(path, doc);
}

function sender(db: FakeFirestore, connected = true) {
  const sent: string[] = [];
  const send = (run: RunRecord, moment = cars, at = facts) => {
    db.setDoc(`organizerMoments/${moment.momentId}`, {...moment});
    return deliverProgramReminder({
      db: db as unknown as Firestore, moment, run, facts: at, recipient,
      action: moment.action as Extract<MomentAction, {kind: "sendTemplate"}>,
      provider: {sendTemplate: async () => {
        sent.push(run.runId);
        return {providerMessageId: `wamid-${sent.length}`};
      }},
      credentials: {accessBound: async () => {
        if (!connected) throw new Error("no access");
        return "token-1";
      }},
      now: () => NOW,
    });
  };
  return {sent, send};
}

test("moving a function's time never sends its guests cars twice",
  async () => {
    const db = new FakeFirestore({});
    seedProgram(db);
    const {sent, send} = sender(db);
    assert.equal((await send(runAt(NOW))).kind, "sent");
    // The planner moves the function an hour, then changes the lead.
    assert.deepEqual(await send(runAt(NOW + 3_600_000, 2)),
      {kind: "suppressed", reason: "superseded"});
    assert.deepEqual(await send(runAt(NOW + 1_800_000, 2),
      {...cars, revision: 5, initiation: {kind: "anchored",
        anchorKind: "functionStart", anchorId: "sangeet",
        offsetMinutes: -60}}),
    {kind: "suppressed", reason: "superseded"});
    // A second cars message for the same function is the same news.
    assert.deepEqual(await send(runAt(NOW, 1, "cars2"),
      {...cars, momentId: "cars2"}),
    {kind: "suppressed", reason: "superseded"});
    assert.deepEqual(sent, [runAt(NOW).runId]);
  });

test("a function moved to the next day sends its cars again", async () => {
  const db = new FakeFirestore({});
  seedProgram(db);
  const {sent, send} = sender(db);
  const at = (start: number, revision: number) =>
    send(runAt(start - HOUR / 2, revision), cars, startingAt(start));
  const again = {kind: "suppressed", reason: "superseded"};
  assert.equal((await at(EVENING, 1)).kind, "sent");
  // An hour later, then past midnight: still the same evening's cars.
  assert.deepEqual(await at(EVENING + HOUR, 2), again);
  assert.deepEqual(await at(EVENING + 6 * HOUR, 3), again);
  // The next day guests need to hear it on the day.
  assert.equal((await at(EVENING + 24 * HOUR, 4)).kind, "sent");
  assert.deepEqual(await at(EVENING + 25 * HOUR, 5), again);
  assert.equal(sent.length, 2);
});

test("another function's cars still go out", async () => {
  const db = new FakeFirestore({});
  seedProgram(db);
  const {sent, send} = sender(db);
  await send(runAt(NOW));
  assert.equal((await send(runAt(NOW, 1, "haldi"), {...cars,
    momentId: "haldi",
    initiation: {kind: "anchored", anchorKind: "functionStart",
      anchorId: "haldi", offsetMinutes: -30},
    audience: {kind: "functionGuests", functionId: "haldi",
      rsvp: ["attending"], householdDedupe: true, travelTimeLead: true},
  })).kind, "sent");
  assert.equal(sent.length, 2);
});

test("cars that never left can still go at the new time", async () => {
  const db = new FakeFirestore({});
  seedProgram(db);
  const connection = db.docs.get("organizerSenderConnections/conn1")!;
  db.setDoc("organizerSenderConnections/conn1",
    {...connection, status: "disconnected"});
  const {sent, send} = sender(db);
  assert.notEqual((await send(runAt(NOW))).kind, "sent");
  db.setDoc("organizerSenderConnections/conn1", connection);
  const moved = runAt(NOW + 3_600_000, 2);
  assert.equal((await send(moved)).kind, "sent");
  // A retry of the run that sent it waits for the receipt, never resends.
  await send(moved);
  assert.deepEqual(sent, [moved.runId]);
});

test("a message held back before a pause goes out after it, once",
  async () => {
    const db = new FakeFirestore({});
    seedProgram(db);
    const connection = db.docs.get("organizerSenderConnections/conn1")!;
    db.setDoc("organizerSenderConnections/conn1",
      {...connection, status: "disconnected"});
    const {sent, send} = sender(db);
    assert.notEqual((await send(runAt(NOW))).kind, "sent");
    db.setDoc("organizerSenderConnections/conn1", connection);
    // Pausing and resuming keeps the run and raises the moment's revision.
    const resumed = {...cars, revision: cars.revision + 2};
    assert.equal((await send(runAt(NOW), resumed)).kind, "sent");
    assert.deepEqual(await send(runAt(NOW),
      {...resumed, revision: resumed.revision + 2}),
    {kind: "suppressed", reason: "superseded"});
    assert.deepEqual(sent, [runAt(NOW).runId]);
  });

test("other messages repeat for a new time, not for an edit", async () => {
  const db = new FakeFirestore({});
  seedProgram(db);
  db.setDoc("organizerMessageTemplates/tpl1", {
    organizerId: "org-1", status: "APPROVED", name: "reminder",
    language: "en", parameterBindings: [],
  });
  const reminder: MomentDefinition = {...cars, momentId: "ready",
    action: {kind: "sendTemplate", connectionId: "conn1",
      templateId: "tpl1", variables: {}}};
  const {sent, send} = sender(db);
  assert.equal((await send(runAt(NOW, 1, "ready"), reminder)).kind, "sent");
  // Fixing a typo in the function keeps the time.
  assert.deepEqual(await send(runAt(NOW, 2, "ready"), reminder),
    {kind: "suppressed", reason: "superseded"});
  const later = runAt(NOW + 3_600_000, 3, "ready");
  assert.equal((await send(later, reminder)).kind, "sent");
  assert.deepEqual(sent, [runAt(NOW, 1, "ready").runId, later.runId]);
});
