import assert from "node:assert/strict";
import test from "node:test";
import {FakeFirestore} from "../../../platform/testing/programFirestore";
import {
  upsertOrganizerMomentHandler,
  type MomentCallablesDeps,
} from "./momentCallables";
import {MOMENT_RUNS_COLLECTION, MOMENTS_COLLECTION} from "./momentDocuments";
import {planAnchorFor, type MomentDefinition} from "./momentModel";
import {
  reconcileOrganizerMomentView,
  tallyRuns,
} from "./organizerMomentViews";

const NOW = 1_000_000;

const deps = (db: FakeFirestore): MomentCallablesDeps => ({
  firestore: () => db as never,
  nowMillis: () => NOW,
  authorizeManage: async () => undefined,
});

const payload = (scope: Record<string, string>) => ({
  scope, name: "Sangeet starts soon",
  initiation: {kind: "scheduled", atMillis: 5_000_000},
  sense: "audience",
  audience: scope.kind === "event" ?
    {kind: "eventParticipants", statuses: ["signedUp"]} :
    {kind: "households", rsvpPendingOnly: false},
  action: scope.kind === "event" ?
    {kind: "push", notificationType: "eventReminder",
      preferenceKey: "eventReminders"} :
    {kind: "sendTemplate", connectionId: "conn1", templateId: "tpl",
      variables: {}},
});

test("runs tally sends of dispatched runs and the earliest planned run",
  () => {
    assert.deepEqual(tallyRuns([
      {status: "dispatched", sent: 3},
      {status: "dispatched", sent: 2,
        suppressed: {hostConfirmation: 2, noConsent: 1}},
      {status: "failed", sent: 9},
      {status: "superseded", dueAtMillis: 4_000},
      {status: "planned", dueAtMillis: 9_000},
      {status: "planned", dueAtMillis: 7_000},
    ]), {sent: 5, unconfirmed: 2, nextDueAtMillis: 7_000});
  });

test("anchors default from the initiation when none is stored", () => {
  const anchor = (initiation: MomentDefinition["initiation"],
    stored?: MomentDefinition["anchor"]) =>
    planAnchorFor({initiation, anchor: stored} as MomentDefinition);
  const scheduled = {kind: "scheduled", atMillis: 5_000} as const;
  assert.deepEqual([
    anchor({kind: "anchored", anchorKind: "functionStart",
      anchorId: "sangeet", offsetMinutes: -60}),
    anchor({kind: "anchored", anchorKind: "travelLegTime",
      anchorId: null, offsetMinutes: -120}),
    anchor(scheduled),
    anchor(scheduled, {kind: "flight", id: "leg1"}),
  ], [
    {kind: "function", id: "sangeet"},
    {kind: "flight", id: null},
    {kind: "date", id: null},
    {kind: "flight", id: "leg1"},
  ]);
});

test("a moment row is the moment and its plan, without the board state",
  async () => {
    const db = new FakeFirestore({});
    const {moment} = await upsertOrganizerMomentHandler(deps(db), {
      actorUid: "mgr", payload: payload({kind: "program", programId: "prog"}),
    });
    db.setDoc(`${MOMENT_RUNS_COLLECTION}/r1`, {momentId: moment.momentId,
      status: "dispatched", sent: 4});
    db.setDoc(`${MOMENT_RUNS_COLLECTION}/r2`, {momentId: moment.momentId,
      status: "planned", dueAtMillis: 8_000});
    await reconcileOrganizerMomentView(db as never, moment.momentId);
    const view = db.getDoc(`organizerMomentViews/${moment.momentId}`) as
      Record<string, unknown>;
    assert.deepEqual(view.moment, {
      momentId: moment.momentId, name: "Sangeet starts soon",
      scope: {kind: "program", eventId: null, programId: "prog",
        organizerId: null},
      initiation: {kind: "scheduled", atMillis: 5_000_000, anchorKind: null,
        anchorId: null, offsetMinutes: null, offsetDays: null,
        offsetMonths: null, triggerKind: null, functionId: null},
      sense: "audience",
      audience: {kind: "households", rsvpPendingOnly: false},
      action: {kind: "sendTemplate", connectionId: "conn1",
        templateId: "tpl", variables: {}},
      status: "draft", approval: null, origin: "organizer", revision: 1});
    // A draft has nothing planned to show; the sends still count.
    assert.deepEqual(view.plan, {anchor: {kind: "date", id: null},
      sentCount: 4,
      unconfirmedCount: 0, nextRunAtMillis: null});
    assert.equal(view.scopeKind, "program");
    assert.equal(view.programId, "prog");
    assert.equal(view.eventId, null);
  });

test("an event moment names its event; an armed moment its next run",
  async () => {
    const db = new FakeFirestore({});
    const {moment} = await upsertOrganizerMomentHandler(deps(db), {
      actorUid: "mgr", payload: payload({kind: "event", eventId: "ev1"}),
    });
    db.updateDoc(`${MOMENTS_COLLECTION}/${moment.momentId}`,
      {status: "armed", approval: {approvedByUid: "mgr",
        approvedAtMillis: NOW}});
    db.setDoc(`${MOMENT_RUNS_COLLECTION}/r1`, {momentId: moment.momentId,
      status: "planned", dueAtMillis: 8_000});
    await reconcileOrganizerMomentView(db as never, moment.momentId);
    const view = db.getDoc(`organizerMomentViews/${moment.momentId}`) as
      Record<string, unknown>;
    assert.equal(view.scopeKind, "event");
    assert.equal(view.eventId, "ev1");
    assert.equal(view.programId, null);
    assert.equal((view.plan as {nextRunAtMillis: number}).nextRunAtMillis,
      8_000);
    db.deleteDoc(`${MOMENTS_COLLECTION}/${moment.momentId}`);
    await reconcileOrganizerMomentView(db as never, moment.momentId);
    assert.equal(db.getDoc(`organizerMomentViews/${moment.momentId}`),
      undefined);
  });

test("organiser-scope automation moments get no row", async () => {
  const db = new FakeFirestore({
    [`${MOMENTS_COLLECTION}/auto1`]: {momentId: "auto1",
      scope: {kind: "organizer", organizerId: "org-1"},
      scopeKind: "organizer", scopeId: "org-1", name: "Companion",
      initiation: {kind: "scheduled", atMillis: 5_000},
      sense: "audience",
      audience: {kind: "households", rsvpPendingOnly: false},
      action: {kind: "push", notificationType: "programUpdate",
        preferenceKey: "programUpdates"},
      status: "armed", approval: null, origin: "automation", revision: 1},
  });
  await reconcileOrganizerMomentView(db as never, "auto1");
  assert.equal(db.getDoc("organizerMomentViews/auto1"), undefined);
});
