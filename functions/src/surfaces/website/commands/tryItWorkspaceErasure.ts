import type {DeletionWriter} from "../../../platform/records/deletionWriter";

/**
 * Queues the deletion of the account's try-it workspace pointer.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {string} uid The account being deleted.
 * @param {DeletionWriter} writer Deletion writes.
 */
export function queueTryItWorkspaceErasure(
  db: FirebaseFirestore.Firestore,
  uid: string,
  writer: DeletionWriter
): void {
  writer.delete(db.collection("tryItWorkspaces").doc(uid));
}
