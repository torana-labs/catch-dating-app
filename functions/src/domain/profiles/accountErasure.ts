import type {DeletionWriter} from "../../platform/records/deletionWriter";

/**
 * Queues the deletion of the account's profile records.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {string} uid The account being deleted.
 * @param {DeletionWriter} writer Deletion writes.
 */
export function queueProfileErasure(
  db: FirebaseFirestore.Firestore,
  uid: string,
  writer: DeletionWriter
): void {
  writer.delete(db.collection("publicProfiles").doc(uid));
  writer.delete(db.collection("onboarding_drafts").doc(uid));
  writer.delete(db.collection("participantIntakeProfiles").doc(uid));
}

/**
 * The fixed shape of `users/{uid}` after account deletion. Readers need only
 * `deleted`/`deletedAt` (every server gate and audience builder), a
 * non-personal display name for staff inboxes and the people index, and the
 * three fields the app's profile model requires (`name`, `phoneNumber`,
 * `profileComplete`) so a listener that fires before sign-out still parses.
 */
export const DELETED_USER_PROFILE_KEYS = [
  "deleted",
  "deletedAt",
  "name",
  "displayName",
  "phoneNumber",
  "profileComplete",
] as const;

/**
 * Builds the account-deletion tombstone for `users/{uid}`.
 * @param {FirebaseFirestore.FieldValue} now Server timestamp sentinel.
 * @return {Record<string, unknown>} The full replacement document.
 */
export function deletedUserProfileTombstone(
  now: FirebaseFirestore.FieldValue
): Record<(typeof DELETED_USER_PROFILE_KEYS)[number], unknown> {
  return {
    deleted: true,
    deletedAt: now,
    name: "Deleted user",
    displayName: "Deleted user",
    phoneNumber: "",
    profileComplete: false,
  };
}

/**
 * Replaces `users/{uid}` with the tombstone: every field not in it is gone,
 * including any field added to the profile later.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {string} uid The account being deleted.
 * @param {FirebaseFirestore.FieldValue} now Server timestamp sentinel.
 * @param {DeletionWriter} writer Deletion writes.
 */
export function queueDeletedUserTombstone(
  db: FirebaseFirestore.Firestore,
  uid: string,
  now: FirebaseFirestore.FieldValue,
  writer: DeletionWriter
): void {
  writer.set(db.collection("users").doc(uid), deletedUserProfileTombstone(now));
}
