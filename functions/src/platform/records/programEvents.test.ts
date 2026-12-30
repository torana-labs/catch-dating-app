import assert from "node:assert/strict";
import test from "node:test";
import {canForEventOrganizer, eventOrganizerId, requireEventOrganizer}
  from "../access/eventOrganizers";
import type {EventDocument, OrganizerDocument} from
  "../generated/firestoreAdminTypes";
import {isProgramEvent, programFunctionEvent, programFunctionOf,
  programFunctionUpdate, withoutProgramEvents, type ProgramFunction} from
  "./programEvents";

const event = (publicationState: string) =>
  ({organizerId: "org-1", publicationState}) as unknown as EventDocument;
const organizer = {ownerUserId: "manager-1", hostUserId: "manager-1",
  hostUserIds: ["manager-1"]} as unknown as OrganizerDocument;
const notFound = (error: unknown) =>
  (error as {code?: string}).code === "not-found";

test("only the program state marks a program event", () => {
  assert.equal(isProgramEvent(event("program")), true);
  for (const other of [event("private"), event("published"), {}, null,
    undefined, "program"]) assert.equal(isProgramEvent(other), false);
  const rows = ["program", "private", "published"].map((state) =>
    ({state, data: () => ({publicationState: state})}));
  assert.deepEqual(withoutProgramEvents(rows).map(({state}) => state),
    ["private", "published"]);
});

test("the shared organizer checks refuse a program event, even to its owner",
  () => {
    const snap = {exists: true, data: () => organizer} as unknown as
      FirebaseFirestore.DocumentSnapshot;
    assert.equal(canForEventOrganizer(organizer, event("private"),
      "manager-1", "door"), true);
    assert.throws(() => eventOrganizerId(event("program")), notFound);
    assert.throws(() => requireEventOrganizer(snap, event("program")),
      notFound);
    assert.throws(() => canForEventOrganizer(organizer, event("program"),
      "manager-1", "door"), notFound);
  });

const at = (millis: number) => ({toMillis: () => millis}) as
  FirebaseFirestore.Timestamp;

test("a function survives the trip through its event unchanged", () => {
  // 18:35 UTC on 1 March is already 2 March in Kolkata.
  const fn: ProgramFunction = {programId: "program-1", organizerId: "org-1",
    name: "Sangeet", startsAt: at(Date.UTC(2027, 2, 1, 18, 35)),
    endsAt: at(Date.UTC(2027, 2, 1, 22)), venueName: "Lakeside Lawn",
    venueLocation: {name: "Lakeside Lawn", address: "12 Lake Road",
      latitude: 24.5, longitude: 73.7}, venueNotes: "Service gate",
    dressCode: "Festive", instructions: "Use gate 2.",
    invitationMode: "selectedGuests", checkInEnabled: false,
    expectedCount: 180, checkedInCount: 42, status: "scheduled",
    createdAt: at(1), updatedAt: at(2), anonymizedAt: null,
    revision: 1_800_000_000_000};
  for (const status of ["scheduled", "completed", "cancelled"] as const) {
    const event = programFunctionEvent({...fn, status}, "Asia/Kolkata");
    assert.deepEqual(programFunctionOf(event), {...fn, status});
    assert.equal(event.eventLocalDate, "2027-03-02");
    assert.equal(event.eventLocalStartTime, "00:05");
    // The event's own count is of attendee records, which it never has.
    assert.equal(event.checkedInCount, 0);
  }
  assert.equal(programFunctionOf({...event("published"),
    programId: "program-1"}), undefined);
  assert.equal(programFunctionOf(undefined), undefined);
});

test("a count update names single fields, so setup edits survive it", () => {
  const now = at(5);
  assert.deepEqual(programFunctionUpdate({checkedInCount: 3}, 9, now), {
    "programDetails.checkedInCount": 3, "programDetails.revision": 9,
    "updatedAt": now});
});
