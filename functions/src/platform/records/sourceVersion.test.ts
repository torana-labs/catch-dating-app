import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {isStaleSourceEvent, sourceVersionOf} from "./sourceVersion";

type Snapshot = FirebaseFirestore.DocumentSnapshot;

/**
 * A source snapshot as a projector re-reads it inside its transaction.
 * @param {Timestamp | null} updateTime The source's current version, or
 * null when it does not exist.
 * @return {Snapshot} A minimal snapshot.
 */
function source(updateTime: Timestamp | null): Snapshot {
  return {exists: updateTime !== null,
    updateTime: updateTime ?? undefined} as unknown as Snapshot;
}

const older = new Timestamp(1_800_000_000, 100);
const newer = new Timestamp(1_800_000_000, 200);

test("sourceVersionOf reads the event's updateTime, null for a delete", () => {
  assert.equal(sourceVersionOf(undefined), undefined);
  assert.equal(sourceVersionOf(source(null)), null);
  assert.equal(sourceVersionOf(source(newer)), newer);
});

test("an older delivery is stale once a newer write has landed", () => {
  // The newer event projects; the older one, delivered after it, is skipped.
  assert.equal(isStaleSourceEvent(source(newer), newer), false);
  assert.equal(isStaleSourceEvent(source(newer), older), true);
  assert.equal(isStaleSourceEvent(source(new Timestamp(1_800_000_001, 0)),
    newer), true);
});

test("a delete event is stale after a re-create; a deleted source is not",
  () => {
    assert.equal(isStaleSourceEvent(source(newer), null), true);
    // The source is gone: the delete owns the projection, and an old write
    // event projects the re-read absence rather than its own payload.
    assert.equal(isStaleSourceEvent(source(null), older), false);
    assert.equal(isStaleSourceEvent(source(null), null), false);
  });

test("repairs and direct calls without an event version are never stale",
  () => {
    assert.equal(isStaleSourceEvent(source(newer), undefined), false);
  });
