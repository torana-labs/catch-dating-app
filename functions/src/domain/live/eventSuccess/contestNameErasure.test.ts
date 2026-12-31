import assert from "node:assert/strict";
import test from "node:test";
import {AudienceTestStore} from "../../audience/organizerAudienceTestStore";
import {removeNameFromContests} from "./contestNameErasure";
import {personEntryId} from "./contestStore";

test("deletion takes the name off matches played alone, even for someone who " +
  "joined after the draw was made", async () => {
  const entry = (attendeeId: string, name: string) =>
    ({entryId: personEntryId(attendeeId), name, withdrawn: false});
  const mine = entry("a1", "Asha");
  const other = entry("a2", "Ravi");
  const store = new AudienceTestStore({
    "eventAttendees/a1": {eventId: "event1", linkedUid: "runner-1"},
    "eventAttendees/a2": {eventId: "event1", linkedUid: "runner-2"},
    // Nobody was linked when the draw was made, so there is no captain.
    [`eventEntries/${mine.entryId}`]: {eventId: "event1", kind: "person",
      name: "Asha", captainUid: null},
    "eventContests/event1": {eventId: "event1", revision: 4,
      entries: [mine, other]},
  } as never);
  await removeNameFromContests(store.asFirestore(), "runner-1");
  const board = store.docs["eventContests/event1"] as
    {entries: object[]; revision: number};
  assert.deepEqual(board.entries, [{...mine, name: "Deleted user"}, other]);
  assert.equal(board.revision, 5);
  assert.equal((store.docs[`eventEntries/${mine.entryId}`] as
    {name: string}).name, "Deleted user");
});
