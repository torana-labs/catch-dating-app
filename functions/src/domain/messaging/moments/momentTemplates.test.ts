import assert from "node:assert/strict";
import test from "node:test";
import {
  evaluateCondition,
  travelOccurrenceId,
  type TravelLegEvent,
} from "./momentConditions";
import {planRun, resolveFireDisposition} from "./momentPlanning";
import {
  flightDisruptionAlert,
  lateArrivalGateAlert,
  transportReadyNotice,
} from "./momentTemplates";
import type {AnchorFacts} from "./momentModel";

const facts: AnchorFacts = {
  scope: {
    startsAtMillis: 1_000_000,
    endsAtMillis: null,
    cancelled: false,
    rsvpDeadlineAtMillis: 100_000_000,
    revision: 3,
    messagingEnabled: true,
  },
  functions: {
    sangeet: {
      startsAtMillis: 10_000_000,
      endsAtMillis: 10_400_000,
      revision: 7,
      cancelled: false,
    },
    haldi: {
      startsAtMillis: 1_500_000,
      endsAtMillis: 1_800_000,
      revision: 2,
      cancelled: true,
    },
  },
  travelLegs: {
    udrT1: {atMillis: 1_700_000, revision: 4},
  },
};

const armedBy = {approvedByUid: "mgr", approvedAtMillis: 1} as const;

const sangeet = {
  programId: "prog",
  functionId: "sangeet",
  name: "Sangeet",
};
const haldi = {
  programId: "prog",
  functionId: "haldi",
  cancelled: true,
};

test("function-scoped factories omit cancelled functions", () => {
  assert.equal(lateArrivalGateAlert(haldi), null);
  assert.equal(transportReadyNotice({
    programId: "prog", legId: "udrT1", functionId: "haldi",
    functionCancelled: true,
  }, {connectionId: "conn1"}), null);
  assert.equal(flightDisruptionAlert({
    programId: "prog", legId: "leg9", functionId: "haldi",
    functionCancelled: true,
  }), null);
});

test("transportReadyNotice anchors the departure and its guests", () => {
  const moment = transportReadyNotice({
    programId: "prog", legId: "udrT1", name: "Airport shuttle",
    functionId: "sangeet",
  }, {connectionId: "conn1", armedBy});
  assert.ok(moment);
  assert.equal(moment.momentId, "prog_udrT1_transport_ready");
  assert.equal(moment.name, "Airport shuttle transport ready");
  assert.deepEqual(moment.initiation, {
    kind: "anchored", anchorKind: "travelLegTime",
    anchorId: "udrT1", offsetMinutes: 0,
  });
  assert.deepEqual(moment.audience, {
    kind: "functionGuests", functionId: "sangeet", rsvp: ["attending"],
    householdDedupe: true, travelTimeLead: false,
  });
  assert.deepEqual(moment.action, {
    kind: "sendTemplate", connectionId: "conn1",
    templateId: "program_transport_ready",
    variables: {
      programId: "prog", legId: "udrT1",
      legName: "Airport shuttle", functionId: "sangeet",
    },
  });
  const result = planRun(moment, facts, 0);
  assert.deepEqual(result.kind === "planned" && result.run, {
    runId: "prog_udrT1_transport_ready_4_1700000",
    momentId: "prog_udrT1_transport_ready",
    dueAtMillis: 1_700_000,
    nominalDueAtMillis: 1_700_000,
    expiresAtMillis: 1_700_000,
    occurrenceVersion: 2,
    anchorRevision: 4,
    status: "planned",
  });
});

test("transportReadyNotice without a function falls back to households", () => {
  const moment = transportReadyNotice(
    {programId: "prog", legId: "udrT1"},
    {connectionId: "conn1"});
  assert.ok(moment);
  assert.deepEqual(moment.audience,
    {kind: "households", rsvpPendingOnly: false});
  const scoped = transportReadyNotice({
    programId: "prog", legId: "udrT1", functionId: "sangeet",
  }, {
    connectionId: "conn1", armedBy, offsetMinutes: -10,
    audience: {kind: "staffDuty", duty: "driverDesk", scopeIds: ["udrT1"]},
  });
  assert.ok(scoped);
  assert.deepEqual(scoped.audience,
    {kind: "staffDuty", duty: "driverDesk", scopeIds: ["udrT1"]});
  const result = planRun(scoped, facts, 0);
  assert.equal(result.kind, "planned");
  if (result.kind === "planned") {
    assert.equal(result.run.dueAtMillis, 1_100_000);
  }
});

test("lateArrivalGateAlert routes staffAttention to the gate duty", () => {
  const moment = lateArrivalGateAlert(sangeet, {armedBy});
  assert.ok(moment);
  assert.equal(moment.momentId, "prog_sangeet_late_arrival_gate_alert");
  assert.deepEqual(moment.initiation, {
    kind: "triggered", triggerKind: "lateArrivalAtHotel",
    functionId: "sangeet",
  });
  assert.deepEqual(moment.audience, {
    kind: "staffDuty", duty: "functionCheckIn", scopeIds: ["sangeet"],
  });
  assert.deepEqual(moment.action, {
    kind: "staffAttention", duty: "functionCheckIn", severity: "warning",
    titleTemplate: "Late arrival at hotel — escort to Sangeet",
  });
  const arrived: TravelLegEvent = {
    kind: "travelLegReadinessChanged", legId: "leg1", programId: "prog",
    previousReadiness: "enRoute", readiness: "arrived",
    source: "programTravelLegs", eventId: "event-1",
    observedAtMillis: 10_100_000,
  };
  const result = evaluateCondition(moment, arrived, facts, 10_100_000);
  assert.deepEqual(result.kind === "fire" && result.run, {
    runId: travelOccurrenceId(moment, arrived),
    momentId: "prog_sangeet_late_arrival_gate_alert",
    dueAtMillis: 10_100_000,
    anchorRevision: 7,
    status: "planned",
    targetFunctionId: "sangeet",
    subjectId: "leg1",
  });
});

test("flightDisruptionAlert escalates to the dispatcher as urgent", () => {
  const moment = flightDisruptionAlert(
    {programId: "prog", legId: "leg9", name: "DEL-UDR leg"}, {armedBy});
  assert.ok(moment);
  assert.equal(moment.momentId, "prog_leg9_flight_disruption_alert");
  assert.deepEqual(moment.initiation, {
    kind: "triggered", triggerKind: "flightDisrupted",
    functionId: null,
  });
  assert.deepEqual(moment.audience, {
    kind: "staffDuty", duty: "transportDispatcher", scopeIds: null,
  });
  assert.deepEqual(moment.action, {
    kind: "staffAttention", duty: "transportDispatcher",
    severity: "urgent",
    titleTemplate: "Flight disruption on DEL-UDR leg — rework transport",
  });
  const disrupted: TravelLegEvent = {
    kind: "travelLegFlightStatusChanged", legId: "leg9",
    programId: "prog", previousFlightStatus: "delayed",
    flightStatus: "cancelled", source: "programTravelLegs",
    eventId: "event-1", observedAtMillis: 2_100_000,
  };
  const result = evaluateCondition(moment, disrupted, facts, 2_100_000);
  assert.equal(result.kind, "fire");
  if (result.kind === "fire") {
    assert.equal(result.run.runId,
      travelOccurrenceId(moment, disrupted));
    assert.equal(result.run.anchorRevision, 0);
    assert.equal(result.run.targetFunctionId, undefined);
  }
});

test("flightDisruptionAlert carries function context when supplied", () => {
  const moment = flightDisruptionAlert(
    {programId: "prog", legId: "leg9", functionId: "sangeet"}, {armedBy});
  assert.ok(moment);
  assert.deepEqual(moment.initiation, {
    kind: "triggered", triggerKind: "flightDisrupted",
    functionId: "sangeet",
  });
  const disrupted: TravelLegEvent = {
    kind: "travelLegFlightStatusChanged", legId: "leg9",
    programId: "prog", previousFlightStatus: "scheduled",
    flightStatus: "diverted", source: "programTravelLegs",
    eventId: "event-1", observedAtMillis: 2_100_000,
  };
  const result = evaluateCondition(moment, disrupted, facts, 2_100_000);
  assert.equal(result.kind, "fire");
  if (result.kind === "fire") {
    assert.equal(result.run.anchorRevision, 7);
    assert.equal(result.run.targetFunctionId, "sangeet");
  }
});

test("options override offsets, audience, templates and status", () => {
  const moment = transportReadyNotice(
    {programId: "prog", legId: "udrT1", functionId: "sangeet"}, {
      connectionId: "conn2",
      offsetMinutes: -30,
      templateId: "tpl_custom",
      variables: {legName: "The big bus", extra: "x"},
      audience: {kind: "households", rsvpPendingOnly: true},
      name: "Custom notice",
    });
  assert.ok(moment);
  assert.equal(moment.status, "draft");
  assert.equal(moment.approval, null);
  assert.equal(moment.name, "Custom notice");
  assert.deepEqual(moment.action, {
    kind: "sendTemplate", connectionId: "conn2", templateId: "tpl_custom",
    variables: {
      programId: "prog", legId: "udrT1", functionId: "sangeet",
      legName: "The big bus", extra: "x",
    },
  });
  assert.deepEqual(moment.audience,
    {kind: "households", rsvpPendingOnly: true});
  // A draft template output is well-formed but never plans.
  assert.deepEqual(planRun(moment, facts, 0),
    {kind: "unplannable", reason: "notArmed"});
  const alert = lateArrivalGateAlert(sangeet, {
    duty: "lobbyHost", severity: "info", titleTemplate: "Ping",
    scopeIds: null,
  });
  assert.ok(alert);
  assert.deepEqual(alert.audience,
    {kind: "staffDuty", duty: "lobbyHost", scopeIds: null});
  assert.deepEqual(alert.action, {
    kind: "staffAttention", duty: "lobbyHost", severity: "info",
    titleTemplate: "Ping",
  });
});

test("produced moments pass the fire-time disposition checks", () => {
  const reminder = transportReadyNotice(
    {programId: "prog", legId: "udrT1", functionId: "sangeet"},
    {connectionId: "conn1", armedBy});
  assert.ok(reminder);
  const planned = planRun(reminder, facts, 0);
  assert.equal(planned.kind, "planned");
  if (planned.kind !== "planned") return;
  assert.equal(
    resolveFireDisposition(planned.run, reminder, facts), "dispatch");
  const silent: AnchorFacts = {...facts, scope: {...facts.scope,
    messagingEnabled: false}};
  assert.equal(
    resolveFireDisposition(planned.run, reminder, silent),
    "skip:messagingDisabled");
  // staffAttention alerts still dispatch while messaging is disabled.
  const gate = lateArrivalGateAlert(sangeet, {armedBy});
  assert.ok(gate);
  assert.equal(
    resolveFireDisposition(planned.run, gate, silent), "dispatch");
});

test("factories are deterministic across calls", () => {
  const leg = {programId: "prog", legId: "leg9"};
  assert.deepEqual(
    transportReadyNotice(leg, {connectionId: "conn1"}),
    transportReadyNotice(leg, {connectionId: "conn1"}));
  assert.deepEqual(flightDisruptionAlert(leg), flightDisruptionAlert(leg));
  assert.notEqual(
    transportReadyNotice({programId: "prog", legId: "other"},
      {connectionId: "conn1"})?.momentId,
    transportReadyNotice(leg, {connectionId: "conn1"})?.momentId);
});

test("factories reject blank ids and fractional offsets", () => {
  const leg = {programId: "prog", legId: "udrT1"};
  assert.throws(() => transportReadyNotice(leg,
    {connectionId: "  "}), RangeError);
  assert.throws(() => transportReadyNotice(leg,
    {connectionId: "conn1", offsetMinutes: 1.5}), RangeError);
  assert.throws(() => transportReadyNotice(leg,
    {connectionId: "conn1", offsetMinutes: NaN}), RangeError);
  assert.throws(() => transportReadyNotice(
    {programId: "prog", legId: ""}, {connectionId: "conn1"}),
  RangeError);
  assert.throws(() => transportReadyNotice(
    {programId: "prog", legId: "udrT1", functionId: " "},
    {connectionId: "conn1"}), RangeError);
  assert.throws(() => lateArrivalGateAlert(
    {programId: "prog", functionId: ""}), RangeError);
  assert.throws(() => flightDisruptionAlert(
    {programId: "prog", legId: ""}), RangeError);
});
