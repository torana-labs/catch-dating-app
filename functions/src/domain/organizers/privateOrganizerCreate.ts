import {HttpsError} from "firebase-functions/v2/https";
import type {OrganizerDocument} from
  "../../platform/generated/firestoreAdminTypes";

/**
 * Creates an organizer that no one owns yet and that has no public page,
 * inside the caller's transaction. Sales imports build the document from a
 * reviewed row; the write stays with organizers, which owns the collection.
 * A document with a public page is refused: publishing is a separate,
 * reviewed step.
 * @param {FirebaseFirestore.Transaction} tx Caller's transaction.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {string} organizerId New organizer id.
 * @param {OrganizerDocument} document Built organizer document.
 */
export function stagePrivateOrganizerCreate(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  organizerId: string,
  document: OrganizerDocument,
): void {
  if ((document as {publicPage?: unknown}).publicPage !== undefined) {
    throw new HttpsError("failed-precondition",
      "A private organizer cannot carry a public page.");
  }
  tx.create(db.collection("organizers").doc(organizerId), document);
}
