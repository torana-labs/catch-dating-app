import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import {isAccountReadyUserProfile} from "../../platform/profiles/profileReadiness";
import {requireAuth} from "../../platform/access/auth";
import type {OrganizerFollowCallablePayload} from
  "../../platform/generated/organizerFollowCallablePayload";
import type {SetOrganizerNotificationPreferenceCallablePayload} from
  "../../platform/generated/setOrganizerNotificationPreferenceCallablePayload";
import {
  validateOrganizerFollowCallablePayload,
} from "../../platform/generated/validators/organizerFollowInput";
import {
  validateSetOrganizerNotificationPreferenceCallablePayload,
} from
  "../../platform/generated/validators/setOrganizerNotificationPreferenceInput";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {checkRateLimit as defaultCheckRateLimit} from "../../platform/callables/rateLimit";
import {
  activeOrganizerFollowPatch,
  organizerRelationshipId,
} from "../../platform/access/relationshipDocuments";
import {normalizeOrganizerIdPayload} from
  "./organizerPayloadNormalization";
import {signedIn} from "../../platform/callables/policies";
import {callable} from "../../platform/callables/callable";
import {readRecord, readRecordIfAny} from
  "../../platform/records/checkedReads";
import {validateOrganizerDocument} from
  "../../platform/generated/validators/organizerDocument";
import {validateOrganizerFollowDocument} from
  "../../platform/generated/validators/organizerFollowDocument";
import {validateUserProfileDocument} from
  "../../platform/generated/validators/userProfileDocument";

interface OrganizerFollowDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit?: typeof defaultCheckRateLimit;
}

const defaultDeps: OrganizerFollowDeps = {
  firestore: () => admin.firestore(),
  checkRateLimit: defaultCheckRateLimit,
};

export async function followOrganizerHandler(
  request: CallableRequest<unknown>,
  deps: OrganizerFollowDeps = defaultDeps
): Promise<{following: boolean}> {
  const uid = requireAuth(request);
  const {organizerId, expectedUid} =
    validateCallableWithAjv<OrganizerFollowCallablePayload>(
      request,
      validateOrganizerFollowCallablePayload,
      normalizeOrganizerIdPayload
    );
  if (expectedUid !== undefined && expectedUid !== uid) {
    throw new HttpsError("aborted", "Your signed-in account changed.");
  }
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, uid, "followOrganizer", {
    maxRequests: 30, windowMs: 60 * 1000,
  });
  await db.runTransaction(async (tx) => {
    const organizerRef = db.collection("organizers").doc(organizerId);
    const userRef = db.collection("users").doc(uid);
    const deletedUserRef = db.collection("deletedUsers").doc(uid);
    const followRef = db.collection("organizerFollows")
      .doc(organizerRelationshipId(organizerId, uid));
    const [
      organizerSnap,
      userSnap,
      deletedUserSnap,
      followSnap,
    ] = await Promise.all([
      tx.get(organizerRef),
      tx.get(userRef),
      tx.get(deletedUserRef),
      tx.get(followRef),
    ]);
    assertCanFollow(organizerSnap, userSnap, deletedUserSnap);
    const organizer = readRecord(organizerSnap, validateOrganizerDocument);
    const previous = readRecordIfAny(followSnap,
      validateOrganizerFollowDocument);
    if (previous?.status !== "active") {
      tx.update(organizerRef, {
        followerCount: (organizer.followerCount ?? 0) + 1,
      });
    }
    tx.set(followRef, activeOrganizerFollowPatch({
      organizerId,
      uid,
      pushNotificationsEnabled: previous?.pushNotificationsEnabled,
    }), {merge: true});
  });
  return {following: true};
}

export async function unfollowOrganizerHandler(
  request: CallableRequest<unknown>,
  deps: OrganizerFollowDeps = defaultDeps
): Promise<{following: boolean}> {
  const uid = requireAuth(request);
  const {organizerId, expectedUid} =
    validateCallableWithAjv<OrganizerFollowCallablePayload>(
      request,
      validateOrganizerFollowCallablePayload,
      normalizeOrganizerIdPayload
    );
  if (expectedUid !== undefined && expectedUid !== uid) {
    throw new HttpsError("aborted", "Your signed-in account changed.");
  }
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, uid, "unfollowOrganizer", {
    maxRequests: 30, windowMs: 60 * 1000,
  });
  await db.runTransaction(async (tx) => {
    const organizerRef = db.collection("organizers").doc(organizerId);
    const followRef = db.collection("organizerFollows")
      .doc(organizerRelationshipId(organizerId, uid));
    const [organizerSnap, followSnap] = await Promise.all([
      tx.get(organizerRef),
      tx.get(followRef),
    ]);
    if (!organizerSnap.exists) {
      throw new HttpsError("not-found", "Organizer not found.");
    }
    const organizer = readRecord(organizerSnap, validateOrganizerDocument);
    const follow = readRecordIfAny(followSnap, validateOrganizerFollowDocument);
    if (follow?.status === "active") {
      tx.update(organizerRef, {
        followerCount: Math.max(0, (organizer.followerCount ?? 0) - 1),
      });
    }
    // Someone who never followed has nothing to end, and a new record here
    // would be a follow without its start.
    if (!followSnap.exists) return;
    tx.update(followRef, {
      status: "inactive",
      pushNotificationsEnabled: false,
      unfollowedAt: admin.firestore.FieldValue.serverTimestamp(),
    });
  });
  return {following: false};
}

export async function setOrganizerNotificationPreferenceHandler(
  request: CallableRequest<unknown>,
  deps: OrganizerFollowDeps = defaultDeps
): Promise<{enabled: boolean}> {
  const uid = requireAuth(request);
  const data = validateCallableWithAjv<
    SetOrganizerNotificationPreferenceCallablePayload
  >(
    request,
    validateSetOrganizerNotificationPreferenceCallablePayload,
    normalizeOrganizerIdPayload
  );
  const db = deps.firestore();
  await deps.checkRateLimit?.(
    db,
    uid,
    "setOrganizerNotificationPreference",
    {maxRequests: 30, windowMs: 60 * 1000}
  );
  await db.runTransaction(async (tx) => {
    const followRef = db.collection("organizerFollows")
      .doc(organizerRelationshipId(data.organizerId, uid));
    const followSnap = await tx.get(followRef);
    if (!followSnap.exists || followSnap.data()?.status !== "active") {
      throw new HttpsError(
        "failed-precondition",
        "Follow this organizer before enabling notifications."
      );
    }
    tx.update(followRef, {pushNotificationsEnabled: data.enabled});
  });
  return {enabled: data.enabled};
}

function assertCanFollow(
  organizerSnap: FirebaseFirestore.DocumentSnapshot,
  userSnap: FirebaseFirestore.DocumentSnapshot,
  deletedUserSnap: FirebaseFirestore.DocumentSnapshot
) {
  if (!organizerSnap.exists) {
    throw new HttpsError("not-found", "Organizer not found.");
  }
  if (!userSnap.exists) {
    throw new HttpsError("not-found", "User profile not found.");
  }
  if (deletedUserSnap.exists) {
    throw new HttpsError(
      "failed-precondition",
      "This account cannot follow organizers."
    );
  }
  const user = readRecord(userSnap, validateUserProfileDocument);
  if (!isAccountReadyUserProfile(user, "organizerFollow")) {
    throw new HttpsError(
      "failed-precondition",
      "Add your name and verified phone before following organizers."
    );
  }
}

export const followOrganizer = callable({
  name: "followOrganizer",
  policy: signedIn,
  input: validateOrganizerFollowCallablePayload,
  handler: (request) => followOrganizerHandler(request),
});
export const unfollowOrganizer = callable({
  name: "unfollowOrganizer",
  policy: signedIn,
  input: validateOrganizerFollowCallablePayload,
  handler: (request) => unfollowOrganizerHandler(request),
});
export const setOrganizerNotificationPreference = callable({
  name: "setOrganizerNotificationPreference",
  policy: signedIn,
  input: validateSetOrganizerNotificationPreferenceCallablePayload,
  handler: (request) => setOrganizerNotificationPreferenceHandler(request),
});
