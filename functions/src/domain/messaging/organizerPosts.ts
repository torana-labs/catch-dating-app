import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import {requireAuth} from "../../platform/access/auth";
import type {
  EventDocument,
  OrganizerDocument,
  OrganizerPostDeliveryOperationDocument,
} from "../../platform/generated/firestoreAdminTypes";
import type {CreateOrganizerPostCallablePayload} from
  "../../platform/generated/createOrganizerPostCallablePayload";
import type {CreateOrganizerPostCallableResponse} from
  "../../platform/generated/createOrganizerPostCallableResponse";
import {
  validateCreateOrganizerPostCallablePayload,
} from "../../platform/generated/validators/createOrganizerPostInput";
import {requireDoc, validateCallableWithAjv} from "../../platform/callables/validation";
import {organizerCan} from
  "../../platform/access/organizerPermissions";
import {
  dispatchOrganizerPostDelivery,
  operationResponse,
  organizerPostId,
  organizerPostPayloadHash,
} from "./organizerPostDelivery";
import {checkRateLimit as defaultCheckRateLimit} from "../../platform/callables/rateLimit";
import {assertOutboundContentAllowed} from
  "./communications/outboundContentPolicy";
import {isEventPubliclyAccessible} from
  "../events/eventPublicationAccess";
import {
  findFollowerWhatsappSender,
  followerWhatsappCampaign,
  followerWhatsappCampaignId,
  initialFollowerWhatsappLeg,
} from "./organizerFollowerWhatsappLeg";
import {followerPostsSince, followerWhatsappAllowance,
  followerWhatsappLimit} from "./organizerFollowerWhatsappAllowance";
import type {GetFollowerUpdateAllowanceCallableResponse} from
  "../../platform/generated/getFollowerUpdateAllowanceCallableResponse";
import {validateGetFollowerUpdateAllowanceCallablePayload} from
  "../../platform/generated/validators/getFollowerUpdateAllowanceInput";
import {requireOrganizerManager} from
  "../../platform/access/organizerManagerAuthority";
import {checkInstanceRateLimit} from
  "../../platform/callables/instanceRateLimit";
import {organizerManagers} from "../../platform/callables/policies";
import {callable} from "../../platform/callables/callable";
import {usesChannel} from "../../platform/messaging/messageTypes";


const weeklyQuota = 3;
const quotaWindowMs = 7 * 24 * 60 * 60 * 1000;

/** The posts of the last 7 days that count towards the weekly quota. */
function weeklyPosts(posts: readonly FirebaseFirestore.DocumentSnapshot[],
  nowMillis: number): FirebaseFirestore.DocumentSnapshot[] {
  return posts.filter((post) => post.data()?.status === "active" &&
    (post.data()!.createdAt as FirebaseFirestore.Timestamp).toMillis() >=
      nowMillis - quotaWindowMs);
}

interface CreateOrganizerPostDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => Date;
  timestampFromMillis: (millis: number) => FirebaseFirestore.Timestamp;
  serverTimestamp: () => FirebaseFirestore.FieldValue;
  checkRateLimit?: typeof defaultCheckRateLimit;
  dispatchDelivery?: (
    postId: string
  ) => Promise<CreateOrganizerPostCallableResponse | null>;
  /** Whether updates may use WhatsApp; only tests replace it. */
  whatsappOn?: boolean;
}

const defaultDeps: CreateOrganizerPostDeps = {
  firestore: () => admin.firestore(),
  now: () => new Date(),
  timestampFromMillis: (millis) => admin.firestore.Timestamp.fromMillis(millis),
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
  checkRateLimit: defaultCheckRateLimit,
  dispatchDelivery: dispatchOrganizerPostDelivery,
};

export async function createOrganizerPostHandler(
  request: CallableRequest<unknown>,
  deps: CreateOrganizerPostDeps = defaultDeps
): Promise<CreateOrganizerPostCallableResponse> {
  const authorUid = requireAuth(request);
  const data = validateCallableWithAjv<CreateOrganizerPostCallablePayload>(
    request,
    validateCreateOrganizerPostCallablePayload,
    normalizeCreateOrganizerPostPayload
  );
  assertOutboundContentAllowed(
    [data.text],
    "This follower update contains language that cannot be delivered.",
  );
  // The message module decides how an update goes out; data.channels, which
  // older apps still send, changes nothing.
  const whatsappOn = deps.whatsappOn ??
    usesChannel("organizerNews", "whatsapp");
  const db = deps.firestore();
  const postId = organizerPostId({
    organizerId: data.organizerId,
    authorUid,
    requestId: data.requestId,
  });
  const payloadHash = organizerPostPayloadHash({
    organizerId: data.organizerId,
    authorUid,
    text: data.text,
    photoPath: data.photoPath,
    eventId: data.eventId,
  });
  const operationRef = db.collection("organizerPostDeliveryOperations")
    .doc(postId);
  const existingOperation = await operationRef.get();
  if (existingOperation.exists) {
    const operation = existingOperation.data() as
      OrganizerPostDeliveryOperationDocument;
    requireMatchingReplay(operation, {authorUid, payloadHash, data});
    const dispatched = await deps.dispatchDelivery?.(postId);
    if (dispatched) return {...dispatched, idempotentReplay: true};
    const refreshed = await operationRef.get();
    return operationResponse(
      refreshed.data() as OrganizerPostDeliveryOperationDocument,
      true,
    );
  }

  await deps.checkRateLimit?.(db, authorUid, "createOrganizerPost", {
    maxRequests: 10, windowMs: 60 * 1000,
  });
  const organizerRef = db.collection("organizers").doc(data.organizerId);
  const postsRef = organizerRef.collection("posts");
  const postRef = postsRef.doc(postId);
  const nowMillis = deps.now().getTime();
  const postsSince = deps.timestampFromMillis(followerPostsSince(nowMillis));
  let remainingWeeklyQuota = 0;
  let idempotentReplay = false;
  const campaignId = followerWhatsappCampaignId(postId);
  const campaignRef = db.collection("organizerCampaigns").doc(campaignId);

  await db.runTransaction(async (tx) => {
    const eventRef = data.eventId ?
      db.collection("events").doc(data.eventId) : null;
    const [
      organizerSnap,
      deletedUserSnap,
      eventSnap,
      postsSnap,
      operationSnap,
      sender,
    ] = await Promise.all([
      tx.get(organizerRef),
      tx.get(db.collection("deletedUsers").doc(authorUid)),
      eventRef ? tx.get(eventRef) : Promise.resolve(null),
      tx.get(postsRef.where("createdAt", ">=", postsSince)),
      tx.get(operationRef),
      whatsappOn ?
        findFollowerWhatsappSender(db, data.organizerId,
          (query) => tx.get(query)) :
        Promise.resolve(null),
    ]);
    if (operationSnap.exists) {
      const operation = operationSnap.data() as
        OrganizerPostDeliveryOperationDocument;
      requireMatchingReplay(operation, {
        authorUid,
        payloadHash,
        data,
      });
      remainingWeeklyQuota = operation.remainingWeeklyQuota;
      idempotentReplay = true;
      return;
    }
    if (deletedUserSnap.exists) {
      throw new HttpsError(
        "failed-precondition",
        "This account cannot create organizer posts."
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
    if (!organizerCan(organizer, authorUid, "messages")) {
      throw new HttpsError(
        "permission-denied",
        "Only organizer owners and managers can create posts."
      );
    }
    if (data.eventId) {
      if (!eventSnap?.exists) {
        throw new HttpsError("not-found",
          "We couldn't find that event. It may have been removed.");
      }
      const rawEvent = eventSnap.data();
      if (!rawEvent || !isEventPubliclyAccessible(rawEvent)) {
        throw new HttpsError("failed-precondition",
          "Publish the event before linking a follower update.");
      }
      const event = requireDoc<EventDocument>(eventSnap, "EventDocument");
      if ((event.organizerId) !== data.organizerId) {
        throw new HttpsError(
          "failed-precondition",
          "Linked event must belong to this organizer."
        );
      }
    }
    // One allowance for the update whichever channels it uses: a WhatsApp
    // send is the same post, so the weekly cap counts it.
    const activeCount = weeklyPosts(postsSnap.docs, nowMillis).length;
    if (activeCount >= weeklyQuota) {
      throw new HttpsError(
        "resource-exhausted",
        "This organizer has used its 3 follower posts for the last 7 days."
      );
    }
    remainingWeeklyQuota = Math.max(0, weeklyQuota - activeCount - 1);
    // Past the WhatsApp limit the update goes out in the app alone.
    const whatsappSender = sender && (await followerWhatsappAllowance(db,
      {doc: (ref) => tx.get(ref)}, postsSnap.docs, nowMillis)).left > 0 ?
      sender : null;
    const post = {
      authorUid,
      text: data.text,
      photoPath: data.photoPath ?? null,
      eventId: data.eventId ?? null,
      audience: "followers",
      createdAt: deps.serverTimestamp(),
      status: "active",
    };
    tx.create(postRef, post);
    const createdAt = deps.timestampFromMillis(deps.now().getTime());
    if (whatsappSender) {
      tx.create(campaignRef, followerWhatsappCampaign({
        organizerId: data.organizerId, authorUid, postId, text: data.text,
        sender: whatsappSender, now: createdAt}));
    }
    const operation: OrganizerPostDeliveryOperationDocument = {
      organizerId: data.organizerId,
      postId,
      authorUid,
      requestId: data.requestId,
      payloadHash,
      status: "pending",
      remainingWeeklyQuota,
      cursorFollowId: null,
      recipientCount: 0,
      excludedCount: 0,
      activityAvailableCount: 0,
      pushAttemptedCount: 0,
      pushAcceptedCount: 0,
      pushFailedCount: 0,
      pushUnknownCount: 0,
      errorCodes: [],
      attemptCount: 0,
      leaseOwner: null,
      leaseExpiresAt: null,
      createdAt,
      updatedAt: createdAt,
      completedAt: null,
      ...(whatsappSender ? {channels: ["app", "whatsapp"],
        whatsapp: initialFollowerWhatsappLeg(campaignId)} : {}),
    };
    tx.create(operationRef, operation);
  });

  const dispatched = await deps.dispatchDelivery?.(postId);
  if (dispatched) return {...dispatched, idempotentReplay};
  const operation = (await operationRef.get()).data() as
    OrganizerPostDeliveryOperationDocument;
  return operationResponse(operation, idempotentReplay);
}

/**
 * What a host sees before writing to followers: how many updates are left
 * this week, how many of them can also go out on WhatsApp, and when the next
 * one can.
 */
export async function getFollowerUpdateAllowanceHandler(
  request: CallableRequest<unknown>,
  deps: Pick<CreateOrganizerPostDeps, "firestore" | "now" |
    "timestampFromMillis" | "whatsappOn"> = defaultDeps
): Promise<GetFollowerUpdateAllowanceCallableResponse> {
  const actorUid = requireAuth(request);
  const {organizerId} = validateCallableWithAjv(request,
    validateGetFollowerUpdateAllowanceCallablePayload);
  checkInstanceRateLimit(actorUid, "getFollowerUpdateAllowance",
    {maxRequests: 60, windowMs: 60 * 1000});
  const db = deps.firestore();
  await requireOrganizerManager({db, organizerId, actorUid,
    need: "messages"});
  const nowMillis = deps.now().getTime();
  const [posts, sender] = await Promise.all([
    db.collection("organizers").doc(organizerId).collection("posts")
      .where("createdAt", ">=",
        deps.timestampFromMillis(followerPostsSince(nowMillis))).get(),
    deps.whatsappOn ?? usesChannel("organizerNews", "whatsapp") ?
      findFollowerWhatsappSender(db, organizerId) : null,
  ]);
  const week = weeklyPosts(posts.docs, nowMillis).map((post) =>
    (post.data()!.createdAt as FirebaseFirestore.Timestamp).toMillis())
    .sort((a, b) => a - b);
  const left = Math.max(0, weeklyQuota - week.length);
  const whatsapp = await followerWhatsappAllowance(db,
    {doc: (ref) => ref.get()}, posts.docs, nowMillis);
  return {
    updates: {limit: weeklyQuota, days: 7, left, nextAtMillis: left > 0 ?
      null : week[week.length - weeklyQuota] + quotaWindowMs},
    whatsapp: {available: sender !== null,
      limit: followerWhatsappLimit.messages, days: followerWhatsappLimit.days,
      ...whatsapp},
  };
}

export const getFollowerUpdateAllowance = callable({
  name: "getFollowerUpdateAllowance",
  policy: organizerManagers,
  input: validateGetFollowerUpdateAllowanceCallablePayload,
  handler: (request) => getFollowerUpdateAllowanceHandler(request),
});

function normalizeCreateOrganizerPostPayload(raw: unknown): unknown {
  if (typeof raw !== "object" || raw === null || Array.isArray(raw)) return raw;
  const input = raw as Record<string, unknown>;
  const normalized = {...input};
  for (const field of [
    "organizerId", "requestId", "text", "photoPath", "eventId",
  ]) {
    if (typeof normalized[field] === "string") {
      normalized[field] = normalized[field].trim();
      if ((field === "photoPath" || field === "eventId") &&
          normalized[field] === "") {
        delete normalized[field];
      }
    }
  }
  return normalized;
}

function requireMatchingReplay(
  operation: OrganizerPostDeliveryOperationDocument,
  params: {
    authorUid: string;
    payloadHash: string;
    data: CreateOrganizerPostCallablePayload;
  },
): void {
  // A post made while hosts still picked WhatsApp has that in its hash.
  const chosenHash = organizerPostPayloadHash({...params.data,
    authorUid: params.authorUid, channels: ["app", "whatsapp"]});
  if (operation.organizerId !== params.data.organizerId ||
      operation.authorUid !== params.authorUid ||
      operation.requestId !== params.data.requestId ||
      operation.payloadHash !== params.payloadHash &&
        operation.payloadHash !== chosenHash) {
    throw new HttpsError(
      "already-exists",
      "This post was already saved with different words. Refresh and try " +
        "again.",
    );
  }
}

export const createOrganizerPost = callable({
  name: "createOrganizerPost",
  policy: organizerManagers,
  input: validateCreateOrganizerPostCallablePayload,
  handler: (request) => createOrganizerPostHandler(request),
});
