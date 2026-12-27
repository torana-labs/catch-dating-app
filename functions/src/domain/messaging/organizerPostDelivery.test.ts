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

test("the recovery job sends updates left waiting or interrupted, and leaves " +
  "one still being sent alone", async () => {
  const operations = {
    waiting: operation("waiting", {}),
    interrupted: operation("interrupted", {status: "processing",
      leaseOwner: "a-stopped-run", leaseExpiresAt: minutes(-1)}),
    sending: operation("sending", {status: "processing",
      leaseOwner: "another-run", leaseExpiresAt: minutes(5)}),
  };
  const post = {authorUid: "host-1", text: "Meet by the east gate.",
    eventId: null, audience: "followers", status: "active",
    createdAt: minutes(-20)};
  const db = new FakeFirestore({
    "organizers/organizer-1": {name: "Sunday Social"},
    "users/user-1": {prefsOrganizerUpdates: true},
    "organizerFollows/organizer-1_user-1": {organizerId: "organizer-1",
      uid: "user-1", status: "active", pushNotificationsEnabled: false},
    ...Object.fromEntries(Object.entries(operations).flatMap(([id, value]) => [
      [`organizerPostDeliveryOperations/${id}`, value],
      [`organizers/organizer-1/posts/${id}`, post],
    ])),
  });
  const sent: unknown[] = [];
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
      sent.push(`${params.postId} to ${params.uid}`);
      return "created";
    },
    sendNotification: async () => undefined,
    hasBlockingRelationship: async () => false,
    pageSize: 100,
  } as unknown as OrganizerPostDeliveryDeps;

  await dispatchPendingOrganizerFollowerUpdatesHandler(deps);

  assert.deepEqual(sent.sort(), ["interrupted to user-1", "waiting to user-1"]);
  const status = (id: string) =>
    db.get(`organizerPostDeliveryOperations/${id}`)?.status;
  assert.equal(status("waiting"), "completed");
  assert.equal(status("interrupted"), "completed");
  assert.equal(status("sending"), "processing");

  await dispatchPendingOrganizerFollowerUpdatesHandler(deps);
  assert.equal(sent.length, 2, "a second run sends nothing again");
});
