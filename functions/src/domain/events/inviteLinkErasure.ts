import * as admin from "firebase-admin";
import type {DeletionWriter} from "../../platform/records/deletionWriter";

type Db = FirebaseFirestore.Firestore;

// Whose link it is, and who one was sent to, moved from `eventInviteLinks`
// to `eventInviteLinkSecrets`. Both are searched, because links made before
// that keep them on the row.

/**
 * A link a deleted account shared keeps its totals and its own address, and
 * no longer says whose it is.
 * @param {Db} db Firestore.
 * @param {string} uid The account being deleted.
 * @param {DeletionWriter} writer Deletion writes.
 */
export async function queueInviteOwnerErasure(
  db: Db, uid: string, writer: DeletionWriter
): Promise<void> {
  const now = admin.firestore.FieldValue.serverTimestamp();
  const [rows, secrets] = await Promise.all([
    db.collection("eventInviteLinks").where("ownerUid", "==", uid).get(),
    db.collection("eventInviteLinkSecrets").where("ownerUid", "==", uid).get(),
  ]);
  rows.forEach((doc) => writer.update(doc.ref, {
    ownerUid: null,
    ownerContactId: null,
    // An earlier referral link also names its owner as the host.
    ...(doc.data().hostUid === uid ? {hostUid: doc.data().organizerId} : {}),
    updatedAt: now,
  }));
  secrets.forEach((doc) => writer.update(doc.ref,
    {ownerUid: null, ownerContactId: null, updatedAt: now}));
}

/**
 * An invitation sent to a deleted contact stops working, and its token,
 * recipient and opens go.
 * @param {Db} db Firestore.
 * @param {string} contactId The contact being deleted.
 * @param {DeletionWriter} writer Deletion writes.
 */
export async function queueSentInviteErasure(
  db: Db, contactId: string, writer: DeletionWriter
): Promise<void> {
  const links = db.collection("eventInviteLinks");
  const secrets = db.collection("eventInviteLinkSecrets");
  const now = admin.firestore.FieldValue.serverTimestamp();
  const [rows, kept] = await Promise.all([
    links.where("intendedRecipientContactId", "==", contactId).get(),
    secrets.where("intendedRecipientContactId", "==", contactId).get(),
  ]);
  const ids = new Set([...rows.docs, ...kept.docs].map((doc) => doc.id));
  for (const id of ids) {
    writer.delete(secrets.doc(id));
    const row = await links.doc(id).get();
    // Updating a missing row would fail the whole account deletion.
    if (!row.exists) continue;
    writer.update(row.ref, {
      intendedRecipientContactId: null,
      openCount: 0,
      likelyHumanOpenCount: 0,
      disabledAt: row.data()?.disabledAt ?? now,
      updatedAt: now,
    });
  }
}
