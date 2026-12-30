import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import {requireAuth} from "../../platform/access/auth";
import type {OrganizerPostDeliveryOperationDocument} from "../../platform/generated/firestoreAdminTypes";
import type {CreateOrganizerPostCallablePayload} from
  "../../platform/generated/createOrganizerPostCallablePayload";
import type {CreateOrganizerPostCallableResponse} from
  "../../platform/generated/createOrganizerPostCallableResponse";
import {
  validateCreateOrganizerPostCallablePayload,
} from "../../platform/generated/validators/createOrganizerPostInput";
import {validateCallableWithAjv} from "../../platform/callables/validation";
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
import {organizerManagers} from "../../platform/callables/policies";
import {callable} from "../../platform/callables/callable";
import {usesChannel} from "../../platform/messaging/messageTypes";
import {readRecord} from
  "../../platform/records/checkedReads";
import {validateOrganizerPostDeliveryOperationDocument} from
  "../../platform/generated/validators/organizerPostDeliveryOperationDocument";
import {validateEventDocument} from
  "../../platform/generated/validators/eventDocument";
import {validateOrganizerDocument} from
  "../../platform/generated/validators/organizerDocument";


const weeklyQuota = 3;
const quotaWindowMs = 7 * 24 * 60 * 60 * 1000;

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
    const operation = readRecord(existingOperation,
      validateOrganizerPostDeliveryOperationDocument);
    requireMatchingReplay(operation, {authorUid, payloadHash, data});
    const dispatched = await deps.dispatchDelivery?.(postId);
    if (dispatched) return {...dispatched, idempotentReplay: true};
    const refreshed = await operationRef.get();
    return operationResponse(
      readRecord(refreshed, validateOrganizerPostDeliveryOperationDocument),
      true,
    );
  }

  await deps.checkRateLimit?.(db, authorUid, "createOrganizerPost", {
    maxRequests: 10, windowMs: 60 * 1000,
  });
  const organizerRef = db.collection("organizers").doc(data.organizerId);
  const postsRef = organizerRef.collection("posts");
  const postRef = postsRef.doc(postId);
  const quotaWindowStart = deps.timestampFromMillis(
    deps.now().getTime() - quotaWindowMs
  );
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
      whatsappSender,
    ] = await Promise.all([
      tx.get(organizerRef),
      tx.get(db.collection("deletedUsers").doc(authorUid)),
      eventRef ? tx.get(eventRef) : Promise.resolve(null),
      tx.get(postsRef.where("createdAt", ">=", quotaWindowStart)),
      tx.get(operationRef),
      whatsappOn ?
        findFollowerWhatsappSender(db, data.organizerId,
          (query) => tx.get(query)) :
        Promise.resolve(null),
    ]);
    if (operationSnap.exists) {
      const operation = readRecord(operationSnap,
        validateOrganizerPostDeliveryOperationDocument);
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
      throw new HttpsError("not-found", "Organizer not found.");
    }
    const organizer = readRecord(organizerSnap, validateOrganizerDocument);
    if (!organizerCan(organizer, authorUid, "messages")) {
      throw new HttpsError(
        "permission-denied",
        "Only organizer owners and managers can create posts."
      );
    }
    if (data.eventId) {
      if (!eventSnap?.exists) {
        throw new HttpsError("not-found", "Linked event not found.");
      }
      const rawEvent = eventSnap.data();
      if (!rawEvent || !isEventPubliclyAccessible(rawEvent)) {
        throw new HttpsError("failed-precondition",
          "Publish the event before linking a follower update.");
      }
      const event = readRecord(eventSnap, validateEventDocument);
      if ((event.organizerId) !== data.organizerId) {
        throw new HttpsError(
          "failed-precondition",
          "Linked event must belong to this organizer."
        );
      }
    }
    // One allowance for the update whichever channels it uses: a WhatsApp
    // send is the same post, so the weekly (and owner-view monthly) caps
    // count it.
    const activeCount = postsSnap.docs
      .filter((doc) => doc.data().status === "active").length;
    if (activeCount >= weeklyQuota) {
      throw new HttpsError(
        "resource-exhausted",
        "This organizer has used its 3 follower posts for the last 7 days."
      );
    }
    remainingWeeklyQuota = Math.max(0, weeklyQuota - activeCount - 1);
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
  const operation = readRecord((await operationRef.get()),
    validateOrganizerPostDeliveryOperationDocument);
  return operationResponse(operation, idempotentReplay);
}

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
      "This request id is already bound to different post content.",
    );
  }
}

export const createOrganizerPost = callable({
  name: "createOrganizerPost",
  policy: organizerManagers,
  input: validateCreateOrganizerPostCallablePayload,
  handler: (request) => createOrganizerPostHandler(request),
});
