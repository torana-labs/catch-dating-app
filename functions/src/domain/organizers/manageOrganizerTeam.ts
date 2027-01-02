import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import {requireAuth} from "../../platform/access/auth";
import type {OrganizerDocument} from "../../platform/generated/firestoreAdminTypes";
import type {AddOrganizerManagerCallablePayload} from
  "../../platform/generated/addOrganizerManagerCallablePayload";
import type {SetOrganizerHostPermissionsCallablePayload} from
  "../../platform/generated/setOrganizerHostPermissionsCallablePayload";
import type {RemoveOrganizerManagerCallablePayload} from
  "../../platform/generated/removeOrganizerManagerCallablePayload";
import type {TransferOrganizerOwnershipCallablePayload} from
  "../../platform/generated/transferOrganizerOwnershipCallablePayload";
import {
  validateAddOrganizerManagerCallablePayload,
} from "../../platform/generated/validators/addOrganizerManagerInput";
import {
  validateRemoveOrganizerManagerCallablePayload,
} from "../../platform/generated/validators/removeOrganizerManagerInput";
import {
  validateSetOrganizerHostPermissionsCallablePayload,
} from
  "../../platform/generated/validators/setOrganizerHostPermissionsInput";
import {
  validateTransferOrganizerOwnershipCallablePayload,
} from
  "../../platform/generated/validators/transferOrganizerOwnershipInput";
import {requireDoc, validateCallableWithAjv} from "../../platform/callables/validation";
import {checkRateLimit as defaultCheckRateLimit} from "../../platform/callables/rateLimit";
import {
  activeOrganizerTeamMembershipPatch,
  organizerRelationshipId,
} from "../../platform/access/relationshipDocuments";
import {
  isOrganizerOwner,
  organizerHostProfiles,
  organizerManagerUserIds,
} from "../../platform/access/organizerHosts";
import {nextHostAgentPermissions, nextHostPermissions,
  type OrganizerPermission} from
  "../../platform/access/organizerPermissions";
import {
  professionalHostSnapshot,
} from "../../platform/access/hostProfiles";
import {stageOrganizerAccessGrants} from
  "../access/organizerAccessGrants";
import {BRAND} from "../../platform/generated/brand";
import {organizerOwner} from "../../platform/callables/policies";
import {callable} from "../../platform/callables/callable";

interface ManageOrganizerTeamDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit?: typeof defaultCheckRateLimit;
}

const defaultDeps: ManageOrganizerTeamDeps = {
  firestore: () => admin.firestore(),
  checkRateLimit: defaultCheckRateLimit,
};

export async function addOrganizerManagerHandler(
  request: CallableRequest<unknown>,
  deps: ManageOrganizerTeamDeps = defaultDeps
): Promise<{added: boolean}> {
  const callerUid = requireAuth(request);
  const data = validateCallableWithAjv<AddOrganizerManagerCallablePayload>(
    request,
    validateAddOrganizerManagerCallablePayload,
    normalizeTeamPayload
  );
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, callerUid, "addOrganizerManager", {
    maxRequests: 20, windowMs: 60 * 1000,
  });
  const targetUid = await resolveTargetUid(db, data);
  await db.runTransaction(async (tx) => {
    const organizerRef = db.collection("organizers").doc(data.organizerId);
    const targetUserRef = db.collection("users").doc(targetUid);
    const targetHostProfileRef = db.collection("hostProfiles").doc(targetUid);
    const callerDeletedRef = db.collection("deletedUsers").doc(callerUid);
    const targetDeletedRef = db.collection("deletedUsers").doc(targetUid);
    const teamRef = db.collection("organizerTeamMemberships")
      .doc(organizerRelationshipId(data.organizerId, targetUid));
    const [
      organizerSnap,
      targetUserSnap,
      targetHostProfileSnap,
      callerDeletedSnap,
      targetDeletedSnap,
    ] = await Promise.all([
      tx.get(organizerRef),
      tx.get(targetUserRef),
      tx.get(targetHostProfileRef),
      tx.get(callerDeletedRef),
      tx.get(targetDeletedRef),
    ]);
    assertOwner(organizerSnap, callerDeletedSnap, callerUid);
    if (!targetUserSnap.exists && !targetHostProfileSnap.exists) {
      throw new HttpsError("not-found",
        "We couldn't find that profile. It may have been removed.");
    }
    if (targetDeletedSnap.exists) {
      throw new HttpsError(
        "failed-precondition",
        "This account cannot manage organizers."
      );
    }
    const organizer = requireDoc<OrganizerDocument>(
      organizerSnap,
      "OrganizerDocument"
    );
    const isNew = !organizerManagerUserIds(organizer).includes(targetUid);
    // What a host can do changes only on their own screen: an invite with
    // nothing on must never clear someone who is already here.
    if (!isNew && data.permissions) {
      throw new HttpsError("already-exists",
        "They're already on your team.");
    }
    const ids = uniqueStrings([
      ...organizerManagerUserIds(organizer),
      targetUid,
    ]);
    // The team sees the member's own host name, never their guest profile
    // (host team access spec, decision 7). A member with no host profile
    // shows the placeholder until Host asks them for a name.
    const profile = professionalHostSnapshot({
      uid: targetUid,
      hostProfileSnap: targetHostProfileSnap,
      role: "host",
    });
    const profiles = [
      ...organizerHostProfiles(organizer)
        .filter((host) => host.uid !== targetUid),
      profile,
    ].sort((a, b) => ids.indexOf(a.uid) - ids.indexOf(b.uid));
    const team = {hostUserIds: ids, hostProfiles: profiles};
    // Someone new starts with nothing on but what the owner chose.
    const patch = {...team, hostPermissions: nextHostPermissions(organizer,
      {...organizer, ...team},
      isNew ? {[targetUid]: data.permissions ?? []} : {})};
    tx.update(organizerRef, patch);
    // The new manager's access commits with the organiser (#2474 step 3).
    stageOrganizerAccessGrants(tx, db, {organizerId: data.organizerId,
      before: organizer, after: {...organizer, ...patch},
      grantedBy: callerUid, updatedAt: admin.firestore.Timestamp.now()});
    tx.set(teamRef, activeOrganizerTeamMembershipPatch({
      organizerId: data.organizerId,
      uid: targetUid,
      role: "manager",
    }), {merge: true});
  });
  return {added: true};
}

export async function removeOrganizerManagerHandler(
  request: CallableRequest<unknown>,
  deps: ManageOrganizerTeamDeps = defaultDeps
): Promise<{removed: boolean}> {
  const callerUid = requireAuth(request);
  const data = validateCallableWithAjv<RemoveOrganizerManagerCallablePayload>(
    request,
    validateRemoveOrganizerManagerCallablePayload,
    normalizeTeamPayload
  );
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, callerUid, "removeOrganizerManager", {
    maxRequests: 20, windowMs: 60 * 1000,
  });
  await db.runTransaction(async (tx) => {
    const organizerRef = db.collection("organizers").doc(data.organizerId);
    const callerDeletedRef = db.collection("deletedUsers").doc(callerUid);
    const teamRef = db.collection("organizerTeamMemberships")
      .doc(organizerRelationshipId(data.organizerId, data.uid));
    const [organizerSnap, callerDeletedSnap, teamSnap] =
      await Promise.all([
        tx.get(organizerRef),
        tx.get(callerDeletedRef),
        tx.get(teamRef),
      ]);
    assertOwner(organizerSnap, callerDeletedSnap, callerUid);
    const organizer = requireDoc<OrganizerDocument>(
      organizerSnap,
      "OrganizerDocument"
    );
    if (isOrganizerOwner(organizer, data.uid)) {
      throw new HttpsError(
        "failed-precondition",
        "Transfer ownership before removing the organizer owner."
      );
    }
    const team = {
      hostUserIds: organizerManagerUserIds(organizer)
        .filter((uid) => uid !== data.uid),
      hostProfiles: organizerHostProfiles(organizer)
        .filter((host) => host.uid !== data.uid),
    };
    const after = {...organizer, ...team};
    const patch = {...team,
      hostPermissions: nextHostPermissions(organizer, after),
      hostAgentPermissions: nextHostAgentPermissions(organizer, after)};
    tx.update(organizerRef, patch);
    // The removal is in force for rules the moment it commits (#2474).
    stageOrganizerAccessGrants(tx, db, {organizerId: data.organizerId,
      before: organizer, after: {...organizer, ...patch},
      grantedBy: callerUid, updatedAt: admin.firestore.Timestamp.now()});
    // Managers added before memberships were kept have no record to close.
    if (teamSnap.exists) {
      tx.update(teamRef, {
        status: "removed",
        removedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    }
  });
  return {removed: true};
}

/**
 * Replaces what one host can do, and what that host's agents may do of it
 * (null for all of it). Only the owner may, and never for itself.
 */
export async function setOrganizerHostPermissionsHandler(
  request: CallableRequest<unknown>,
  deps: ManageOrganizerTeamDeps = defaultDeps
): Promise<{permissions: OrganizerPermission[];
  agentPermissions: OrganizerPermission[] | null}> {
  const callerUid = requireAuth(request);
  const data = validateCallableWithAjv<
    SetOrganizerHostPermissionsCallablePayload
  >(
    request,
    validateSetOrganizerHostPermissionsCallablePayload,
    normalizeTeamPayload
  );
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, callerUid, "setOrganizerHostPermissions", {
    maxRequests: 30, windowMs: 60 * 1000,
  });
  return db.runTransaction(async (tx) => {
    const organizerRef = db.collection("organizers").doc(data.organizerId);
    const [organizerSnap, callerDeletedSnap] = await Promise.all([
      tx.get(organizerRef),
      tx.get(db.collection("deletedUsers").doc(callerUid)),
    ]);
    assertOwner(organizerSnap, callerDeletedSnap, callerUid);
    const organizer = requireDoc<OrganizerDocument>(
      organizerSnap,
      "OrganizerDocument"
    );
    if (isOrganizerOwner(organizer, data.uid)) {
      throw new HttpsError("failed-precondition",
        "The owner can already do everything.");
    }
    if (!organizerManagerUserIds(organizer).includes(data.uid)) {
      throw new HttpsError("not-found", "That host is no longer on the team.");
    }
    const patch = {hostPermissions: nextHostPermissions(organizer, organizer,
      {[data.uid]: data.permissions}),
    hostAgentPermissions: nextHostAgentPermissions(organizer, organizer,
      {[data.uid]: data.agentPermissions})};
    tx.update(organizerRef, patch);
    // Rules read the same list from the moment this commits.
    stageOrganizerAccessGrants(tx, db, {organizerId: data.organizerId,
      before: organizer, after: {...organizer, ...patch},
      grantedBy: callerUid, updatedAt: admin.firestore.Timestamp.now()});
    const limit = patch.hostAgentPermissions[data.uid];
    return {permissions: [...patch.hostPermissions[data.uid]],
      agentPermissions: limit ? [...limit] : null};
  });
}

export async function transferOrganizerOwnershipHandler(
  request: CallableRequest<unknown>,
  deps: ManageOrganizerTeamDeps = defaultDeps
): Promise<{transferred: boolean}> {
  const callerUid = requireAuth(request);
  const data = validateCallableWithAjv<
    TransferOrganizerOwnershipCallablePayload
  >(
    request,
    validateTransferOrganizerOwnershipCallablePayload,
    normalizeTeamPayload
  );
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, callerUid, "transferOrganizerOwnership", {
    maxRequests: 5, windowMs: 60 * 1000,
  });
  await db.runTransaction(async (tx) => {
    const organizerRef = db.collection("organizers").doc(data.organizerId);
    const targetUserRef = db.collection("users").doc(data.uid);
    const targetHostProfileRef = db.collection("hostProfiles").doc(data.uid);
    const callerDeletedRef = db.collection("deletedUsers").doc(callerUid);
    const targetDeletedRef = db.collection("deletedUsers").doc(data.uid);
    const previousTeamRef = db.collection("organizerTeamMemberships")
      .doc(organizerRelationshipId(data.organizerId, callerUid));
    const nextTeamRef = db.collection("organizerTeamMemberships")
      .doc(organizerRelationshipId(data.organizerId, data.uid));
    const [
      organizerSnap,
      targetUserSnap,
      targetHostProfileSnap,
      callerDeletedSnap,
      targetDeletedSnap,
    ] = await Promise.all([
      tx.get(organizerRef),
      tx.get(targetUserRef),
      tx.get(targetHostProfileRef),
      tx.get(callerDeletedRef),
      tx.get(targetDeletedRef),
    ]);
    assertOwner(organizerSnap, callerDeletedSnap, callerUid);
    if (callerUid === data.uid) return;
    if (!targetUserSnap.exists && !targetHostProfileSnap.exists) {
      throw new HttpsError("not-found",
        "We couldn't find that profile. It may have been removed.");
    }
    if (targetDeletedSnap.exists) {
      throw new HttpsError(
        "failed-precondition",
        "This account cannot own organizers."
      );
    }
    const organizer = requireDoc<OrganizerDocument>(
      organizerSnap,
      "OrganizerDocument"
    );
    if (!organizerManagerUserIds(organizer).includes(data.uid)) {
      throw new HttpsError(
        "failed-precondition",
        "Ownership can be transferred only to an existing manager."
      );
    }
    // The new owner's public host name comes from their host profile only,
    // never their guest profile (host team access spec, decision 7).
    const targetProfile = professionalHostSnapshot({
      uid: data.uid,
      hostProfileSnap: targetHostProfileSnap,
      role: "owner",
    });
    const profiles = organizerHostProfiles(organizer).map((host) => {
      if (host.uid === callerUid) return {...host, role: "host" as const};
      if (host.uid === data.uid) return {...targetProfile, role: "owner"};
      return host;
    });
    const ids = uniqueStrings([
      data.uid,
      callerUid,
      ...organizerManagerUserIds(organizer),
    ]);
    // The previous owner stays on the team with everything on, until the new
    // owner changes it.
    const after = {...organizer, ownerUserId: data.uid, hostUserId: data.uid,
      hostUserIds: ids};
    const hostPermissions = nextHostPermissions(organizer, after);
    const patch = {
      hostPermissions,
      "hostAgentPermissions": nextHostAgentPermissions(organizer, after),
      "ownerUserId": data.uid,
      "hostUserId": data.uid,
      "hostName": targetProfile.displayName,
      "hostAvatarUrl": targetProfile.avatarUrl,
      "hostUserIds": ids,
      "hostProfiles": profiles.sort(
        (a, b) => ids.indexOf(a.uid) - ids.indexOf(b.uid)
      ),
      "ownership.state": "transferred",
      "ownership.ownerUserId": data.uid,
      "ownership.primaryHostUserId": data.uid,
      "ownership.hostUserIds": ids,
      "ownership.claimedAt": admin.firestore.FieldValue.serverTimestamp(),
      "ownership.claimedByUid": data.uid,
    };
    tx.update(organizerRef, patch);
    // Both roles change in the transfer's own commit (#2474 step 3).
    stageOrganizerAccessGrants(tx, db, {organizerId: data.organizerId,
      before: organizer, after: {...organizer, ownerUserId: data.uid,
        hostUserId: data.uid, hostUserIds: ids, hostPermissions},
      grantedBy: callerUid, updatedAt: admin.firestore.Timestamp.now()});
    tx.set(previousTeamRef, activeOrganizerTeamMembershipPatch({
      organizerId: data.organizerId,
      uid: callerUid,
      role: "manager",
    }), {merge: true});
    tx.set(nextTeamRef, activeOrganizerTeamMembershipPatch({
      organizerId: data.organizerId,
      uid: data.uid,
      role: "owner",
    }), {merge: true});
  });
  return {transferred: true};
}

function assertOwner(
  organizerSnap: FirebaseFirestore.DocumentSnapshot,
  callerDeletedSnap: FirebaseFirestore.DocumentSnapshot,
  callerUid: string
) {
  if (callerDeletedSnap.exists) {
    throw new HttpsError(
      "failed-precondition",
      "This account cannot manage organizer teams."
    );
  }
  if (!organizerSnap.exists) {
    throw new HttpsError("not-found",
      "We couldn't find that organizer. It may have been removed.");
  }
  const organizer = requireDoc<OrganizerDocument>(
    organizerSnap,
    "OrganizerDocument"
  );
  if (!isOrganizerOwner(organizer, callerUid)) {
    throw new HttpsError(
      "permission-denied",
      "Only the organizer owner can manage the organizer team."
    );
  }
}

async function resolveTargetUid(
  db: FirebaseFirestore.Firestore,
  data: AddOrganizerManagerCallablePayload
): Promise<string> {
  if (typeof data.uid === "string" && data.uid.length > 0) return data.uid;
  const phoneNumber = normalizePhoneNumber(data.phoneNumber);
  if (!phoneNumber) {
    throw new HttpsError(
      "invalid-argument",
      "Provide a manager user id or phone number."
    );
  }
  const snap = await db.collection("users")
    .where("phoneNumber", "==", phoneNumber).limit(2).get();
  if (snap.empty) {
    throw new HttpsError("not-found",
      `No ${BRAND.name} profile uses that phone.`);
  }
  if (snap.docs.length > 1) {
    throw new HttpsError(
      "failed-precondition",
      "More than one profile uses that phone."
    );
  }
  return snap.docs[0].id;
}

function normalizeTeamPayload(data: unknown): unknown {
  if (typeof data !== "object" || data === null || Array.isArray(data)) {
    return data;
  }
  const result = {...data} as Record<string, unknown>;
  for (const field of ["organizerId", "uid", "phoneNumber"]) {
    if (typeof result[field] === "string") {
      result[field] = result[field].trim();
    }
  }
  return result;
}

function normalizePhoneNumber(value: unknown): string | null {
  if (typeof value !== "string") return null;
  const normalized = value.replace(/[^\d+]/g, "");
  if (normalized.length === 0) return null;
  if (normalized.startsWith("+")) return normalized;
  const withoutLeadingZero = normalized.replace(/^0+/, "");
  if (withoutLeadingZero.length === 10) return `+91${withoutLeadingZero}`;
  return withoutLeadingZero;
}

function uniqueStrings(values: string[]): string[] {
  return [...new Set(values.filter((value) => value.length > 0))];
}

export const addOrganizerManager = callable({
  name: "addOrganizerManager",
  policy: organizerOwner,
  input: validateAddOrganizerManagerCallablePayload,
  handler: (request) => addOrganizerManagerHandler(request),
});
export const removeOrganizerManager = callable({
  name: "removeOrganizerManager",
  policy: organizerOwner,
  input: validateRemoveOrganizerManagerCallablePayload,
  handler: (request) => removeOrganizerManagerHandler(request),
});
export const setOrganizerHostPermissions = callable({
  name: "setOrganizerHostPermissions",
  policy: organizerOwner,
  input: validateSetOrganizerHostPermissionsCallablePayload,
  handler: (request) => setOrganizerHostPermissionsHandler(request),
});
export const transferOrganizerOwnership = callable({
  name: "transferOrganizerOwnership",
  policy: organizerOwner,
  input: validateTransferOrganizerOwnershipCallablePayload,
  handler: (request) => transferOrganizerOwnershipHandler(request),
});
