import * as admin from "firebase-admin";
import type {DeletionWriter} from "../platform/deletionWriter";
import {linksSentTo} from "../platform/links/siteLinks";

type Db = FirebaseFirestore.Firestore;

/** Deletes site links and their opens, which a deleted link would leave. */
async function queueSiteLinks(query: FirebaseFirestore.Query,
  writer: DeletionWriter): Promise<void> {
  for (const link of (await query.get()).docs) {
    const opens = await link.ref.collection("trackedLinkEvents").get();
    opens.docs.forEach((open) => writer.delete(open.ref));
    writer.delete(link.ref);
  }
}

/**
 * Takes a deleted account out of event invitation links.
 *
 * An invitation sent to them stops working, and its token, recipient and
 * opens go. A link they shared keeps its totals and its own address, and no
 * longer says whose it is; its site link names them, so that one goes.
 *
 * The people moved from `eventInviteLinks` to `eventInviteLinkSecrets`; both
 * are searched, because links made before that keep them on the row.
 * @param {object} params Inputs.
 * @param {Db} params.db Firestore.
 * @param {string} params.uid The account being deleted.
 * @param {DeletionWriter} params.writer Deletion writes.
 */
export async function queueInvitationLinkCleanup(params: {
  db: Db;
  uid: string;
  writer: DeletionWriter;
}): Promise<void> {
  const {db, uid, writer} = params;
  const links = db.collection("eventInviteLinks");
  const secrets = db.collection("eventInviteLinkSecrets");
  const now = admin.firestore.FieldValue.serverTimestamp();

  const [ownedRows, ownedSecrets, contacts] = await Promise.all([
    links.where("ownerUid", "==", uid).get(),
    secrets.where("ownerUid", "==", uid).get(),
    db.collection("organizerContacts").where("linkedUid", "==", uid).get(),
  ]);
  ownedRows.forEach((doc) => writer.update(doc.ref, {
    ownerUid: null,
    ownerContactId: null,
    // An earlier referral link also names its owner as the host.
    ...(doc.data().hostUid === uid ? {hostUid: doc.data().organizerId} : {}),
    updatedAt: now,
  }));
  ownedSecrets.forEach((doc) => writer.update(doc.ref,
    {ownerUid: null, ownerContactId: null, updatedAt: now}));
  await queueSiteLinks(linksSentTo(db, {kind: "appUser", id: uid}), writer);

  for (const contact of contacts.docs) {
    const [rows, kept] = await Promise.all([
      links.where("intendedRecipientContactId", "==", contact.id).get(),
      secrets.where("intendedRecipientContactId", "==", contact.id).get(),
    ]);
    const ids = [...new Set([...rows.docs, ...kept.docs]
      .map((doc) => doc.id))];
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
    await queueSiteLinks(linksSentTo(db,
      {kind: "organizerContact", id: contact.id}), writer);
  }
}
