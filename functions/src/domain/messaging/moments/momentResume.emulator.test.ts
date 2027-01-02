import assert from "node:assert/strict";
import {randomUUID} from "node:crypto";
import test from "node:test";
import {deleteApp, initializeApp} from "firebase-admin/app";
import {getEmulatorFirestore} from
  "../../../platform/testing/emulatorFirestore";
import {MOMENT_RUNS_COLLECTION, MOMENT_SENDS_COLLECTION, MOMENTS_COLLECTION,
  momentToDocument} from "./momentDocuments";
import type {MomentDefinition} from "./momentModel";
import {replanMoment} from "./momentRunner";

const enabled = Boolean(process.env.FIRESTORE_EMULATOR_HOST);

// The send rows are found by their document id, which only Firestore itself
// orders the way production does.
test("resuming plans the run again unless it reached someone",
  {skip: !enabled}, async () => {
    const projectId = `demo-catch-resume-${randomUUID().slice(0, 8)}`;
    const app = initializeApp({projectId}, projectId);
    const db = getEmulatorFirestore(app);
    const moment: MomentDefinition = {
      momentId: "cars", scope: {kind: "event", eventId: "event-1"},
      name: "Doors open soon",
      initiation: {kind: "scheduled", atMillis: 5_000_000},
      sense: "audience",
      audience: {kind: "eventParticipants", statuses: ["signedUp"]},
      action: {kind: "push", notificationType: "eventReminder",
        preferenceKey: "eventReminders"},
      status: "armed", approval: {approvedByUid: "host",
        approvedAtMillis: 1}, origin: "organizer", revision: 1,
    };
    const run = db.collection(MOMENT_RUNS_COLLECTION).doc("cars_0_5000000");
    const save = async (status: "armed" | "paused", revision: number) => {
      const next: MomentDefinition = {...moment, status, revision};
      await db.collection(MOMENTS_COLLECTION).doc("cars")
        .set(momentToDocument(next, 0, true));
      // Two answers to one tap, or a tap while the sweep runs.
      await Promise.all([replanMoment(db, next, 0),
        replanMoment(db, next, 0)]);
      return (await run.get()).data()?.status;
    };
    const sent = (id: string, decision: string) =>
      db.collection(MOMENT_SENDS_COLLECTION).doc(id).set({momentId: "cars",
        recipientKey: "uid:guest-1", decision, dayKey: "day-1",
        createdAtMillis: 0});
    try {
      await db.collection("events").doc("event-1").set({
        organizerId: "org-1", status: "active", publicationState: "published",
        startTime: new Date(9_000_000), endTime: new Date(9_500_000)});
      assert.equal(await save("armed", 1), "planned");
      assert.equal(await save("paused", 2), "superseded");
      await sent("cars_0_50000001_uid:guest-1", "sent");
      await sent("cars_0_5000000_uid:guest-0", "suppressed");
      assert.equal(await save("armed", 3), "planned");
      assert.equal(await save("paused", 4), "superseded");
      await sent("cars_0_5000000_uid:guest-1", "sent");
      assert.equal(await save("armed", 5), "superseded");
    } finally {
      await deleteApp(app);
    }
  });
