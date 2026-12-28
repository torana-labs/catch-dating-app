/**
 * Organiser access grants (issue #2474 step 3): one
 * accessGrants/organizer__{organizerId}__{uid} document per organiser owner
 * and manager. It mirrors the organiser's canonical hostUserId, ownerUserId
 * and hostUserIds, and what hostPermissions lets each of them do. It is
 * derived with the helpers the callables use and staged on the transaction
 * of every command that changes them. Security rules, which
 * can only get() a known id, and the payout owner query read it; callables
 * keep reading the fields it mirrors, so all share one definition of
 * organiser owner and manager. Team edges grant nothing on their own.
 */

import {isDeepStrictEqual} from "node:util";
import {BEFORE_PERMISSIONS} from
  "../../platform/generated/organizerPermissionMap";
import type {
  AccessGrantDocument,
  OrganizerDocument,
} from "../../platform/generated/firestoreAdminTypes";
import {
  organizerManagerUserIds,
  organizerOwnerUserId,
} from "../../platform/access/organizerHosts";
import {organizerPermissionsOf, type OrganizerPermission} from
  "../../platform/access/organizerPermissions";
import {
  accessGrantId,
  accessGrantsCollection,
  type AccessGrantWriter,
} from "./programAccessGrants";

export type OrganizerAccessRole = "owner" | "manager";

/** The organiser access document's id. */
export function organizerAccessGrantId(organizerId: string, uid: string):
  string {
  return accessGrantId("organizer", organizerId, uid);
}

/**
 * The access document for one organiser owner or manager. It never
 * expires: removal deletes it.
 * @param {object} params The grant.
 * @param {string} params.organizerId The organiser.
 * @param {string} params.uid The account.
 * @param {OrganizerAccessRole} params.role owner or manager.
 * @param {OrganizerPermission[]} params.permissions What it can do.
 * @param {string|null} params.grantedBy Who made the change; null for a
 *   system or migration write.
 * @param {FirebaseFirestore.Timestamp} params.updatedAt When it commits.
 * @return {AccessGrantDocument} The document.
 */
export function organizerAccessGrant(params: {
  organizerId: string;
  uid: string;
  role: OrganizerAccessRole;
  permissions: OrganizerPermission[];
  grantedBy: string | null;
  updatedAt: FirebaseFirestore.Timestamp;
}): AccessGrantDocument {
  return {
    scopeType: "organizer",
    scopeId: params.organizerId,
    uid: params.uid,
    organizerId: params.organizerId,
    role: params.role,
    status: "active",
    activeFromMillis: 0,
    expiresAtMillis: null,
    reach: {organizerPermissions: params.permissions},
    assignments: [],
    grantedBy: params.grantedBy,
    revision: 0,
    updatedAt: params.updatedAt,
    version: 1,
  };
}

/**
 * The organiser's access holders from its manager fields, as the fields read
 * once the command commits: the owner (organizerOwnerUserId: ownerUserId,
 * else the legacy hostUserId) as owner, every other id
 * organizerManagerUserIds names as manager. These are the same helpers
 * isOrganizerManager and isOrganizerOwner use, so the access documents, the
 * callables and the rules share one definition of organiser manager.
 * @param {object} organizer The organiser's manager fields.
 * @return {Map<string, OrganizerAccessRole>} uid to role.
 */
export function organizerAccessHolders(organizer: {
  hostUserId?: string | null;
  ownerUserId?: string | null;
  hostUserIds?: string[] | null;
  hostPermissions?: Record<string, readonly string[]> | null;
} | undefined | null): Map<string, OrganizerAccessRole> {
  const holders = new Map<string, OrganizerAccessRole>();
  if (!organizer) return holders;
  const fields = organizer as unknown as OrganizerDocument;
  const owner = organizerOwnerUserId(fields);
  for (const uid of organizerManagerUserIds(fields)) {
    holders.set(uid, uid === owner ? "owner" : "manager");
  }
  return holders;
}

/**
 * Stages the organiser's access documents on the caller's transaction or
 * batch so they match its manager fields after the command: set for every
 * holder (idempotent, so a holder written before these writers existed is
 * repaired too), deleted for everyone who held access before and holds none
 * now. Call it after every read, with the fields as
 * they were read and as they will be written.
 * @param {AccessGrantWriter} writer The caller's transaction or batch.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {object} params The change.
 * @param {string} params.organizerId The organiser.
 * @param {object|null} params.before The manager fields as read, or null for
 *   a new organiser.
 * @param {object|null} params.after The manager fields as written, or null
 *   when the organiser is deleted.
 * @param {string|null} params.grantedBy Who made the change.
 * @param {FirebaseFirestore.Timestamp} params.updatedAt When it commits.
 */
export function stageOrganizerAccessGrants(writer: AccessGrantWriter,
  db: FirebaseFirestore.Firestore, params: {
    organizerId: string;
    before: Parameters<typeof organizerAccessHolders>[0];
    after: Parameters<typeof organizerAccessHolders>[0];
    grantedBy: string | null;
    updatedAt: FirebaseFirestore.Timestamp;
  }): void {
  const before = organizerAccessHolders(params.before);
  const after = organizerAccessHolders(params.after);
  const tx = writer as FirebaseFirestore.Transaction;
  const ref = (uid: string) => db.collection(accessGrantsCollection)
    .doc(organizerAccessGrantId(params.organizerId, uid));
  const held = (organizer: typeof params.after, uid: string) =>
    organizerPermissionsOf(organizer as unknown as OrganizerDocument, uid);
  for (const [uid, role] of after) {
    const grant = organizerAccessGrant({organizerId: params.organizerId,
      uid, role, grantedBy: params.grantedBy, updatedAt: params.updatedAt,
      permissions: held(params.after, uid)});
    if (role === "manager" && before.get(uid) === role &&
        isDeepStrictEqual(held(params.before, uid), [...BEFORE_PERMISSIONS]) &&
        isDeepStrictEqual(held(params.after, uid), [...BEFORE_PERMISSIONS])) {
      // Nobody changed this host, so a document from before permissions keeps
      // naming none: the Host app from then (1.0.9 and older) reads only
      // whole records, and the rules allow that until the document names
      // some. apply_host_permissions.mjs --step grants names them later.
      const unchanged: Partial<AccessGrantDocument> = {...grant};
      delete unchanged.reach;
      tx.set(ref(uid), unchanged, {merge: true});
    } else {
      tx.set(ref(uid), grant);
    }
  }
  for (const uid of before.keys()) {
    if (!after.has(uid)) tx.delete(ref(uid));
  }
}
