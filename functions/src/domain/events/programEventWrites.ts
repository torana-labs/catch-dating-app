import {programFunctionUpdate} from "../../platform/records/programEvents";

/**
 * Saves what a program's door, replies or invitations change on one of its
 * functions. A function is an event, so this is the one way the rest of the
 * program's code writes it.
 * @param {FirebaseFirestore.Transaction} tx The transaction.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {string} functionId The function, which is the event's id.
 * @param {object} change What changes, its new revision and the time.
 */
export function updateProgramEvent(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  functionId: string,
  {patch, revision, now}: {
    patch: Parameters<typeof programFunctionUpdate>[0];
    revision: number;
    now: FirebaseFirestore.Timestamp;
  },
): void {
  tx.update(db.collection("events").doc(functionId),
    programFunctionUpdate(patch, revision, now));
}
