import {onDocumentWritten} from "firebase-functions/v2/firestore";
import * as admin from "firebase-admin";
import type {
  OrganizerFollowDocument,
} from "../../platform/generated/firestoreAdminTypes";
import {readRecordIfAny, readBefore} from
  "../../platform/records/checkedReads";
import {validateOrganizerFollowDocument} from
  "../../platform/generated/validators/organizerFollowDocument";

interface SyncOrganizerFollowerStatsDeps {
  firestore: () => FirebaseFirestore.Firestore;
}

const defaultDeps: SyncOrganizerFollowerStatsDeps = {
  firestore: () => admin.firestore(),
};

/** Recomputes the canonical follower count for one organizer. */
export async function refreshOrganizerFollowerStats(
  organizerId: string,
  deps: SyncOrganizerFollowerStatsDeps = defaultDeps
): Promise<void> {
  const db = deps.firestore();
  const organizerRef = db.collection("organizers").doc(organizerId);
  // One transaction, so an organizer deleted meanwhile is never brought back
  // as a record holding only a count.
  await db.runTransaction(async (tx) => {
    const organizerSnap = await tx.get(organizerRef);
    if (!organizerSnap.exists) return;
    const followsSnap = await tx.get(db
      .collection("organizerFollows")
      .where("organizerId", "==", organizerId)
      .where("status", "==", "active"));
    tx.update(organizerRef, {followerCount: followsSnap.docs.length});
  });
}

/** Recomputes organizer follower counts affected by a follow-edge write. */
export async function syncOrganizerFollowerStatsHandler(
  before: OrganizerFollowDocument | undefined,
  after: OrganizerFollowDocument | undefined,
  deps: SyncOrganizerFollowerStatsDeps = defaultDeps
): Promise<void> {
  const organizerIds = new Set<string>();
  if (before?.organizerId) organizerIds.add(before.organizerId);
  if (after?.organizerId) organizerIds.add(after.organizerId);
  await Promise.all(
    Array.from(organizerIds).map((organizerId) =>
      refreshOrganizerFollowerStats(organizerId, deps)
    )
  );
}

export const syncOrganizerFollowerStats = onDocumentWritten(
  "organizerFollows/{followId}",
  async (event) => {
    const before = readBefore(event.data?.before,
      validateOrganizerFollowDocument);
    const after = readRecordIfAny(event.data?.after,
      validateOrganizerFollowDocument);
    await syncOrganizerFollowerStatsHandler(before, after);
  }
);
