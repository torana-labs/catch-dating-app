import assert from "node:assert/strict";
import {randomUUID} from "node:crypto";
import test from "node:test";
import {deleteApp, initializeApp} from "firebase-admin/app";
import {Timestamp} from "firebase-admin/firestore";
import {getEmulatorFirestore} from
  "../../../platform/testing/emulatorFirestore";
import {functionEvent} from
  "../../../platform/testing/programFunctionFixture";
import {baseSeed, now, request} from
  "../../../platform/testing/programFixtures";
import {programFunctionOf} from "../../../platform/records/programEvents";
import {contractValidator} from
  "../../../platform/testing/contractTestValidators";
import {reconcileProgramDoorRow} from "../programDoorViews";
import {recordProgramFunctionRsvpHandler} from
  "../programRsvp/programRsvpCallables";
import {recordProgramDoorJournalHandler} from "./recordProgramDoorJournal";

const validRow = contractValidator("ProgramFunctionGuestDocument");
const enabled = Boolean(process.env.FIRESTORE_EMULATOR_HOST);

test("where everyone is invited, an answer and a check-in at the same " +
  "moment both stay, and a repeated check-in counts once",
{skip: !enabled}, async () => {
  const id = randomUUID().slice(0, 8);
  const projectId = `demo-catch-door-${id}`;
  const app = initializeApp({projectId}, projectId);
  const db = getEmulatorFirestore(app);
  const seed = baseSeed();
  const deps = {firestore: () => db, checkRateLimit: async () => undefined,
    now: () => now} as never;
  const functionId = "fn-dinner";
  const guestIds = ["g-1", "g-2", "g-3", "g-4"];
  try {
    await db.doc("organizers/org-1").set(seed["organizers/org-1"]);
    await db.doc("organizerPrograms/program-1")
      .set(seed["organizerPrograms/program-1"]);
    await db.doc(`events/${functionId}`).set(functionEvent({
      programId: "program-1", organizerId: "org-1", name: "Dinner",
      startsAt: now, endsAt: Timestamp.fromMillis(now.toMillis() + 3_600_000),
      invitationMode: "allGuests", checkInEnabled: true, expectedCount: 0,
      checkedInCount: 0, status: "scheduled", createdAt: now,
      updatedAt: now, revision: 1}));
    await Promise.all(guestIds.map((guestId) =>
      db.doc(`programGuests/${guestId}`).set({
        ...seed["programGuests/guest-1"], displayName: guestId,
        householdId: null, rsvpStatus: "pending"})));
    const checkIn = (guestId: string) => recordProgramDoorJournalHandler(
      request({programId: "program-1", functionId, operations: [
        {guestId, action: "checkIn", occurredAtMillis: now.toMillis()},
      ]}, "manager-1"), deps);
    const rowOf = async (guestId: string) =>
      (await db.doc(`programFunctionGuests/${functionId}_${guestId}`).get())
        .data();

    // Two phones send the same entry, and the guest answers meanwhile.
    const [first, second] = await Promise.all([checkIn("g-1"),
      checkIn("g-1"),
      recordProgramFunctionRsvpHandler(request({programId: "program-1",
        functionId, guestId: "g-1", rsvpStatus: "attending", partySize: 2},
      "manager-1"), deps)]);
    assert.deepEqual([first, second].map((out) => out.results[0].outcome)
      .sort(), ["appended", "duplicate"]);
    const row = await rowOf("g-1");
    assert.equal(row?.attendanceStatus, "checkedIn");
    assert.equal(row?.rsvpStatus, "attending");
    assert.equal(row?.partySize, 2);

    // Different guests arrive at once; the function counts every one.
    await Promise.all(["g-2", "g-3"].map(checkIn));
    const fn = programFunctionOf(
      (await db.doc(`events/${functionId}`).get()).data());
    assert.equal(fn?.checkedInCount, 4);
    const created = await rowOf("g-2");
    assert.equal(validRow(created), true);

    // The door list keeps the guest, now as arrived.
    await reconcileProgramDoorRow(db, functionId, "g-2");
    const listed = (await db.doc(`programDoorRows/${functionId}__g-2`).get())
      .data();
    assert.equal(listed?.attendanceStatus, "checkedIn");
    assert.equal(listed?.invited, true);
  } finally {
    await db.recursiveDelete(db.collection("programFunctionGuests"));
    await deleteApp(app);
  }
});
