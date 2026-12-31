import {pushInstallationsQuery} from "../../platform/push/consumerPushToken";
import type {TryItWorkspaceDocument} from
  "../../platform/generated/firestoreAdminTypes";

/**
 * When a try-it workspace has become its owner's organizer: the expiry sweep
 * keeps it, and Admin's Stopped drafts reads it as claimed.
 */
type KeptReason = NonNullable<TryItWorkspaceDocument["keptReason"]>;

/**
 * Why a due workspace's organizer must stay, or null when it is still the
 * untouched private profile the try-it tools made.
 * @return {KeptReason|null} The reason, or null.
 */
export function reasonToKeep(organizer: Record<string, unknown>, uid: string,
  hasEvents: boolean, openedInHost: boolean): KeptReason | null {
  if (organizer.ownerUserId !== uid) return "not_owner";
  const page = organizer.publicPage as {publishStatus?: unknown} | undefined;
  if (page?.publishStatus !== "draft") return "published";
  if (Array.isArray(organizer.hostUserIds) &&
      organizer.hostUserIds.some((host) => host !== uid)) {
    return "team_member";
  }
  if (hasEvents) return "has_events";
  if (openedInHost) return "owner_kept";
  return null;
}

/** Whether the owner is signed in to the Host app on any device. */
export function usesHostApp(
  installations: FirebaseFirestore.QuerySnapshot): boolean {
  return installations.docs.some((doc) => doc.data().appRole === "host");
}

/**
 * Whether a try-it draft's owner has claimed it: it was already kept, or the
 * next expiry sweep would keep it because they opened the Host app, published
 * it or added a teammate.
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
  return reasonToKeep(organizer, draft.uid, false,
    usesHostApp(installations)) !== null;
}
