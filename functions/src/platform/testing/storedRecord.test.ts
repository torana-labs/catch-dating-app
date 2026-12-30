import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {storedRecord} from "./storedRecord";

test("fills what the contract requires and keeps what the test gave", () => {
  const match = storedRecord("MatchDocument", {user1Id: "a", user2Id: "b",
    participantIds: ["a", "b"], unreadCounts: {a: 2, b: 0}});
  assert.equal(match.user1Id, "a");
  assert.deepEqual(match.unreadCounts, {a: 2, b: 0});
  assert.ok(match.createdAt instanceof Timestamp);
  assert.equal(match.lastMessageAt, null);
});

test("refuses a record its contract would refuse", () => {
  assert.throws(() => storedRecord("MatchDocument", {status: "lost"}),
    /MatchDocument can't be stored: .*status/u);
  assert.throws(() => storedRecord("MatchDocument", {oldName: "old"}),
    /oldName/u);
});
