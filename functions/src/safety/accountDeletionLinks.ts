import type {DeletionWriter} from "../platform/deletionWriter";
import {linksSentTo} from "../platform/links/siteLinks";
import type {AccountDeletionContextSteps} from "./accountDeletion";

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
 * Takes a deleted account out of event invitation links and the site links
 * that carried them, both as someone who shared one and as someone sent one.
 * @param {object} params Inputs.
 * @param {Db} params.db Firestore.
 * @param {string} params.uid The account being deleted.
 * @param {DeletionWriter} params.writer Deletion writes.
 * @param {object} params.contextSteps The steps events owns.
 */
export async function queueInvitationLinkCleanup(params: {
  db: Db;
  uid: string;
  writer: DeletionWriter;
  contextSteps: Pick<AccountDeletionContextSteps,
    "queueInviteOwnerErasure" | "queueSentInviteErasure">;
}): Promise<void> {
  const {db, uid, writer, contextSteps} = params;
  await contextSteps.queueInviteOwnerErasure(db, uid, writer);
  await queueSiteLinks(linksSentTo(db, {kind: "appUser", id: uid}), writer);
  const contacts = await db.collection("organizerContacts")
    .where("linkedUid", "==", uid).get();
  for (const contact of contacts.docs) {
    await contextSteps.queueSentInviteErasure(db, contact.id, writer);
    await queueSiteLinks(linksSentTo(db,
      {kind: "organizerContact", id: contact.id}), writer);
  }
}
