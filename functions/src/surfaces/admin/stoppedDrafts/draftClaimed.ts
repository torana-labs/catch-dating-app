import {pushInstallationsQuery} from
  "../../../platform/push/consumerPushToken";
import type {TryItWorkspaceDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {reasonToKeep} from "../../website/commands/workspaceExpiry";

/**
 * Whether a try-it draft's owner has claimed it: it was already kept, or it
 * would be the next time the expiry sweep looked, because they opened the
 * Host app, published it or added a teammate.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {TryItWorkspaceDocument} draft The workspace record.
 * @param {Record<string, unknown>|undefined} organizer Its organizer.
 * @return {Promise<boolean>} True once claimed.
 */
export async function draftClaimed(db: FirebaseFirestore.Firestore,
  draft: TryItWorkspaceDocument,
  organizer: Record<string, unknown> | undefined): Promise<boolean> {
  if (draft.state === "kept") return true;
  if (!organizer) return false;
  const installations = await pushInstallationsQuery(db, draft.uid).get();
  return reasonToKeep(organizer, draft.uid, false, installations.docs.some(
    (doc) => doc.data().appRole === "host")) !== null;
}
