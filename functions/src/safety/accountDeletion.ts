import type {CallableRequest} from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import {checkRateLimit as defaultCheckRateLimit} from "../shared/rateLimit";
import {requireAuth} from "../shared/auth";
import {eventBroadcastDeliveryKey} from "../shared/eventBroadcasts";
import type {
  ProfilePhoto,
  OrganizerContactIdentityLinkDocument,
} from "../shared/generated/firestoreAdminTypes";
import {safetyRetainUntil} from "./safetyPolicy";
import {retainSafetyRecordsForDeletedAccount} from "./safetyRetention";
import {queueEventDataCleanup} from "./accountDeletionEventData";
import {queueOrganizerRecordCleanup} from "./accountDeletionOrganizerRecords";
import {queueSupportRecordCleanup} from "./accountDeletionSupportRecords";

type StorageBucket = ReturnType<ReturnType<typeof admin.storage>["bucket"]>;

/**
 * Deletion steps owned by contexts declared after safety, which safety may
 * not import. wiring/accountDeletion.ts passes the deployed ones.
 */
export interface AccountDeletionContextSteps {
  /** Bookings: releases the account's seats, event by event. */
  deleteEventParticipations: (params: {
    db: FirebaseFirestore.Firestore;
    uid: string;
    now: FirebaseFirestore.FieldValue;
    nowMillis: number;
  }) => Promise<void>;
  /** Connections: releases one pair reservation. */
  releasePairHold: (params: {
    db: FirebaseFirestore.Firestore;
    holdId: string;
    reason: "safety_state_changed";
  }) => Promise<unknown>;
  /** Payments: stops billing for the account's paid memberships. */
  endHostMemberships: (uid: string) => Promise<unknown>;
  /** Payments: marks the account's booking payments. */
  queueBookingPayments: (
    db: FirebaseFirestore.Firestore,
    uid: string,
    now: FirebaseFirestore.FieldValue,
    writer: DeletionWriter
  ) => Promise<void>;
}

export interface AccountDeletionDeps {
  auth: () => admin.auth.Auth;
  firestore: () => FirebaseFirestore.Firestore;
  storageBucket: () => StorageBucket;
  serverTimestamp: () => FirebaseFirestore.FieldValue;
  checkRateLimit?: typeof defaultCheckRateLimit;
  contextSteps: AccountDeletionContextSteps;
}

/** Everything but the steps owned by later contexts. */
export const accountDeletionPlatformDeps:
Omit<AccountDeletionDeps, "contextSteps"> = {
  auth: () => admin.auth(),
  firestore: () => admin.firestore(),
  storageBucket: () => admin.storage().bucket(),
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
  checkRateLimit: defaultCheckRateLimit,
};

/**
 * Callable implementation for deleting a user's account-facing data.
 * @param {CallableRequest<null>} request Callable request.
 * @param {AccountDeletionDeps} deps Injectable dependencies.
 * @return {Promise<{deleted: boolean}>} Operation result.
 */
export async function requestAccountDeletionHandler(
  request: CallableRequest<null>,
  deps: AccountDeletionDeps
): Promise<{deleted: boolean}> {
  const uid = requireAuth(request);
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, uid, "requestAccountDeletion", {
    maxRequests: 3, windowMs: 60 * 60 * 1000,
  });

  const deletedUserRef = db.collection("deletedUsers").doc(uid);
  const now = deps.serverTimestamp();

  // A legacy tombstone without status is treated as completed. A processing
  // tombstone is deliberately resumed: edge cleanup is status-aware, so a
  // retry does not double-decrement counters.
  const existingTombstone = await deletedUserRef.get();
  if (existingTombstone.exists &&
      existingTombstone.data()?.status !== "processing") {
    await deleteAuthUserIfPresent(deps.auth(), uid);
    return {deleted: true};
  }
  await deletedUserRef.set({
    uid,
    deletedAt: existingTombstone.data()?.deletedAt ?? now,
    status: "processing",
    updatedAt: now,
    retainedFor: ["safety", "payments", "fraud"],
  }, {merge: true});

  const userSnap = await db.collection("users").doc(uid).get();
  const userData = userSnap.data() ?? {};
  const hostProfile = await db.collection("hostProfiles").doc(uid).get();

  await deleteStoragePaths(
    profilePhotoDeletionStoragePaths(uid, {
      ...userData,
      profilePhotos: [
        ...(Array.isArray(userData.profilePhotos) ?
          userData.profilePhotos : []),
        {url: hostProfile.data()?.avatarUrl},
      ],
    }),
    deps.storageBucket()
  );

  const writer = new BatchQueue(db);
  // Writes that must land after the main ones, e.g. a standings rename whose
  // trigger re-projects game histories from the cleaned assignments.
  const afterCommit = new BatchQueue(db);
  writer.delete(db.collection("hostProfiles").doc(uid));
  writer.delete(db.collection("publicProfiles").doc(uid));
  writer.delete(db.collection("guestProfiles").doc(uid));
  writer.delete(db.collection("crossPathsShowcaseEligibility").doc(uid));
  writer.delete(db.collection("onboarding_drafts").doc(uid));

  await queueRelationshipCleanup({
    db,
    uid,
    now,
    writer,
    afterCommit,
    bucket: deps.storageBucket(),
    contextSteps: deps.contextSteps,
  });
  await removeOrganizerHostIdentity(db, uid);
  await retainSafetyRecordsForDeletedAccount(db, uid, Date.now());

  // Replacement write: every field not in the tombstone is gone, including
  // any field added to the profile later.
  writer.set(db.collection("users").doc(uid), deletedUserProfileTombstone(now));

  await writer.commit();
  await afterCommit.commit();

  // Mark the already-present deletion guard complete only after cleanup.
  await deletedUserRef.set({
    uid,
    status: "completed",
    updatedAt: now,
    completedAt: now,
    retainedFor: ["safety", "payments", "fraud"],
  }, {merge: true});
  await deleteAuthUserIfPresent(deps.auth(), uid);

  return {deleted: true};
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

/** Removes personal Host projections and preserves shared business records. */
async function removeOrganizerHostIdentity(
  db: FirebaseFirestore.Firestore,
  uid: string
) {
  const organizers = db.collection("organizers");
  const groups = await Promise.all([
    organizers.where("hostUserIds", "array-contains", uid).get(),
    organizers.where("ownerUserId", "==", uid).get(),
    organizers.where("hostUserId", "==", uid).get(),
  ]);
  const refs = new Map(groups.flatMap((group) =>
    group.docs.map((doc) => [doc.id, doc.ref] as const)));
  for (const ref of refs.values()) {
    // Re-read within the transaction so a teammate's concurrent edit survives.
    await db.runTransaction(async (tx) => {
      const snap = await tx.get(ref);
      if (!snap.exists) return;
      const data = snap.data()!;
      const patch: FirebaseFirestore.UpdateData<
        FirebaseFirestore.DocumentData
      > = {
        hostUserIds: (data.hostUserIds ?? []).filter(
          (id: string) => id !== uid),
        hostProfiles: (data.hostProfiles ?? []).filter(
          (profile: {uid: string}) => profile.uid !== uid),
      };
      if (data.ownerUserId === uid) patch.ownerUserId = null;
      if (data.hostUserId === uid) {
        patch.hostUserId = null;
        patch.hostName = null;
        patch.hostAvatarUrl = null;
      }
      tx.update(ref, patch);
    });
  }
}

/**
 * Deletes the Auth user, treating an already-removed user as success so the
 * deletion flow is safe to retry.
 * @param {admin.auth.Auth} auth Firebase Auth instance.
 * @param {string} uid User id to remove.
 * @return {Promise<void>}
 */
async function deleteAuthUserIfPresent(
  auth: admin.auth.Auth,
  uid: string
): Promise<void> {
  try {
    await auth.deleteUser(uid);
  } catch (error) {
    if ((error as {code?: string}).code === "auth/user-not-found") {
      return;
    }
    throw error;
  }
}

/**
 * Queues all relationship documents that can still expose a deleted account.
 * The operation is query-driven so new edge collections can be added without
 * scanning canonical parent documents.
 */
async function queueRelationshipCleanup(params: {
  db: FirebaseFirestore.Firestore;
  uid: string;
  now: FirebaseFirestore.FieldValue;
  writer: BatchQueue;
  afterCommit: BatchQueue;
  bucket: StorageBucket;
  contextSteps: AccountDeletionContextSteps;
}) {
  const {db, uid, now, writer, afterCommit, bucket, contextSteps} = params;
  // Release pair holds while their persisted UID identity proof is current.
  await queueCrossPathsPairHoldCleanup(db, uid, writer,
    contextSteps.releasePairHold);
  // The seat ledger, participation and linked attendee identity update
  // share one transaction, including attendee-only imported seats.
  await contextSteps.deleteEventParticipations({db, uid, now,
    nowMillis: Date.now()});
  // Paid memberships stop billing before their records are erased below.
  await contextSteps.endHostMemberships(uid).catch(() => undefined);
  await Promise.all([
    queueOrganizerFollowCleanup(db, uid, writer),
    queueOrganizerAudienceIdentityCleanup(db, uid, now, writer),
    queueCrossPathsConsentCleanup(db, uid, writer),
    queueCrossPathsSuggestionExposureCleanup(db, uid, writer),
    queueCrossPathsInvitationCleanup(db, uid, writer),
    queueSavedEventCleanup(db, uid, writer),
    queuePushInstallationCleanup(db, uid, writer),
    queueSwipeCleanup(db, uid, writer),
    queueMatchCleanup(db, uid, now, writer),
    queueReviewCleanup(db, uid, now, writer),
    contextSteps.queueBookingPayments(db, uid, now, writer),
    queueNotificationCleanup(db, uid, writer),
    queueEventBroadcastCleanup(db, uid, writer),
    queueContactPermissionCleanup(db, uid, writer),
    queueOrganizerRecordCleanup({db, uid, writer, bucket,
      nowMillis: Date.now()}),
    queueSupportRecordCleanup({db, uid, writer}),
    queueAccessCleanup(db, uid, writer),
    queueHostAnalyticsSnapshotCleanup(db, uid, writer),
    queueParticipantPrivateStateCleanup(db, uid, writer),
    queueEventSuccessCleanup(db, uid, writer),
    queueEventDataCleanup({db, uid, writer, afterCommit}),
    queueBlockCleanup(db, uid, writer),
    queueReportCleanup(db, uid, now, writer),
  ]);
}

/** Removes Catch identity linkage from retained organizer CRM projections. */
async function queueOrganizerAudienceIdentityCleanup(
  db: FirebaseFirestore.Firestore,
  uid: string,
  now: FirebaseFirestore.FieldValue,
  writer: BatchQueue
) {
  const contacts = await db.collection("organizerContacts")
    .where("linkedUid", "==", uid)
    .get();
  for (const contact of contacts.docs) {
    writer.update(contact.ref, {
      linkedUid: null,
      identityState: "unlinked",
      identityConfidence: "proposed",
      whatsappStatus: "unknown",
      smsStatus: "unknown",
      updatedAt: now,
    });
    const [edges, evidence] = await Promise.all([
      db.collection("organizerContactEventEdges")
        .where("contactId", "==", contact.id).get(),
      db.collection("organizerContactIdentityLinks")
        .where("contactId", "==", contact.id).get(),
    ]);
    edges.forEach((edge) => {
      if (edge.data().linkedUid === uid) {
        writer.update(edge.ref, {linkedUid: null, updatedAt: now});
      }
    });
    evidence.forEach((item) => {
      const link = item.data() as OrganizerContactIdentityLinkDocument;
      if (link.kind !== "uid") return;
      writer.delete(item.ref);
      writer.delete(db.collection("organizerContactIdentityClaims")
        .doc(`ocic_${link.identityHash.slice(0, 48)}`));
    });
  }
  // The inbox views follow the contact through a trigger; unlink them here
  // too so no manager-readable view keeps the deleted account's uid.
  const threadViews = await db.collection("hostWhatsappThreadViews")
    .where("linkedUid", "==", uid).get();
  threadViews.forEach((view) => writer.update(view.ref, {linkedUid: null}));
}

/**
 * Deletes the account's contact consent (issue #2460) and redacts retained
 * contact provenance: its users/{uid}/contactPermissions documents, its
 * contactPermissionReceipts (whether to keep them anonymised awaits counsel,
 * OQ-C2) and its guestMessagingPermissions rows.
 */
async function queueContactPermissionCleanup(
  db: FirebaseFirestore.Firestore,
  uid: string,
  writer: BatchQueue
) {
  const [origins, permissions, permissionReceipts, guestRows] =
    await Promise.all([
      db.collection("organizerContactOrigins")
        .where("actorUid", "==", uid).get(),
      db.collection("users").doc(uid).collection("contactPermissions").get(),
      db.collection("contactPermissionReceipts")
        .where("uid", "==", uid).get(),
      db.collection("guestMessagingPermissions")
        .where("uid", "==", uid).get(),
    ]);
  permissions.forEach((doc) => writer.delete(doc.ref));
  permissionReceipts.forEach((doc) => writer.delete(doc.ref));
  guestRows.forEach((doc) => writer.delete(doc.ref));
  origins.forEach((doc) => writer.update(doc.ref, {actorUid: null}));
}

/**
 * Ends the account's authority to act (issue #2474, decision 7): deletes its
 * accessGrants documents and revokes its active organizer team edges with
 * the status and fields removeOrganizerManager writes.
 */
async function queueAccessCleanup(
  db: FirebaseFirestore.Firestore,
  uid: string,
  writer: BatchQueue
) {
  const [grants, memberships] = await Promise.all([
    db.collection("accessGrants").where("uid", "==", uid).get(),
    db.collection("organizerTeamMemberships")
      .where("uid", "==", uid).where("status", "==", "active").get(),
  ]);
  grants.forEach((doc) => writer.delete(doc.ref));
  memberships.forEach((doc) => writer.set(doc.ref, {
    status: "removed",
    removedAt: admin.firestore.FieldValue.serverTimestamp(),
  }, {merge: true}));
}

/** Releases and deletes pair reservations that expose the deleted account. */
async function queueCrossPathsPairHoldCleanup(
  db: FirebaseFirestore.Firestore,
  uid: string,
  writer: BatchQueue,
  releasePairHold: AccountDeletionContextSteps["releasePairHold"]
) {
  const holds = await db.collection("crossPathsPairHolds")
    .where("participantIds", "array-contains", uid)
    .get();
  for (const doc of holds.docs) {
    await releasePairHold({
      db,
      holdId: doc.id,
      reason: "safety_state_changed",
    });
    writer.delete(doc.ref);
  }
}

/** Deletes short-lived host analytics responses owned by the account. */
async function queueHostAnalyticsSnapshotCleanup(
  db: FirebaseFirestore.Firestore,
  uid: string,
  writer: BatchQueue
) {
  const snapshots = await db.collection("hostAnalyticsSnapshots")
    .where("uid", "==", uid)
    .get();
  snapshots.forEach((doc) => writer.delete(doc.ref));
}

/** Deletes private form and room decisions without touching organizer CRM. */
async function queueParticipantPrivateStateCleanup(
  db: FirebaseFirestore.Firestore,
  uid: string,
  writer: BatchQueue
) {
  for (const collection of ["participantFormProfileProposals",
    "participantOrganizerCards",
    "eventChatMemberships", "eventChatAccessReceipts",
    "eventChatReactions", "eventChatPresence", "eventChatProfileShares",
    "eventAssignmentFeatureConsents", "organizerCommunityMemberships",
    "organizerCommunityMembershipDecisions",
    "eventApprovalNotificationPreferences",
    "eventApprovalNotificationReceipts", "hostMemberships",
    "hostMembershipCheckouts", "hostMembershipBenefitUses",
    "eventChatDirectoryEntries",
    "guestBookingFacts", "guestEventStatuses", "participantFormProfileViews",
    "participantIntakeProfileViews", "adConversionContexts",
    "adConversionDeliveries", "eventGuestProfiles"]) {
    const records = await db.collection(collection)
      .where("uid", "==", uid).get();
    records.forEach((doc) => writer.delete(doc.ref));
  }
  writer.delete(db.collection("participantIntakeProfiles").doc(uid));
  const messages = await db.collection("eventChatMessages")
    .where("uid", "==", uid).get();
  messages.forEach((doc) => writer.update(doc.ref, {
    uid: null, text: null, replyToMessageId: null, status: "removed",
    removedAt: admin.firestore.FieldValue.serverTimestamp(),
    reactionCounts: {like: 0, love: 0, laugh: 0, wow: 0, sad: 0, thanks: 0},
  }));
}

/**
 * Erases the account's derived event and match data (#2444). Its own signal
 * facts, event feedback, compatibility answers, conversation graphs and
 * runtime identities are deleted. Other people's records lose the account:
 * their signal facts naming it as peer are deleted too (the fact id carries
 * the peer's uid), and their conversation graphs drop it from selectedUids.
 * Scorecard triggers recompute the host aggregates from what remains.
 */
async function queueEventSuccessCleanup(
  db: FirebaseFirestore.Firestore,
  uid: string,
  writer: BatchQueue
) {
  const [ownFacts, peerFacts, feedback, compatibility, ownGraphs,
    peerGraphs, runtime] = await Promise.all([
    db.collection("participantSignalFacts").where("uid", "==", uid).get(),
    db.collection("participantSignalFacts").where("peerUid", "==", uid).get(),
    db.collection("eventSuccessFeedback").where("uid", "==", uid).get(),
    db.collection("eventSuccessCompatibilityResponses")
      .where("uid", "==", uid).get(),
    db.collection("eventSuccessConversationGraphs")
      .where("uid", "==", uid).get(),
    db.collection("eventSuccessConversationGraphs")
      .where("selectedUids", "array-contains", uid).get(),
    db.collection("eventRuntimeParticipants").where("uid", "==", uid).get(),
  ]);
  const deleted = new Set<string>();
  for (const records of [ownFacts, peerFacts, feedback, compatibility,
    ownGraphs, runtime]) {
    records.forEach((doc) => {
      if (deleted.has(doc.ref.path)) return;
      deleted.add(doc.ref.path);
      writer.delete(doc.ref);
    });
  }
  peerGraphs.forEach((doc) => {
    if (deleted.has(doc.ref.path)) return;
    const selectedUids = doc.data().selectedUids;
    writer.update(doc.ref, {
      selectedUids: Array.isArray(selectedUids) ?
        selectedUids.filter((selected: unknown) => selected !== uid) : [],
    });
  });
}

/**
 * Deletes the account's organizer follow edges (#2468). Deleting an edge
 * stops its pushes, and syncOrganizerFollowerStats recounts the
 * organizer's active edges on every edge write, so the follower count
 * follows without an increment here.
 */
async function queueOrganizerFollowCleanup(
  db: FirebaseFirestore.Firestore,
  uid: string,
  writer: BatchQueue
) {
  const follows = await db.collection("organizerFollows")
    .where("uid", "==", uid).get();
  follows.forEach((doc) => writer.delete(doc.ref));
}

/** Deletes private Cross Paths consent edges owned by the account. */
async function queueCrossPathsConsentCleanup(
  db: FirebaseFirestore.Firestore,
  uid: string,
  writer: BatchQueue
) {
  const consents = await db
    .collection("eventCrossPathsConsents")
    .where("uid", "==", uid)
    .get();
  consents.forEach((doc) => writer.delete(doc.ref));
}

/** Deletes server-only suggestion receipts involving the account. */
async function queueCrossPathsSuggestionExposureCleanup(
  db: FirebaseFirestore.Firestore,
  uid: string,
  writer: BatchQueue
) {
  const [viewed, shown] = await Promise.all([
    db.collection("crossPathsSuggestionExposures")
      .where("viewerUid", "==", uid).get(),
    db.collection("crossPathsSuggestionExposures")
      .where("candidateUid", "==", uid).get(),
  ]);
  const seen = new Set<string>();
  [...viewed.docs, ...shown.docs].forEach((doc) => {
    if (seen.has(doc.ref.path)) return;
    seen.add(doc.ref.path);
    writer.delete(doc.ref);
  });
}

/** Deletes private Cross Paths invitations involving the account. */
async function queueCrossPathsInvitationCleanup(
  db: FirebaseFirestore.Firestore,
  uid: string,
  writer: BatchQueue
) {
  const invitations = await db.collection("crossPathsInvitations")
    .where("participantIds", "array-contains", uid)
    .get();
  invitations.forEach((doc) => writer.delete(doc.ref));
}

/**
 * Deletes direct saved-event edges for the account.
 */
async function queueSavedEventCleanup(
  db: FirebaseFirestore.Firestore,
  uid: string,
  writer: BatchQueue
) {
  const savedEvents = await db
    .collection("savedEvents")
    .where("uid", "==", uid)
    .get();
  savedEvents.forEach((doc) => writer.delete(doc.ref));
}

/** Removes every device push address so no sender can reach the account. */
async function queuePushInstallationCleanup(
  db: FirebaseFirestore.Firestore,
  uid: string,
  writer: BatchQueue
) {
  const installations = await db.collection("users").doc(uid)
    .collection("pushInstallations").get();
  installations.forEach((doc) => writer.delete(doc.ref));
}

/**
 * Deletes swipe edges where the account is either actor or target.
 */
async function queueSwipeCleanup(
  db: FirebaseFirestore.Firestore,
  uid: string,
  writer: BatchQueue
) {
  const [outgoing, incoming] = await Promise.all([
    db.collectionGroup("outgoing").where("swiperId", "==", uid).get(),
    db.collectionGroup("outgoing").where("targetId", "==", uid).get(),
  ]);
  const seen = new Set<string>();
  [...outgoing.docs, ...incoming.docs].forEach((doc) => {
    if (seen.has(doc.ref.path)) return;
    seen.add(doc.ref.path);
    writer.delete(doc.ref);
  });
}

/**
 * Closes active matches involving the account and suppresses unread badges.
 */
async function queueMatchCleanup(
  db: FirebaseFirestore.Firestore,
  uid: string,
  now: FirebaseFirestore.FieldValue,
  writer: BatchQueue
) {
  const [participantMatches, user1Matches, user2Matches] = await Promise.all([
    db.collection("matches").where("participantIds", "array-contains", uid)
      .get(),
    db.collection("matches").where("user1Id", "==", uid).get(),
    db.collection("matches").where("user2Id", "==", uid).get(),
  ]);
  const seen = new Set<string>();
  [...participantMatches.docs, ...user1Matches.docs, ...user2Matches.docs]
    .forEach((doc) => {
      if (seen.has(doc.ref.path)) return;
      seen.add(doc.ref.path);
      writer.set(doc.ref, {
        status: "blocked",
        blockedBy: uid,
        blockedAt: now,
        unreadCounts: {},
      }, {merge: true});
    });
}

/**
 * Anonymizes retained reviews so rating history remains intact.
 */
async function queueReviewCleanup(
  db: FirebaseFirestore.Firestore,
  uid: string,
  now: FirebaseFirestore.FieldValue,
  writer: BatchQueue
) {
  const reviews = await db
    .collection("reviews")
    .where("reviewerUserId", "==", uid)
    .get();
  reviews.forEach((doc) => writer.set(doc.ref, {
    reviewerName: "Deleted user",
    reviewerDeleted: true,
    reviewerDeletedAt: now,
    updatedAt: now,
  }, {merge: true}));
}

/**
 * Deletes the user's notification timeline items.
 */
async function queueNotificationCleanup(
  db: FirebaseFirestore.Firestore,
  uid: string,
  writer: BatchQueue
) {
  const notifications = await db
    .collection("notifications")
    .doc(uid)
    .collection("items")
    .get();
  notifications.forEach((doc) => writer.delete(doc.ref));
}

/** Deletes authored broadcasts and removes recipient evidence for this user. */
async function queueEventBroadcastCleanup(
  db: FirebaseFirestore.Firestore,
  uid: string,
  writer: BatchQueue
) {
  const [authored, targeted] = await Promise.all([
    db.collection("eventBroadcasts").where("actorUid", "==", uid).get(),
    db.collection("eventBroadcasts")
      .where("targetUids", "array-contains", uid).get(),
  ]);
  const authoredPaths = new Set(authored.docs.map((doc) => doc.ref.path));
  authored.forEach((doc) => writer.delete(doc.ref));
  const deliveryKey = eventBroadcastDeliveryKey(uid);
  targeted.forEach((doc) => {
    if (authoredPaths.has(doc.ref.path)) return;
    writer.update(
      doc.ref,
      eventBroadcastRecipientDeletionPatch(doc.data(), uid, deliveryKey)
    );
  });
}

function eventBroadcastRecipientDeletionPatch(
  receipt: FirebaseFirestore.DocumentData,
  uid: string,
  deliveryKey: string
): Record<string, unknown> {
  const targetUids = Array.isArray(receipt.targetUids) ?
    [...new Set(receipt.targetUids.filter((value: unknown) =>
      typeof value === "string" && value.length > 0 && value !== uid
    ))] :
    [];
  const sourceDeliveries =
    typeof receipt.deliveries === "object" && receipt.deliveries !== null ?
      receipt.deliveries as Record<string, Record<string, unknown>> :
      {};
  const deliveries: Record<string, Record<string, unknown>> = {};
  for (const targetUid of targetUids) {
    const key = eventBroadcastDeliveryKey(targetUid);
    if (key === deliveryKey) continue;
    const delivery = sourceDeliveries[key];
    if (delivery) deliveries[key] = delivery;
  }
  const evidence = Object.values(deliveries)
    .filter((delivery) => delivery.excluded !== true);
  const activityAvailableCount = evidence.filter((delivery) =>
    delivery.activityStatus === "created" ||
    delivery.activityStatus === "existing"
  ).length;
  const pushAcceptedCount = evidence.filter((delivery) =>
    delivery.pushStatus === "accepted"
  ).length;
  const pushFailedCount = evidence.filter((delivery) =>
    delivery.pushStatus === "failed"
  ).length;
  const pushUnknownCount = evidence.filter((delivery) =>
    delivery.pushStatus === "unknown"
  ).length;
  return {
    targetUids,
    deliveries,
    recipientCount: evidence.length,
    excludedCount: targetUids.length - evidence.length,
    activityAvailableCount,
    pushAttemptedCount:
      pushAcceptedCount + pushFailedCount + pushUnknownCount,
    pushAcceptedCount,
    pushFailedCount,
    pushUnknownCount,
  };
}

/**
 * Deletes directed block edges involving the account.
 */
async function queueBlockCleanup(
  db: FirebaseFirestore.Firestore,
  uid: string,
  writer: BatchQueue
) {
  const [blockedByUser, blockingUser] = await Promise.all([
    db.collection("blocks").where("blockerUserId", "==", uid).get(),
    db.collection("blocks").where("blockedUserId", "==", uid).get(),
  ]);
  const seen = new Set<string>();
  [...blockedByUser.docs, ...blockingUser.docs].forEach((doc) => {
    if (seen.has(doc.ref.path)) return;
    seen.add(doc.ref.path);
    writer.delete(doc.ref);
  });
}

/**
 * Marks safety reports involving the deleted account for reviewer context.
 */
async function queueReportCleanup(
  db: FirebaseFirestore.Firestore,
  uid: string,
  now: FirebaseFirestore.FieldValue,
  writer: BatchQueue
) {
  const [reportsByUser, reportsAgainstUser] = await Promise.all([
    db.collection("reports").where("reporterUserId", "==", uid).get(),
    db.collection("reports").where("targetUserId", "==", uid).get(),
  ]);
  // Case records are kept 180 days after either account is deleted, then
  // purged by purgeRetainedSafetyRecords.
  const retainUntil = safetyRetainUntil(Date.now());
  const seen = new Set<string>();
  [...reportsByUser.docs, ...reportsAgainstUser.docs].forEach((doc) => {
    if (seen.has(doc.ref.path)) return;
    seen.add(doc.ref.path);
    writer.set(doc.ref, {
      hasDeletedUser: true,
      deletedUserId: uid,
      deletedUserMarkedAt: now,
      retainUntil,
    }, {merge: true});
  });
}

/** The writes the deletion steps queue; BatchQueue implements it. */
export interface DeletionWriter {
  set(
    ref: FirebaseFirestore.DocumentReference,
    data: FirebaseFirestore.DocumentData,
    options?: FirebaseFirestore.SetOptions
  ): void;
  update(
    ref: FirebaseFirestore.DocumentReference,
    data: FirebaseFirestore.UpdateData<FirebaseFirestore.DocumentData>
  ): void;
  delete(ref: FirebaseFirestore.DocumentReference): void;
}

/**
 * Small write-batch queue that chunks account deletion work under Firestore's
 * 500-write batch limit.
 */
class BatchQueue implements DeletionWriter {
  private batches: FirebaseFirestore.WriteBatch[] = [];
  private current: FirebaseFirestore.WriteBatch;
  private operationCount = 0;
  private currentOperationCount = 0;

  constructor(private readonly db: FirebaseFirestore.Firestore) {
    this.current = db.batch();
    this.batches.push(this.current);
  }

  set(
    ref: FirebaseFirestore.DocumentReference,
    data: FirebaseFirestore.DocumentData,
    options?: FirebaseFirestore.SetOptions
  ) {
    this.ensureCapacity();
    if (options) {
      this.current.set(ref, data, options);
    } else {
      this.current.set(ref, data);
    }
    this.trackWrite();
  }

  update(
    ref: FirebaseFirestore.DocumentReference,
    data: FirebaseFirestore.UpdateData<FirebaseFirestore.DocumentData>
  ) {
    this.ensureCapacity();
    this.current.update(ref, data);
    this.trackWrite();
  }

  delete(ref: FirebaseFirestore.DocumentReference) {
    this.ensureCapacity();
    this.current.delete(ref);
    this.trackWrite();
  }

  async commit() {
    if (this.operationCount === 0) return;
    await Promise.all(this.batches.map((batch) => batch.commit()));
  }

  private trackWrite() {
    this.operationCount += 1;
    this.currentOperationCount += 1;
  }

  private ensureCapacity() {
    if (this.currentOperationCount >= 450) {
      this.current = this.db.batch();
      this.batches.push(this.current);
      this.currentOperationCount = 0;
    }
  }
}

/**
 * Extracts grouped and legacy profile photo object paths.
 * @param {FirebaseFirestore.DocumentData} user User profile data.
 * @return {string[]} Storage object paths to delete.
 */
function profilePhotoDeletionStoragePaths(
  uid: string,
  user: FirebaseFirestore.DocumentData
): string[] {
  const paths = new Set<string>();
  // storagePath/url are client-supplied (via updateUserProfile), so only delete
  // objects the account actually owns — never a path targeting another user.
  const ownsPath = (value: string): boolean =>
    value.startsWith(`users/${uid}/`);
  const addPath = (value: unknown) => {
    if (typeof value !== "string") return;
    const trimmed = value.trim();
    if (trimmed.length > 0 && ownsPath(trimmed)) paths.add(trimmed);
  };
  const addUrl = (value: unknown) => {
    if (typeof value !== "string") return;
    addPath(storagePathFromDownloadUrl(value));
  };

  const profilePhotos = Array.isArray(user.profilePhotos) ?
    user.profilePhotos as Partial<ProfilePhoto>[] :
    [];
  for (const photo of profilePhotos) {
    if (photo === null || typeof photo !== "object") continue;
    addPath(photo.storagePath);
    addPath(photo.thumbnailStoragePath);
    addUrl(photo.url);
    addUrl(photo.thumbnailUrl);
  }

  return [...paths];
}


/**
 * Deletes Firebase Storage objects represented by object paths.
 * @param {string[]} paths Firebase Storage object paths.
 * @param {StorageBucket} bucket Default Firebase Storage bucket.
 */
async function deleteStoragePaths(
  paths: string[],
  bucket: StorageBucket
): Promise<void> {
  await Promise.all(
    paths.map((path) => bucket.file(path).delete({ignoreNotFound: true}))
  );
}

/**
 * Extracts the object path from Firebase Storage download URLs.
 * @param {string} url Download URL.
 * @return {string | null} Decoded Storage object path.
 */
export function storagePathFromDownloadUrl(url: string): string | null {
  try {
    const parsed = new URL(url);
    const marker = "/o/";
    const markerIndex = parsed.pathname.indexOf(marker);
    if (markerIndex === -1) return null;

    const encodedPath = parsed.pathname.substring(markerIndex + marker.length);
    return decodeURIComponent(encodedPath);
  } catch {
    return null;
  }
}
