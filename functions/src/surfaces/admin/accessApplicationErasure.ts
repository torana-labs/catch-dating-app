import type {DeletionWriter} from "../../platform/records/deletionWriter";

/**
 * Queues the deletion of the launch access application. Each review decision
 * is already in adminAuditLogs, which keeps the staff outcome without the
 * applicant's answers.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {string} uid The account being deleted.
 * @param {DeletionWriter} writer Deletion writes.
 */
export function queueAccessApplicationErasure(
  db: FirebaseFirestore.Firestore,
  uid: string,
  writer: DeletionWriter
): void {
  writer.delete(db.collection("accessApplications").doc(uid));
}
