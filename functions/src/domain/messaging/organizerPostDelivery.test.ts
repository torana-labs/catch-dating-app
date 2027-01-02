import assert from "node:assert/strict";
import test from "node:test";
import {FieldValue, Timestamp} from "firebase-admin/firestore";
import {FakeFirestore} from "../../platform/testing/fakeFirestore";
import {
  dispatchPendingOrganizerFollowerUpdatesHandler,
  type OrganizerPostDeliveryDeps,
} from "./organizerPostDelivery";

const now = Timestamp.fromMillis(Date.parse("2026-12-25T09:00:00.000Z"));
const minutes = (count: number) =>
  Timestamp.fromMillis(now.toMillis() + count * 60_000);

const operation = (postId: string, changes: Record<string, unknown>) => ({
  organizerId: "organizer-1", postId, authorUid: "host-1",
  requestId: `request-${postId}`, payloadHash: "a".repeat(64),
  status: "pending", remainingWeeklyQuota: 2, cursorFollowId: null,
  recipientCount: 0, excludedCount: 0, activityAvailableCount: 0,
  pushAttemptedCount: 0, pushAcceptedCount: 0, pushFailedCount: 0,
  pushUnknownCount: 0, errorCodes: [], attemptCount: 0, leaseOwner: null,
  leaseExpiresAt: null, createdAt: minutes(-20), updatedAt: minutes(-20),
  completedAt: null, ...changes,
});

const post = {authorUid: "host-1", text: "Meet by the east gate.",
  eventId: null, audience: "followers", status: "active",
  createdAt: minutes(-20)};

/** One follower, and these updates to tell them about. */
function setUp(operations: Record<string, ReturnType<typeof operation>>,
  gone: string[] = []) {
  const db = new FakeFirestore({
    "organizers/organizer-1": {name: "Sunday Social"},
    "users/user-1": {prefsOrganizerUpdates: true},
    "organizerFollows/organizer-1_user-1": {organizerId: "organizer-1",
      uid: "user-1", status: "active", pushNotificationsEnabled: false},
    ...Object.fromEntries(Object.entries(operations).flatMap(([id, value]) => [
      [`organizerPostDeliveryOperations/${id}`, value],
      ...(gone.includes(id) ? [] :
        [[`organizers/organizer-1/posts/${id}`, post]]),
    ])),
  });
  const sent: string[] = [];
  const deps = {
    firestore: () => db,
    now: () => now,
    invocationId: () => "recovery-run",
    documentIdField: () => "__name__",
    timestampFromMillis: (millis: number) => Timestamp.fromMillis(millis),
    serverTimestamp: () => now,
    increment: (value: number) => FieldValue.increment(value),
    createActivityNotification: async (_db: unknown,
      params: {uid: string; postId?: string}) => {
      if (params.postId === "broken") throw new Error("not today");
      sent.push(`${params.postId} to ${params.uid}`);
      return "created";
    },
    sendNotification: async () => undefined,
    hasBlockingRelationship: async () => false,
    pageSize: 100,
  } as unknown as OrganizerPostDeliveryDeps;
  const stored = (id: string) =>
    db.get(`organizerPostDeliveryOperations/${id}`);
  return {deps, sent, stored};
}

test("the recovery job sends updates left waiting or interrupted, and leaves " +
  "one still being sent alone", async () => {
  const {deps, sent, stored} = setUp({
    waiting: operation("waiting", {}),
    interrupted: operation("interrupted", {status: "processing",
      leaseOwner: "a-stopped-run", leaseExpiresAt: minutes(-1)}),
    sending: operation("sending", {status: "processing",
      leaseOwner: "another-run", leaseExpiresAt: minutes(5)}),
  });

  await dispatchPendingOrganizerFollowerUpdatesHandler(deps);

  assert.deepEqual(sent.sort(), ["interrupted to user-1", "waiting to user-1"]);
  assert.equal(stored("waiting")?.status, "completed");
  assert.equal(stored("interrupted")?.status, "completed");
  assert.equal(stored("sending")?.status, "processing");

  await dispatchPendingOrganizerFollowerUpdatesHandler(deps);
  assert.equal(sent.length, 2, "a second run sends nothing again");
});

test("an update whose post was deleted is over, and one that fails steps " +
  "aside for longer each time", async () => {
  const {deps, sent, stored} = setUp({
    deleted: operation("deleted", {}),
    broken: operation("broken", {attemptCount: 2}),
    waiting: operation("waiting", {}),
  }, ["deleted"]);

  await dispatchPendingOrganizerFollowerUpdatesHandler(deps);

  assert.deepEqual(sent, ["waiting to user-1"]);
  assert.equal(stored("deleted")?.status, "partial");
  assert.deepEqual(stored("deleted")?.errorCodes, ["organizer-post-missing"]);
  assert.equal(stored("broken")?.status, "processing");
  assert.equal((stored("broken")?.leaseExpiresAt as Timestamp).toMillis(),
    minutes(20).toMillis(), "the third try waits twenty minutes");
});
