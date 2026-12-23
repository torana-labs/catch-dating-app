import type {TakedownRequestDocument} from
  "../../shared/generated/firestoreAdminTypes";
import {TAKEDOWN_REQUESTS_COLLECTION} from "../../takedownRequests/model";

/** Stages a listing request after one reviewed step. */
export function stageTakedownRequest(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  requestId: string,
  request: TakedownRequestDocument
): void {
  tx.set(db.collection(TAKEDOWN_REQUESTS_COLLECTION).doc(requestId), request);
}
