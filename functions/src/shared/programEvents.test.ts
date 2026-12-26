import assert from "node:assert/strict";
import test from "node:test";
import {eventOrganizerId, isEventOrganizerManager, requireEventOrganizer}
  from "./eventOrganizers";
import type {EventDocument, OrganizerDocument} from
  "./generated/firestoreAdminTypes";
import {isProgramEvent, withoutProgramEvents} from "./programEvents";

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
    assert.equal(isEventOrganizerManager(organizer, event("private"),
      "manager-1"), true);
    assert.throws(() => eventOrganizerId(event("program")), notFound);
    assert.throws(() => requireEventOrganizer(snap, event("program")),
      notFound);
    assert.throws(() => isEventOrganizerManager(organizer, event("program"),
      "manager-1"), notFound);
  });
