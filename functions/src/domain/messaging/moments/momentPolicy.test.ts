import assert from "node:assert/strict";
import test from "node:test";
import {eventFeedbackPrompt, eventStartReminder} from "./momentTemplates";
import {
  evaluateRecipientPolicy,
  isTimeCriticalMoment,
  rollupPolicy,
  type PolicyInput,
} from "./momentPolicy";
import type {MomentDefinition} from "./momentModel";

const base: PolicyInput = {
  endpoint: {kind: "phone", e164: "+919876543210"},
  consent: {},
  explicitConsentRequired: true,
  quietHours: null,
  localMinuteOfDay: 720,
  sentTodayForEndpoint: 0,
  dailyCap: 2,
  lastTry: false,
  timeCritical: false,
};

test("quiet hours wrap midnight and defer rather than suppress", () => {
  const quiet = {startMinute: 1260, endMinute: 480};
  assert.deepEqual(
    evaluateRecipientPolicy({...base, quietHours: quiet,
      localMinuteOfDay: 100}),
    {kind: "defer", reason: "quietHours"});
});

test("phone endpoints honor consent and suppression order", () => {
  assert.deepEqual(evaluateRecipientPolicy(base), {kind: "send"});
  assert.deepEqual(evaluateRecipientPolicy({...base,
    endpoint: {kind: "phone", e164: " "}}),
  {kind: "suppress", reason: "noEndpoint"});
  assert.deepEqual(evaluateRecipientPolicy({...base,
    consent: {endpointSuppressed: true}}),
  {kind: "suppress", reason: "endpointSuppressed"});
  assert.deepEqual(evaluateRecipientPolicy({...base,
    consent: {communicationPermission: "optedOut"}}),
  {kind: "suppress", reason: "optedOut"});
  // Explicit decline suppresses; absent record sends.
  assert.deepEqual(evaluateRecipientPolicy({...base,
    consent: {householdConsentGranted: false}}),
  {kind: "suppress", reason: "noConsent"});
  assert.deepEqual(evaluateRecipientPolicy({...base,
    consent: {householdConsentGranted: null}}),
  {kind: "send"});
  assert.deepEqual(evaluateRecipientPolicy({...base,
    consent: {communicationPermission: "unknown"}}),
  {kind: "suppress", reason: "noConsent"});
});

test("a household that hasn't answered waits for the host to confirm", () => {
  const consent = {awaitsHostConfirmation: true};
  for (const timeCritical of [false, true]) {
    assert.deepEqual(evaluateRecipientPolicy({...base, consent, timeCritical}),
      {kind: "defer", reason: "hostConfirmation"});
    assert.deepEqual(evaluateRecipientPolicy({...base, consent, timeCritical,
      lastTry: true}), {kind: "suppress", reason: "hostConfirmation"});
  }
  // A no comes first: there is nothing to wait for.
  assert.deepEqual(evaluateRecipientPolicy({...base,
    consent: {...consent, householdConsentGranted: false}}),
  {kind: "suppress", reason: "noConsent"});
  assert.deepEqual(evaluateRecipientPolicy({...base, consent,
    endpoint: {kind: "uid", uid: "team"}}), {kind: "send"});
});

test("consent checks are skipped when the send does not require them", () => {
  // Service sends without an explicit-consent requirement ignore household
  // state, but a hard opt-out still suppresses.
  assert.deepEqual(evaluateRecipientPolicy({...base,
    explicitConsentRequired: false,
    consent: {householdConsentGranted: false}}),
  {kind: "send"});
  assert.deepEqual(evaluateRecipientPolicy({...base,
    explicitConsentRequired: false,
    consent: {communicationPermission: "optedOut"}}),
  {kind: "suppress", reason: "optedOut"});
});

test("uid endpoints are deliverable without a token; opt-out still " +
    "suppresses", () => {
  const uidBase: PolicyInput = {...base,
    endpoint: {kind: "uid", uid: "u1"}};
  // A uid endpoint always lands as an activity item; a missing device
  // token only forgoes the push leg at delivery (reminder parity).
  assert.deepEqual(evaluateRecipientPolicy(uidBase), {kind: "send"});
  assert.deepEqual(evaluateRecipientPolicy({...uidBase,
    consent: {communicationPermission: "optedOut"}}),
  {kind: "suppress", reason: "preferenceOff"});
});

test("daily cap suppresses; cap of zero disables", () => {
  assert.deepEqual(evaluateRecipientPolicy({...base,
    sentTodayForEndpoint: 2}),
  {kind: "suppress", reason: "dailyCap"});
  assert.deepEqual(evaluateRecipientPolicy({...base, dailyCap: 0,
    sentTodayForEndpoint: 99}), {kind: "send"});
});

test("rollup aggregates suppression reasons", () => {
  const rollup = rollupPolicy([
    {kind: "send"},
    {kind: "send"},
    {kind: "defer", reason: "quietHours"},
    {kind: "suppress", reason: "noConsent"},
    {kind: "suppress", reason: "noConsent"},
    {kind: "suppress", reason: "dailyCap"},
  ]);
  assert.deepEqual(rollup, {
    send: 2, deferred: 1,
    suppressed: {noConsent: 2, dailyCap: 1},
  });
});

test("time-critical sends skip quiet hours and the daily cap only", () => {
  const quiet = {startMinute: 1260, endMinute: 480};
  const urgent: PolicyInput = {...base,
    endpoint: {kind: "uid", uid: "u1"}, explicitConsentRequired: false,
    quietHours: quiet, localMinuteOfDay: 375, sentTodayForEndpoint: 9,
    timeCritical: true};
  assert.deepEqual(evaluateRecipientPolicy(urgent), {kind: "send"});
  // A preference opt-out still wins.
  assert.deepEqual(evaluateRecipientPolicy({...urgent,
    consent: {communicationPermission: "optedOut"}}),
  {kind: "suppress", reason: "preferenceOff"});
  // The same send without the class is capped, then deferred.
  assert.deepEqual(evaluateRecipientPolicy({...urgent, timeCritical: false}),
    {kind: "suppress", reason: "dailyCap"});
  assert.deepEqual(evaluateRecipientPolicy({...urgent, timeCritical: false,
    sentTodayForEndpoint: 0}), {kind: "defer", reason: "quietHours"});
});

test("only the system start reminder is time-critical", () => {
  const reminder = eventStartReminder({eventId: "e1"});
  assert.ok(isTimeCriticalMoment(reminder));
  // Stored before the rule existed: a host-edited lead keeps the class.
  assert.ok(isTimeCriticalMoment({...reminder,
    initiation: {kind: "anchored", anchorKind: "scopeStart",
      anchorId: null, offsetMinutes: -30}}));
  assert.ok(!isTimeCriticalMoment({...reminder, origin: "organizer"}));
  assert.ok(!isTimeCriticalMoment(eventFeedbackPrompt({eventId: "e1"})));
  assert.ok(!isTimeCriticalMoment({...reminder,
    initiation: {kind: "anchored", anchorKind: "scopeStart",
      anchorId: null, offsetMinutes: 30}}));
  assert.ok(!isTimeCriticalMoment({...reminder,
    initiation: {kind: "anchored", anchorKind: "scopeStart",
      anchorId: null, offsetMinutes: 0, offsetDays: -1}}));
  assert.ok(!isTimeCriticalMoment({...reminder,
    initiation: {kind: "scheduled", atMillis: 1}}));
});

test("cars leaving and late arrivals go out at night, nothing else", () => {
  const common = {scope: {kind: "program", programId: "p1"},
    sense: "audience", status: "armed",
    approval: {approvedByUid: "mgr", approvedAtMillis: 1},
    origin: "organizer", revision: 1} as const;
  const cars: MomentDefinition = {...common, momentId: "cars", name: "Cars",
    initiation: {kind: "anchored", anchorKind: "functionStart",
      anchorId: "sangeet", offsetMinutes: -30},
    audience: {kind: "functionGuests", functionId: "sangeet",
      rsvp: ["attending"], householdDedupe: true, travelTimeLead: true},
    action: {kind: "sendTemplate", connectionId: "c1",
      templateId: "program_transport_ready", variables: {}}};
  assert.ok(isTimeCriticalMoment(cars));
  // The day before, to every household, or with other words, it can wait.
  assert.ok(!isTimeCriticalMoment({...cars, initiation: {kind: "anchored",
    anchorKind: "functionStart", anchorId: "sangeet",
    offsetMinutes: -1440}}));
  assert.ok(!isTimeCriticalMoment({...cars,
    audience: {kind: "households", rsvpPendingOnly: false}}));
  assert.ok(!isTimeCriticalMoment({...cars, action: {kind: "sendTemplate",
    connectionId: "c1", templateId: "program_get_ready", variables: {}}}));
  const late: MomentDefinition = {...common, momentId: "late", name: "Late",
    initiation: {kind: "triggered", triggerKind: "lateArrivalAtHotel",
      functionId: null},
    audience: {kind: "staffDuty", duty: "functionCheckIn", scopeIds: null},
    action: {kind: "staffAttention", duty: "functionCheckIn",
      severity: "warning", titleTemplate: "Late arrival"}};
  assert.ok(isTimeCriticalMoment(late));
  assert.ok(!isTimeCriticalMoment({...late, initiation: {kind: "scheduled",
    atMillis: 1}}));
});
