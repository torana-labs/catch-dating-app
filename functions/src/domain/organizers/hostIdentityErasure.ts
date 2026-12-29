import type {DeletionWriter} from "../../platform/records/deletionWriter";

/**
 * Queues the deletion of the account's Host profile.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {string} uid The account being deleted.
 * @param {DeletionWriter} writer Deletion writes.
 */
export function queueHostProfileErasure(
  db: FirebaseFirestore.Firestore,
  uid: string,
  writer: DeletionWriter
): void {
  writer.delete(db.collection("hostProfiles").doc(uid));
}

/** Removes personal Host projections and preserves shared business records. */
export async function removeOrganizerHostIdentity(
  db: FirebaseFirestore.Firestore,
  uid: string
) {
  const organizers = db.collection("organizers");
  const groups = await Promise.all([
    organizers.where("hostUserIds", "array-contains", uid).get(),
    organizers.where("ownerUserId", "==", uid).get(),
    organizers.where("hostUserId", "==", uid).get(),
  ]);
  const refs = new Map(groups.flatMap((group) =>
    group.docs.map((doc) => [doc.id, doc.ref] as const)));
  for (const ref of refs.values()) {
    // Re-read within the transaction so a teammate's concurrent edit survives.
    await db.runTransaction(async (tx) => {
      const snap = await tx.get(ref);
      if (!snap.exists) return;
      const data = snap.data()!;
      const patch: FirebaseFirestore.UpdateData<
        FirebaseFirestore.DocumentData
      > = {
        hostUserIds: (data.hostUserIds ?? []).filter(
          (id: string) => id !== uid),
        hostProfiles: (data.hostProfiles ?? []).filter(
          (profile: {uid: string}) => profile.uid !== uid),
      };
      for (const field of ["hostPermissions", "hostAgentPermissions"]) {
        if (!data[field] || !Object.hasOwn(data[field], uid)) continue;
        patch[field] = Object.fromEntries(Object.entries(data[field])
          .filter(([id]) => id !== uid));
      }
      if (data.ownerUserId === uid) patch.ownerUserId = null;
      if (data.hostUserId === uid) {
        patch.hostUserId = null;
        patch.hostName = null;
        patch.hostAvatarUrl = null;
      }
      tx.update(ref, patch);
    });
  }
}
