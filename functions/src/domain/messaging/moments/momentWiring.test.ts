import assert from "node:assert/strict";
import test from "node:test";
import * as admin from "firebase-admin";
import {FakeFirestore} from "../../../platform/testing/programFirestore";
import {buildMomentRunnerDeps} from "./momentWiring";
import type {MomentDefinition} from "./momentModel";
import type {ResolvedRecipient} from "./momentDocuments";
import {programMomentSends} from "../../programmes/momentSends";

const ts = (millis: number) => admin.firestore.Timestamp.fromMillis(millis);
const IST = "Asia/Kolkata";

test("deps resolve local time and quiet hours from the scope doc",
  async () => {
    const db = new FakeFirestore({
      "organizerPrograms/prog": {
        organizerId: "org-1", timezone: IST,
        messagingQuietHours: {startMinute: 1260, endMinute: 480},
        messagingDailyCap: 2,
      },
    });
    const deps = buildMomentRunnerDeps(programMomentSends,
      {firestore: () => db as never});
    const scope = {kind: "program" as const, programId: "prog"};
    const inside = Date.parse("2026-09-24T22:30:00+05:30");
    assert.equal(await deps.localMinuteOfDay(scope, inside), 22 * 60 + 30);
    assert.equal(await deps.localDayKey(scope, inside), "2026-09-24");
    assert.equal(await deps.dailyCapFor(scope), 2);
    const quietEnd = await deps.quietEndMillis(scope, inside);
    assert.ok(quietEnd !== null && quietEnd > inside);
  });

test("loadConsentFacts maps household consent only", async () => {
  const db = new FakeFirestore({
    "programHouseholds/hh1": {messagingConsent: {granted: false}},
    "programHouseholds/hh2": {messagingConsent: {granted: true}},
    "users/u-no": {prefsEventReminders: false},
  });
  const deps = buildMomentRunnerDeps(programMomentSends,
    {firestore: () => db as never});
  const pushMoment = {
    action: {kind: "push", notificationType: "eventReminder",
      preferenceKey: "eventReminders"},
  } as MomentDefinition;
  const phone = (householdId: string): ResolvedRecipient => ({
    recipientKey: `household:${householdId}`,
    endpoint: {kind: "phone", e164: "+910001"},
    householdId,
  });
  const uid = (u: string): ResolvedRecipient => ({
    recipientKey: `uid:${u}`,
    endpoint: {kind: "uid", uid: u},
    householdId: null,
  });
  assert.equal(
    (await deps.loadConsentFacts(phone("hh1"), pushMoment))
      .householdConsentGranted,
    false);
  assert.equal(
    (await deps.loadConsentFacts(phone("hh2"), pushMoment))
      .householdConsentGranted,
    true);
  // Nobody answered: it depends on whether the program waits for its host.
  const asked = async (whatsappConfirmation: unknown, household = "hh3") => {
    db.setDoc("organizerPrograms/prog", {whatsappConfirmation});
    return (await deps.loadConsentFacts(phone(household), {...pushMoment,
      scope: {kind: "program", programId: "prog"}})).awaitsHostConfirmation;
  };
  assert.equal(await asked(undefined), undefined);
  assert.equal(await asked({required: false, confirmedAt: null}), undefined);
  assert.equal(await asked({required: true, confirmedAt: null}), true);
  assert.equal(await asked({required: true, confirmedAt: {}}), undefined);
  for (const answered of ["hh1", "hh2"]) {
    assert.equal(await asked({required: true, confirmedAt: null}, answered),
      undefined);
  }
  // Push preference no longer feeds suppression: it gates only the FCM
  // leg at delivery so the activity item still lands (reminder parity).
  assert.deepEqual(
    await deps.loadConsentFacts(uid("u-no"), pushMoment), {});
});

test("pushCopyFor derives event reminder copy from the event doc", async () => {
  const db = new FakeFirestore({
    "events/evt": {
      status: "active", startTime: ts(1), endTime: ts(2),
      distanceKm: 5, meetingPoint: "Gate 3",
      meetingLocation: {name: "Cubbon Park"},
    },
  });
  const deps = buildMomentRunnerDeps(programMomentSends,
    {firestore: () => db as never});
  const moment = {
    name: "Reminder",
    scope: {kind: "event", eventId: "evt"},
    action: {kind: "push", notificationType: "eventReminder",
      preferenceKey: "eventReminders"},
  } as MomentDefinition;
  const copy = await deps.pushCopyFor(
    moment, {scope: {startsAtMillis: 1, endsAtMillis: 2,
      rsvpDeadlineAtMillis: null, revision: 0, messagingEnabled: true,
      cancelled: false}, functions: {}, travelLegs: {}});
  assert.ok(copy.title.length > 0);
});
