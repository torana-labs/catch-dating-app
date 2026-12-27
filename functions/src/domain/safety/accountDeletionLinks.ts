import type {DeletionWriter} from "../../platform/records/deletionWriter";
import {linksSentTo} from "../../platform/links/siteLinks";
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
 * The account's contact records, and the ones merged with them either way
 * round: an invitation keeps the id of the contact it was sent to, and a
 * merge doesn't have to link both. A contact linked to someone else stays
 * out.
 * @param {Db} db Firestore.
 * @param {string} uid The account being deleted.
 * @return {Promise<string[]>} Contact ids.
 */
async function accountContactIds(db: Db, uid: string): Promise<string[]> {
  const contacts = db.collection("organizerContacts");
  const found = new Set<string>();
  let next: FirebaseFirestore.DocumentSnapshot[] =
    (await contacts.where("linkedUid", "==", uid).get()).docs;
  while (next.length > 0) {
    const added = next.filter((contact) => {
      const known = found.has(contact.id);
      found.add(contact.id);
      return !known;
    });
    const merged = await Promise.all(added.map(async (contact) => {
      const into = contact.data()?.mergedIntoContactId;
      const [sources, survivor] = await Promise.all([
        contacts.where("mergedIntoContactId", "==", contact.id).get(),
        typeof into === "string" ? contacts.doc(into).get() : null,
      ]);
      return [...sources.docs, ...(survivor?.exists ? [survivor] : [])];
    }));
    next = merged.flat().filter((contact) =>
      (contact.data()?.linkedUid ?? uid) === uid);
  }
  return [...found];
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
  for (const id of await accountContactIds(db, uid)) {
    await contextSteps.queueSentInviteErasure(db, id, writer);
    await queueSiteLinks(linksSentTo(db, {kind: "organizerContact", id}),
      writer);
  }
}
