import assert from "node:assert/strict";
import test from "node:test";
import {
  evaluateCondition,
  travelOccurrenceId,
  type TravelLegEvent,
} from "./momentConditions";
import {planRun, resolveFireDisposition} from "./momentPlanning";
import {flightDisruptionAlert} from "./momentTemplates";
import {
  validateMomentDefinition,
  type AnchorFacts,
  type MomentDefinition,
} from "./momentModel";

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

/** The late arrival alert as the Host app saves it. */
const lateArrivals: MomentDefinition = {
  momentId: "late", scope: {kind: "program", programId: "prog"},
  name: "Late arrivals",
  initiation: {kind: "triggered", triggerKind: "lateArrivalAtHotel",
    functionId: null},
  audience: {kind: "staffDuty", duty: "functionCheckIn", scopeIds: null},
  action: {kind: "staffAttention", duty: "functionCheckIn",
    severity: "warning", titleTemplate: "A guest just reached their hotel"},
  sense: "audience", status: "armed", approval: armedBy,
  origin: "organizer", revision: 1,
};

/** The cars message as the Host app saves it. */
const cars: MomentDefinition = {
  momentId: "cars", scope: {kind: "program", programId: "prog"},
  name: "Cars for Sangeet",
  initiation: {kind: "anchored", anchorKind: "functionStart",
    anchorId: "sangeet", offsetMinutes: -30},
  audience: {kind: "functionGuests", functionId: "sangeet",
    rsvp: ["attending"], householdDedupe: true, travelTimeLead: true},
  action: {kind: "sendTemplate", connectionId: "conn1",
    templateId: "program_transport_ready", variables: {}},
  sense: "audience", status: "armed", approval: armedBy,
  origin: "organizer", revision: 1,
};

test("the app's late arrival alert fires for the function that is on", () => {
  assert.deepEqual(validateMomentDefinition(lateArrivals), []);
  const arrived: TravelLegEvent = {
    kind: "travelLegReadinessChanged", legId: "leg1", programId: "prog",
    previousReadiness: "enRoute", readiness: "arrived",
    source: "programTravelLegs", eventId: "event-1",
    observedAtMillis: 10_100_000,
  };
  const result = evaluateCondition(lateArrivals, arrived, facts, 10_100_000);
  assert.equal(result.kind, "fire");
  if (result.kind !== "fire") return;
  assert.equal(result.run.targetFunctionId, "sangeet");
  // An alert to staff still goes out while guest messages are off.
  const silent: AnchorFacts = {...facts, scope: {...facts.scope,
    messagingEnabled: false}};
  assert.equal(
    resolveFireDisposition(result.run, lateArrivals, silent), "dispatch");
});

test("the app's cars message goes earlier to a farther hotel", () => {
  assert.deepEqual(validateMomentDefinition(cars), []);
  const nominal = 10_000_000 - 30 * 60_000;
  const plain = planRun(cars, facts, 0);
  assert.equal(plain.kind === "planned" && plain.run.dueAtMillis, nominal);
  const planned = planRun(cars, facts, 0, {travelLeadMinutes: 40, travel: {
    venue: {latitude: 24.5, longitude: 73.7},
    facts: {groupHotelIds: {}, hotelLocations: {}}, estimator: () => 40,
  }});
  assert.equal(planned.kind, "planned");
  if (planned.kind !== "planned") return;
  assert.equal(planned.run.dueAtMillis, nominal - 40 * 60_000);
  assert.equal(resolveFireDisposition(planned.run, cars, facts), "dispatch");
  const silent: AnchorFacts = {...facts, scope: {...facts.scope,
    messagingEnabled: false}};
  assert.equal(resolveFireDisposition(planned.run, cars, silent),
    "skip:messagingDisabled");
});

test("the flight alert omits a cancelled function", () => {
  assert.equal(flightDisruptionAlert({
    programId: "prog", legId: "leg9", functionId: "haldi",
    functionCancelled: true,
  }), null);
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

test("the flight alert is stable, takes overrides and needs a leg", () => {
  const leg = {programId: "prog", legId: "leg9"};
  assert.deepEqual(flightDisruptionAlert(leg), flightDisruptionAlert(leg));
  const alert = flightDisruptionAlert(leg, {
    duty: "lobbyHost", severity: "info", titleTemplate: "Ping",
    name: "Custom alert"});
  assert.ok(alert);
  assert.equal(alert.name, "Custom alert");
  assert.equal(alert.status, "draft");
  assert.equal(alert.approval, null);
  assert.deepEqual(alert.audience,
    {kind: "staffDuty", duty: "lobbyHost", scopeIds: null});
  assert.deepEqual(alert.action, {kind: "staffAttention", duty: "lobbyHost",
    severity: "info", titleTemplate: "Ping"});
  assert.throws(() => flightDisruptionAlert({programId: "prog", legId: ""}),
    RangeError);
});
