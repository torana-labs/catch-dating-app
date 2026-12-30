import {createHash, randomUUID} from "node:crypto";
import * as admin from "firebase-admin";
import * as logger from "firebase-functions/logger";
import {onSchedule} from "firebase-functions/v2/scheduler";
import type {
  OrganizerDocument,
  OrganizerFollowDocument,
  OrganizerPostDeliveryOperationDocument,
  OrganizerPostDeliveryRecipientDocument,
  OrganizerPostDocument,
} from "../../platform/generated/firestoreAdminTypes";
import {
  activityNotificationId,
  ActiveUserActivityCreationResult,
  ActivityNotificationParams,
  allowsPushPreference,
  createActivityForActiveUserIfAbsent,
  NotificationPreferenceDocument,
} from "../../platform/push/notifications";
import {messageReachesApp, sendMessage, type Message, type SendToDevice}
  from "../../platform/messaging/sendMessage";
import {quietUntil} from "../../platform/messaging/quietHours";
import {hasBlockingRelationship} from "../safety/blocking";
import {isEventPubliclyAccessible} from "../events/eventPublicationAccess";
import {sendDueNewEventNews} from "./newEventNews";
import type {CreateOrganizerPostCallableResponse} from
  "../../platform/generated/createOrganizerPostCallableResponse";
import {
  FollowerWhatsappDecision,
  FollowerWhatsappPageDeps,
  followerWhatsappResponse,
  prepareFollowerWhatsappPage,
  stageFollowerWhatsappDecision,
  stageFollowerWhatsappRelease,
  syncFollowerWhatsappLeg,
  verifiedPhonesFromAuth,
} from "./organizerFollowerWhatsappLeg";
import {errorFacts} from "../../platform/callables/hiddenCause";
import {eachRecord} from "../../platform/records/eachRecord";

const pageSize = 100;
const leaseDurationMs = 5 * 60 * 1000;
const receiptRetentionMs = 90 * 24 * 60 * 60 * 1000;

/** Holds a delivery until morning, when the scheduler takes it up again. */
const nightLease = "quiet-hours";
/** Who holds an update that failed, until it is tried again. */
const retryLease = "try-again";
const longestRetryWaitMs = 6 * 60 * 60 * 1000;

type OrganizerFollowerUser = NotificationPreferenceDocument &
  {city?: string | null};

export interface OrganizerFollowerDelivery {
  activity: Omit<ActivityNotificationParams, "createdAt">;
  message: Message;
}

type ActivityStatus = OrganizerPostDeliveryRecipientDocument["activityStatus"];
type PushStatus = OrganizerPostDeliveryRecipientDocument["pushStatus"];

interface RecipientEvidence {
  activityStatus: ActivityStatus;
  pushStatus: PushStatus;
  activityNotificationId: string;
  excluded: boolean;
  errorCode: string | null;
}

export interface OrganizerPostDeliveryDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => FirebaseFirestore.Timestamp;
  invocationId: () => string;
  documentIdField: () => FirebaseFirestore.FieldPath;
  timestampFromMillis: (millis: number) => FirebaseFirestore.Timestamp;
  serverTimestamp: () => FirebaseFirestore.FieldValue;
  increment: (value: number) => FirebaseFirestore.FieldValue;
  createActivityNotification: (
    db: FirebaseFirestore.Firestore,
    params: ActivityNotificationParams
  ) => Promise<ActiveUserActivityCreationResult>;
  sendNotification?: SendToDevice;
  hasBlockingRelationship: typeof hasBlockingRelationship;
  pageSize: number;
  /** The WhatsApp leg's reads, used only when the update includes it. */
  whatsappPage?: FollowerWhatsappPageDeps;
}

type WhatsappDecider = (follow: OrganizerFollowDocument) =>
  Promise<FollowerWhatsappDecision>;

export const defaultOrganizerPostDeliveryDeps: OrganizerPostDeliveryDeps = {
  firestore: () => admin.firestore(),
  now: () => admin.firestore.Timestamp.now(),
  invocationId: randomUUID,
  documentIdField: () => admin.firestore.FieldPath.documentId(),
  timestampFromMillis: (millis) =>
    admin.firestore.Timestamp.fromMillis(millis),
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
  increment: (value) => admin.firestore.FieldValue.increment(value),
  createActivityNotification: createActivityForActiveUserIfAbsent,
  hasBlockingRelationship,
  pageSize,
  whatsappPage: {verifiedPhones: verifiedPhonesFromAuth,
    hasBlockingRelationship},
};

/** Stable post identity used to make lost callable responses safe to retry. */
export function organizerPostId(params: {
  organizerId: string;
  authorUid: string;
  requestId: string;
}): string {
  const key = [params.organizerId, params.authorUid, params.requestId]
    .join("\u0000");
  return createHash("sha256")
    .update(key)
    .digest("hex")
    .slice(0, 40);
}

/**
 * Binds a request id to exact post content. Hosts no longer pick channels;
 * they join the hash only to recognise a post made when hosts could.
 */
export function organizerPostPayloadHash(params: {
  organizerId: string;
  authorUid: string;
  text: string;
  photoPath?: string;
  eventId?: string;
  channels?: readonly string[];
}): string {
  const whatsapp = params.channels?.includes("whatsapp") === true;
  return createHash("sha256").update(JSON.stringify({
    organizerId: params.organizerId,
    authorUid: params.authorUid,
    text: params.text,
    photoPath: params.photoPath ?? null,
    eventId: params.eventId ?? null,
    ...(whatsapp ? {channels: ["app", "whatsapp"]} : {}),
  })).digest("hex");
}

/** Hides recipient identity while retaining deterministic retry evidence. */
export function organizerFollowerReceiptId(
  postId: string,
  uid: string,
): string {
  return createHash("sha256")
    .update(postId)
    .update("\u0000")
    .update(uid)
    .digest("hex");
}

/** Builds the lasting Activity entry and the message that announces it. */
export function buildOrganizerFollowerDelivery(params: {
  uid: string;
  followPushNotificationsEnabled?: boolean;
  user: OrganizerFollowerUser;
  organizerId: string;
  authorUid: string;
  organizerName: string;
  postId: string;
  text: string;
  eventId?: string;
}): OrganizerFollowerDelivery {
  const title = `New update from ${params.organizerName}`;
  const activity: OrganizerFollowerDelivery["activity"] = {
    id: activityNotificationId("organizerUpdate", params.postId),
    uid: params.uid,
    type: "organizerUpdate",
    title,
    body: params.text,
    eventId: params.eventId,
    organizerId: params.organizerId,
    postId: params.postId,
    actorUid: params.authorUid,
    actorName: params.organizerName,
  };
  return {
    activity,
    message: {
      type: "organizerNews",
      uid: params.uid,
      person: {settings: params.user},
      muted: params.followPushNotificationsEnabled !== true,
      content: {
        title,
        body: params.text,
        type: "organizerUpdate",
        eventId: params.eventId,
        organizerId: params.organizerId,
        postId: params.postId,
      },
    },
  };
}

/** Processes bounded follower pages; the scheduler resumes any remainder. */
export async function dispatchOrganizerPostDelivery(
  postId: string,
  deps: OrganizerPostDeliveryDeps = defaultOrganizerPostDeliveryDeps,
  maxPages = 1,
): Promise<CreateOrganizerPostCallableResponse | null> {
  let result: CreateOrganizerPostCallableResponse | null = null;
  for (let page = 0; page < maxPages; page += 1) {
    result = await dispatchOrganizerPostDeliveryPage(postId, deps);
    if (result === null || result.deliveryStatus !== "pending") return result;
  }
  return result;
}

async function dispatchOrganizerPostDeliveryPage(
  postId: string,
  deps: OrganizerPostDeliveryDeps,
): Promise<CreateOrganizerPostCallableResponse | null> {
  const db = deps.firestore();
  const operationRef = db.collection("organizerPostDeliveryOperations")
    .doc(postId);
  const leaseOwner = deps.invocationId();
  const claimed = await claimOperation({operationRef, leaseOwner, deps});
  if (!claimed) return null;
  if (claimed.status === "completed" || claimed.status === "partial") {
    return operationResponse(claimed, false);
  }

  try {
    const [organizerSnap, postSnap] = await Promise.all([
      db.collection("organizers").doc(claimed.organizerId).get(),
      db.collection("organizers").doc(claimed.organizerId)
        .collection("posts").doc(postId).get(),
    ]);
    if (!organizerSnap.exists || !postSnap.exists) {
      return await endWithoutPost(operationRef, leaseOwner, deps);
    }
    const organizer = organizerSnap.data() as OrganizerDocument;
    const post = postSnap.data() as OrganizerPostDocument;
    let suppressLinkedEvent = claimed.errorCodes.includes(
      "linked-event-not-public");
    if (!suppressLinkedEvent && post.eventId != null) {
      const eventSnap = typeof post.eventId === "string" && post.eventId ?
        await db.collection("events").doc(post.eventId).get() : null;
      const event = eventSnap?.data();
      suppressLinkedEvent = !event || !isEventPubliclyAccessible(event) ||
        (event.organizerId) !== claimed.organizerId;
      if (suppressLinkedEvent) {
        await markLinkedEventSuppressed(operationRef, leaseOwner, deps);
      }
    }
    let query: FirebaseFirestore.Query = db.collection("organizerFollows")
      .where("organizerId", "==", claimed.organizerId)
      .where("status", "==", "active")
      .orderBy(deps.documentIdField())
      .limit(deps.pageSize + 1);
    if (claimed.cursorFollowId) {
      query = query.startAfter(claimed.cursorFollowId);
    }
    const snapshot = await query.get();
    const batch = snapshot.docs.slice(0, deps.pageSize);
    const decideWhatsapp = await whatsappDecider({db, deps,
      operation: claimed, suppressLinkedEvent,
      follows: batch.map((doc) => doc.data() as OrganizerFollowDocument)});
    let heldUntil: number | null = null;
    for (const followSnap of batch) {
      const until = await deliverRecipient({
        decideWhatsapp,
        db,
        deps,
        operationRef,
        operation: claimed,
        organizer,
        post,
        suppressLinkedEvent,
        follow: followSnap.data() as OrganizerFollowDocument,
      });
      heldUntil = earlier(heldUntil, until);
    }
    const hasMore = snapshot.docs.length > deps.pageSize;
    const cursorFollowId = batch.length > 0 ? batch[batch.length - 1].id :
      claimed.cursorFollowId;
    return await finishPage({
      operationRef,
      leaseOwner,
      cursorFollowId,
      hasMore,
      heldUntil,
      deps,
    });
  } catch (error) {
    await releaseOperation(
      operationRef,
      leaseOwner,
      deliveryErrorCode(error),
      deps,
    );
    logger.error("Organizer follower update delivery will retry", {
      postId,
      organizerId: claimed.organizerId,
      error: errorFacts(error),
    });
    return null;
  }
}

function earlier(a: number | null, b: number | null): number | null {
  return a === null ? b : b === null ? a : Math.min(a, b);
}

// The WhatsApp leg decides each follower while its pages are collected; a
// suppressed linked event stops the update everywhere, WhatsApp included.
async function whatsappDecider(params: {
  db: FirebaseFirestore.Firestore;
  deps: OrganizerPostDeliveryDeps;
  operation: OrganizerPostDeliveryOperationDocument;
  suppressLinkedEvent: boolean;
  follows: OrganizerFollowDocument[];
}): Promise<WhatsappDecider | null> {
  if (params.operation.whatsapp?.status !== "collecting") return null;
  if (params.suppressLinkedEvent || !params.deps.whatsappPage) {
    return async () => ({kind: "skipped"});
  }
  return prepareFollowerWhatsappPage({db: params.db,
    deps: params.deps.whatsappPage, operation: params.operation,
    follows: params.follows, now: params.deps.now()});
}

// Once the linked event is unavailable, retries must not resume delivery if
// publication changes again after some follower receipts were suppressed.
async function markLinkedEventSuppressed(
  operationRef: FirebaseFirestore.DocumentReference,
  leaseOwner: string,
  deps: OrganizerPostDeliveryDeps,
): Promise<void> {
  await operationRef.firestore.runTransaction(async (tx) => {
    const snap = await tx.get(operationRef);
    if (!snap.exists || snap.data()?.leaseOwner !== leaseOwner) {
      throw new Error("organizer-post-lease-changed");
    }
    const operation = snap.data() as OrganizerPostDeliveryOperationDocument;
    const errorCodes = [...new Set([...operation.errorCodes,
      "linked-event-not-public"])].slice(-20);
    tx.update(operationRef, {
      errorCodes,
      updatedAt: deps.serverTimestamp(),
    });
  });
}

async function claimOperation(params: {
  operationRef: FirebaseFirestore.DocumentReference;
  leaseOwner: string;
  deps: OrganizerPostDeliveryDeps;
}): Promise<OrganizerPostDeliveryOperationDocument | null> {
  const db = params.operationRef.firestore;
  const now = params.deps.now();
  const leaseExpiresAt = params.deps.timestampFromMillis(
    now.toMillis() + leaseDurationMs,
  );
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(params.operationRef);
    if (!snap.exists) return null;
    const operation = snap.data() as OrganizerPostDeliveryOperationDocument;
    if (operation.status === "completed" || operation.status === "partial") {
      return operation;
    }
    if (operation.status === "processing" && operation.leaseOwner !== null &&
        operation.leaseExpiresAt !== null &&
        operation.leaseExpiresAt.toMillis() > now.toMillis()) {
      return null;
    }
    tx.update(params.operationRef, {
      status: "processing",
      leaseOwner: params.leaseOwner,
      leaseExpiresAt,
      attemptCount: params.deps.increment(1),
      updatedAt: params.deps.serverTimestamp(),
    });
    return {...operation, status: "processing", leaseOwner: params.leaseOwner,
      leaseExpiresAt};
  });
}

/** Delivers to one follower, or returns the morning they must wait for. */
async function deliverRecipient(params: {
  db: FirebaseFirestore.Firestore;
  deps: OrganizerPostDeliveryDeps;
  operationRef: FirebaseFirestore.DocumentReference;
  operation: OrganizerPostDeliveryOperationDocument;
  organizer: OrganizerDocument;
  post: OrganizerPostDocument;
  suppressLinkedEvent: boolean;
  follow: OrganizerFollowDocument;
  decideWhatsapp: WhatsappDecider | null;
}): Promise<number | null> {
  const receiptId = organizerFollowerReceiptId(
    params.operation.postId,
    params.follow.uid,
  );
  const receiptRef = params.db.collection("organizerPostDeliveryRecipients")
    .doc(receiptId);
  if ((await receiptRef.get()).exists) return null;
  // WhatsApp is for a follower the app can't reach, so an update never comes
  // twice. A phone-only follower has no profile and is one of them.
  const record = async (evidence: RecipientEvidence, appMissed = false) =>
    recordRecipient(params, receiptRef, evidence, !params.decideWhatsapp ?
      null : appMissed ? await params.decideWhatsapp(params.follow) :
        {kind: "skipped"});
  const notificationId = activityNotificationId(
    "organizerUpdate",
    params.operation.postId,
  );
  if (params.suppressLinkedEvent) {
    await record({
      activityStatus: "failed",
      pushStatus: "ineligible",
      activityNotificationId: notificationId,
      excluded: true,
      errorCode: "linked-event-not-public",
    });
    return null;
  }
  if (params.follow.uid === params.operation.authorUid) {
    await record({
      activityStatus: "failed",
      pushStatus: "ineligible",
      activityNotificationId: notificationId,
      excluded: true,
      errorCode: "author-excluded",
    });
    return null;
  }
  const [userSnap, blocked] = await Promise.all([
    params.db.collection("users").doc(params.follow.uid).get(),
    params.deps.hasBlockingRelationship(
      params.db,
      params.operation.authorUid,
      [params.follow.uid],
    ),
  ]);
  if (!userSnap.exists || userSnap.data()?.deleted === true || blocked) {
    await record({
      activityStatus: "failed",
      pushStatus: "ineligible",
      activityNotificationId: notificationId,
      excluded: true,
      errorCode: blocked ? "blocked-relationship" : "recipient-unavailable",
    }, !blocked && !userSnap.exists);
    return null;
  }
  const settings = userSnap.data() as OrganizerFollowerUser;
  const delivery = buildOrganizerFollowerDelivery({
    uid: params.follow.uid,
    followPushNotificationsEnabled: params.follow.pushNotificationsEnabled,
    user: settings,
    organizerId: params.operation.organizerId,
    authorUid: params.operation.authorUid,
    organizerName: params.organizer.name,
    postId: params.operation.postId,
    text: params.post.text,
    eventId: params.post.eventId ?? undefined,
  });
  // At night the phone stays silent: the follower gets no receipt, so the
  // morning pass reaches them. A phone that wouldn't ring needs no wait.
  const until = quietUntil("organizerNews", settings,
    params.deps.now().toMillis());
  if (until !== null && await messageReachesApp(params.db, delivery.message)) {
    return until;
  }
  const activityResult = await params.deps.createActivityNotification(
    params.db,
    {...delivery.activity, createdAt: params.deps.serverTimestamp()},
  );
  if (activityResult === "recipient-deleted") {
    await record({
      activityStatus: "failed",
      pushStatus: "ineligible",
      activityNotificationId: notificationId,
      excluded: true,
      errorCode: "recipient-deleted",
    });
    return null;
  }
  let pushStatus: PushStatus = "ineligible";
  let errorCode: string | null = null;
  let appMissed = false;
  if (activityResult === "created") {
    const outcome = await sendMessage(
      params.db, delivery.message, params.deps.sendNotification);
    if (outcome.status === "notSent") appMissed = outcome.reason !== "paused";
    else pushStatus = outcome.status;
    if (outcome.status === "failed") {
      errorCode = deliveryErrorCode(outcome.error);
    }
  } else if (await messageReachesApp(params.db, delivery.message)) {
    pushStatus = "unknown";
    errorCode = "push-outcome-unknown-after-retry";
  } else {
    appMissed = true;
  }
  await record({
    activityStatus: activityResult,
    pushStatus,
    activityNotificationId: notificationId,
    excluded: false,
    errorCode,
    // A push that failed may still have rung, so it isn't repeated on
    // WhatsApp. Turning organizer updates off stops them everywhere.
  }, appMissed && allowsPushPreference(settings, "organizerUpdates"));
  return null;
}

async function recordRecipient(
  params: {
    operationRef: FirebaseFirestore.DocumentReference;
    operation: OrganizerPostDeliveryOperationDocument;
    deps: OrganizerPostDeliveryDeps;
  },
  receiptRef: FirebaseFirestore.DocumentReference,
  evidence: RecipientEvidence,
  whatsapp: FollowerWhatsappDecision | null = null,
): Promise<void> {
  await receiptRef.firestore.runTransaction(async (tx) => {
    const existing = await tx.get(receiptRef);
    if (existing.exists) return;
    const timestamp = params.deps.now();
    const expiresAt = params.deps.timestampFromMillis(
      timestamp.toMillis() + receiptRetentionMs,
    );
    const receipt: OrganizerPostDeliveryRecipientDocument = {
      organizerId: params.operation.organizerId,
      postId: params.operation.postId,
      ...evidence,
      expiresAt,
      createdAt: timestamp,
      updatedAt: timestamp,
      ...(whatsapp ? {whatsappStatus: whatsapp.kind} : {}),
    };
    tx.create(receiptRef, receipt);
    if (whatsapp && params.operation.whatsapp) {
      stageFollowerWhatsappDecision({tx, db: receiptRef.firestore,
        operationRef: params.operationRef,
        campaignId: params.operation.whatsapp.campaignId,
        decision: whatsapp, increment: params.deps.increment});
    }
    const activityAvailable = !evidence.excluded &&
      evidence.activityStatus !== "failed";
    const pushAttempted = evidence.pushStatus === "accepted" ||
      evidence.pushStatus === "failed" || evidence.pushStatus === "unknown";
    tx.update(params.operationRef, {
      recipientCount: params.deps.increment(1),
      excludedCount: params.deps.increment(evidence.excluded ? 1 : 0),
      activityAvailableCount: params.deps.increment(activityAvailable ? 1 : 0),
      pushAttemptedCount: params.deps.increment(pushAttempted ? 1 : 0),
      pushAcceptedCount: params.deps.increment(
        evidence.pushStatus === "accepted" ? 1 : 0,
      ),
      pushFailedCount: params.deps.increment(
        evidence.pushStatus === "failed" ? 1 : 0,
      ),
      pushUnknownCount: params.deps.increment(
        evidence.pushStatus === "unknown" ? 1 : 0,
      ),
      updatedAt: params.deps.serverTimestamp(),
    });
  });
}

async function finishPage(params: {
  operationRef: FirebaseFirestore.DocumentReference;
  leaseOwner: string;
  cursorFollowId: string | null;
  hasMore: boolean;
  /** The first morning a follower on this page waits for. */
  heldUntil: number | null;
  deps: OrganizerPostDeliveryDeps;
}): Promise<CreateOrganizerPostCallableResponse | null> {
  return params.operationRef.firestore.runTransaction(async (tx) => {
    const snap = await tx.get(params.operationRef);
    if (!snap.exists) return null;
    const operation = snap.data() as OrganizerPostDeliveryOperationDocument;
    if (operation.leaseOwner !== params.leaseOwner) return null;
    const heldUntil = earlier(operation.heldUntil?.toMillis() ?? null,
      params.heldUntil);
    if (!params.hasMore && heldUntil !== null) {
      // Followers without a receipt are asleep. Read everyone again then;
      // those already told have receipts.
      tx.update(params.operationRef, {
        status: "processing",
        cursorFollowId: null,
        heldUntil: null,
        leaseOwner: nightLease,
        leaseExpiresAt: params.deps.timestampFromMillis(heldUntil),
        updatedAt: params.deps.serverTimestamp(),
      });
      return operationResponse({...operation, status: "processing"}, false);
    }
    if (params.hasMore) {
      tx.update(params.operationRef, {
        status: "pending",
        cursorFollowId: params.cursorFollowId,
        heldUntil: heldUntil === null ? null :
          params.deps.timestampFromMillis(heldUntil),
        leaseOwner: null,
        leaseExpiresAt: null,
        updatedAt: params.deps.serverTimestamp(),
      });
      return operationResponse({...operation, status: "pending"}, false);
    }
    const partial = operation.errorCodes.includes("linked-event-not-public") ||
      operation.activityAvailableCount + operation.excludedCount <
        operation.recipientCount ||
      operation.pushFailedCount > 0 || operation.pushUnknownCount > 0;
    const status = partial ? "partial" : "completed";
    const completedAt = params.deps.now();
    const whatsapp = operation.whatsapp ? stageFollowerWhatsappRelease({tx,
      db: params.operationRef.firestore, operationRef: params.operationRef,
      leg: operation.whatsapp, now: completedAt}) : undefined;
    const finished = {
      ...operation,
      ...(whatsapp ? {whatsapp} : {}),
      status,
      cursorFollowId: params.cursorFollowId,
      leaseOwner: null,
      leaseExpiresAt: null,
      completedAt,
    } as
      OrganizerPostDeliveryOperationDocument;
    tx.update(params.operationRef, {
      status,
      cursorFollowId: params.cursorFollowId,
      leaseOwner: null,
      leaseExpiresAt: null,
      completedAt,
      updatedAt: params.deps.serverTimestamp(),
    });
    return operationResponse(finished, false);
  });
}

/** Nobody can be told about an update that was deleted, so it is over. */
async function endWithoutPost(
  operationRef: FirebaseFirestore.DocumentReference,
  leaseOwner: string,
  deps: OrganizerPostDeliveryDeps,
): Promise<CreateOrganizerPostCallableResponse | null> {
  return operationRef.firestore.runTransaction(async (tx) => {
    const operation = (await tx.get(operationRef)).data() as
      OrganizerPostDeliveryOperationDocument | undefined;
    if (operation?.leaseOwner !== leaseOwner) return null;
    const ended = {
      status: "partial" as const,
      leaseOwner: null,
      leaseExpiresAt: null,
      errorCodes: [...new Set([...operation.errorCodes,
        "organizer-post-missing"])].slice(-20),
      completedAt: deps.now(),
    };
    tx.update(operationRef, {...ended, updatedAt: deps.serverTimestamp()});
    return operationResponse({...operation, ...ended}, false);
  });
}

/**
 * Puts a failed update aside for a while, longer after each try. Left waiting
 * as it was, a few that always fail would fill every run and hold up the rest.
 */
async function releaseOperation(
  operationRef: FirebaseFirestore.DocumentReference,
  leaseOwner: string,
  errorCode: string,
  deps: OrganizerPostDeliveryDeps,
): Promise<void> {
  await operationRef.firestore.runTransaction(async (tx) => {
    const snap = await tx.get(operationRef);
    if (!snap.exists) return;
    const operation = snap.data() as OrganizerPostDeliveryOperationDocument;
    if (operation.leaseOwner !== leaseOwner) return;
    // Suppression is a durable delivery decision, not a recent retry error.
    const suppressed = operation.errorCodes.includes(
      "linked-event-not-public");
    const errorCodes = [...new Set([...operation.errorCodes, errorCode])]
      .filter((code) => code !== "linked-event-not-public")
      .slice(suppressed ? -19 : -20);
    if (suppressed) errorCodes.push("linked-event-not-public");
    const wait = Math.min(longestRetryWaitMs,
      leaseDurationMs * 2 ** Math.min(operation.attemptCount - 1, 10));
    tx.update(operationRef, {
      status: "processing",
      leaseOwner: retryLease,
      leaseExpiresAt: deps.timestampFromMillis(deps.now().toMillis() + wait),
      errorCodes,
      updatedAt: deps.serverTimestamp(),
    });
  });
}

export function operationResponse(
  operation: OrganizerPostDeliveryOperationDocument,
  idempotentReplay: boolean,
): CreateOrganizerPostCallableResponse {
  const deliveryStatus = operation.status === "completed" ||
    operation.status === "partial" ? operation.status : "pending";
  return {
    postId: operation.postId,
    remainingWeeklyQuota: operation.remainingWeeklyQuota,
    deliveryStatus,
    recipientCount: operation.recipientCount,
    excludedCount: operation.excludedCount,
    activityAvailableCount: operation.activityAvailableCount,
    pushAttemptedCount: operation.pushAttemptedCount,
    pushAcceptedCount: operation.pushAcceptedCount,
    pushFailedCount: operation.pushFailedCount,
    pushUnknownCount: operation.pushUnknownCount,
    idempotentReplay,
    channels: operation.channels ?? ["app"],
    whatsapp: followerWhatsappResponse(operation.whatsapp),
  };
}

function deliveryErrorCode(error: unknown): string {
  if (error instanceof Error && error.message.length > 0) {
    return error.message.replace(/[^a-zA-Z0-9._-]/gu, "-").slice(0, 120);
  }
  return "organizer-follower-delivery-error";
}

export async function dispatchPendingOrganizerFollowerUpdatesHandler(
  deps: OrganizerPostDeliveryDeps = defaultOrganizerPostDeliveryDeps,
): Promise<void> {
  const db = deps.firestore();
  const now = deps.now();
  const [pending, expired] = await Promise.all([
    db.collection("organizerPostDeliveryOperations")
      .where("status", "==", "pending").limit(10).get(),
    db.collection("organizerPostDeliveryOperations")
      .where("status", "==", "processing")
      .where("leaseExpiresAt", "<=", now).limit(10).get(),
  ]);
  const postIds = [...new Set([
    ...pending.docs.map((doc) => doc.id),
    ...expired.docs.map((doc) => doc.id),
  ])];
  await eachRecord("Updates to followers", postIds.map((id) => ({id})),
    ({id}) => dispatchOrganizerPostDelivery(id, deps, 10));
  await sendDueNewEventNews(deps);
  // WhatsApp legs are sent by the campaign engine; mirror their counts.
  const sending = await db.collection("organizerPostDeliveryOperations")
    .where("whatsapp.status", "==", "sending").limit(20).get();
  for (const doc of sending.docs) {
    await syncFollowerWhatsappLeg(db, doc.id, deps.now()).catch((error) =>
      logger.error("Follower WhatsApp counts will resync", {
        postId: doc.id, error: errorFacts(error)}));
  }
}

export const dispatchPendingOrganizerFollowerUpdates = onSchedule(
  {
    schedule: "every 5 minutes",
    timeZone: "Asia/Kolkata",
    timeoutSeconds: 540,
    maxInstances: 1,
  },
  async () => dispatchPendingOrganizerFollowerUpdatesHandler(),
);
