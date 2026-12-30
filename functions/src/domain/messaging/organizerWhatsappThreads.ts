import {createHash} from "crypto";
import {openChannel, WHATSAPP_PAUSED} from
  "../../platform/messaging/openChannel";
import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../platform/access/auth";
import type {
  OrganizerCampaignRecipientDocument,
  OrganizerContactDocument,
  HostWhatsappThreadViewDocument,
  OrganizerMessagingWebhookEventDocument,
  OrganizerWhatsappMessageDocument,
  OrganizerWhatsappReplyOperationDocument,
  OrganizerWhatsappThreadDocument,
} from "../../platform/generated/firestoreAdminTypes";
import type {SendOrganizerWhatsappReplyCallablePayload} from
  "../../platform/generated/sendOrganizerWhatsappReplyCallablePayload";
import type {SendOrganizerWhatsappReplyCallableResponse} from
  "../../platform/generated/sendOrganizerWhatsappReplyCallableResponse";
import {
  validateSendOrganizerWhatsappReplyCallablePayload,
} from
  "../../platform/generated/validators/sendOrganizerWhatsappReplyInput";
import {WHATSAPP_ENDPOINT_STOPS, whatsappStopId} from
  "../../platform/contact/organizerWhatsappStops";
import {isUnknownWhatsappSender} from "./unknownWhatsappSender";
import {requireOrganizerManager} from
  "../../platform/access/organizerManagerAuthority";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {assertOutboundContentAllowed} from
  "./communications/outboundContentPolicy";
import {organizerContactChannelStateId} from
  "../audience/contactChannelState";
import {
  metaWhatsappAppId,
  metaWhatsappAppSecret,
  metaWhatsappConfigId,
  organizerWhatsappAccessTokens,
} from "./organizerMessagingSetup";
import {whatsappRefusal} from "../organizers/whatsappRefusal";
import {
  MetaProviderError,
  MetaWhatsappProvider,
  OrganizerTokenStore,
  metaWhatsappGraphVersion,
} from "../../platform/delivery/organizerWhatsappProvider";
import {BRAND} from "../../platform/generated/brand";
import {logHiddenCause} from "../../platform/callables/hiddenCause";
import {organizerManagers} from "../../platform/callables/policies";
import {callableAsWhatsappReader} from "../../platform/callables/callable";
import {readRecord, readRecordIfAny} from
  "../../platform/records/checkedReads";
import {validateOrganizerCampaignDocument} from
  "../../platform/generated/validators/organizerCampaignDocument";
import {validateOrganizerContactChannelStateDocument} from
  "../../platform/generated/validators/organizerContactChannelStateDocument";
import {validateOrganizerContactDocument} from
  "../../platform/generated/validators/organizerContactDocument";
import {validateOrganizerContactEventEdgeDocument} from
  "../../platform/generated/validators/organizerContactEventEdgeDocument";
import {validateOrganizerSenderConnectionDocument} from
  "../../platform/generated/validators/organizerSenderConnectionDocument";
import {validateOrganizerWhatsappMessageDocument} from
  "../../platform/generated/validators/organizerWhatsappMessageDocument";
import {validateOrganizerWhatsappReplyOperationDocument} from
  "../../platform/generated/validators/organizerWhatsappReplyOperationDocument";
import {validateOrganizerWhatsappThreadDocument} from
  "../../platform/generated/validators/organizerWhatsappThreadDocument";

const dayMillis = 24 * 60 * 60 * 1000;
export const whatsappServiceWindowMillis = dayMillis;
export const whatsappThreadRetentionMillis = 365 * dayMillis;

interface WhatsappThreadDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => FirebaseFirestore.Timestamp;
  checkRateLimit: typeof checkRateLimit;
  provider: () => MetaWhatsappProvider;
  tokenStore: OrganizerTokenStore;
}

const defaultDeps: WhatsappThreadDeps = {
  firestore: () => admin.firestore(),
  now: () => admin.firestore.Timestamp.now(),
  checkRateLimit,
  provider: () => new MetaWhatsappProvider({
    appId: metaWhatsappAppId.value(),
    appSecret: metaWhatsappAppSecret.value(),
    configId: metaWhatsappConfigId.value(),
    graphVersion: metaWhatsappGraphVersion.value(),
  }),
  tokenStore: new OrganizerTokenStore(),
};

/** Persists one resolved inbound text body with a rolling 12-month TTL. */
export async function persistInboundWhatsappMessage(params: {
  db: FirebaseFirestore.Firestore;
  event: OrganizerMessagingWebhookEventDocument;
  contactId: string;
  recipient?: OrganizerCampaignRecipientDocument;
  now: FirebaseFirestore.Timestamp;
}): Promise<void> {
  const organizerId = params.event.organizerId;
  const connectionId = params.event.connectionId;
  const providerMessageId = params.event.providerMessageId;
  const endpointHash = params.event.endpointHash;
  const body = params.event.inboundBody;
  if (!organizerId || !connectionId || !providerMessageId || !endpointHash ||
      !body) return;
  const occurredAt = params.event.providerOccurredAt ?? params.now;
  const threadId = organizerWhatsappThreadId(
    organizerId,
    params.contactId
  );
  const messageId = organizerWhatsappMessageId(
    organizerId,
    providerMessageId
  );
  const [campaignEventId, edgeSnapshot] = await Promise.all([
    loadRecipientEventId(params.db, params.recipient),
    params.db.collection("organizerContactEventEdges")
      .where("contactId", "==", params.contactId).limit(50).get(),
  ]);
  const eventIds = new Set(edgeSnapshot.docs.flatMap((document) => {
    const edge = readRecord(document,
      validateOrganizerContactEventEdgeDocument);
    return edge.organizerId === organizerId ? [edge.eventId] : [];
  }));
  if (campaignEventId) eventIds.add(campaignEventId);
  const threadRef = params.db.collection("organizerWhatsappThreads")
    .doc(threadId);
  const messageRef = params.db.collection("organizerWhatsappMessages")
    .doc(messageId);
  await params.db.runTransaction(async (tx) => {
    const [existingMessage, existingThreadSnapshot] = await Promise.all([
      tx.get(messageRef),
      tx.get(threadRef),
    ]);
    if (existingMessage.exists) return;
    const existing = readRecordIfAny(existingThreadSnapshot,
      validateOrganizerWhatsappThreadDocument);
    const lastInboundAt = laterTimestamp(existing?.lastInboundAt, occurredAt);
    const serviceWindowExpiresAt = admin.firestore.Timestamp.fromMillis(
      lastInboundAt.toMillis() + whatsappServiceWindowMillis
    );
    const expiresAt = laterTimestamp(
      existing?.expiresAt,
      admin.firestore.Timestamp.fromMillis(
        occurredAt.toMillis() + whatsappThreadRetentionMillis
      )
    );
    const isLatest = !existing ||
      occurredAt.toMillis() >= existing.lastMessageAt.toMillis();
    const thread: OrganizerWhatsappThreadDocument = {
      schemaVersion: 1,
      threadId,
      organizerId,
      contactId: params.contactId,
      connectionId,
      endpointHash,
      // No contact holds this number, so the conversation does.
      ...(isUnknownWhatsappSender(params.contactId) ? {senderPhoneE164:
        params.event.senderPhoneE164 ?? existing?.senderPhoneE164 ?? null} :
        {}),
      eventIds: [...new Set([
        ...(existing?.eventIds ?? []),
        ...eventIds,
      ])].sort().slice(0, 50),
      lastMessageBody: isLatest ? body : existing!.lastMessageBody,
      lastMessageDirection: isLatest ?
        "inbound" : existing!.lastMessageDirection,
      lastMessageAt: isLatest ? occurredAt : existing!.lastMessageAt,
      lastInboundAt,
      serviceWindowExpiresAt,
      messageCount: (existing?.messageCount ?? 0) + 1,
      createdAt: existing?.createdAt ?? params.now,
      updatedAt: params.now,
      expiresAt,
    };
    const message: OrganizerWhatsappMessageDocument = {
      schemaVersion: 1,
      messageId,
      threadId,
      organizerId,
      contactId: params.contactId,
      connectionId,
      direction: "inbound",
      body,
      providerMessageId,
      actorUid: null,
      occurredAt,
      createdAt: params.now,
      expiresAt: admin.firestore.Timestamp.fromMillis(
        occurredAt.toMillis() + whatsappThreadRetentionMillis
      ),
    };
    tx.set(threadRef, thread);
    tx.create(messageRef, message);
  });
}

/** The most people one unknown number is checked against for a block. */
const SHARED_NUMBER_LIMIT = 50;

/** Sends a free-form reply only inside the latest inbound 24-hour window. */
export async function sendOrganizerWhatsappReplyHandler(
  request: CallableRequest<unknown>,
  deps: WhatsappThreadDeps = defaultDeps
): Promise<SendOrganizerWhatsappReplyCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<
    SendOrganizerWhatsappReplyCallablePayload
  >(
    request,
    validateSendOrganizerWhatsappReplyCallablePayload,
    normalizePayload
  );
  assertOutboundContentAllowed(
    [data.body],
    "This WhatsApp reply contains language that cannot be delivered.",
  );
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "sendOrganizerWhatsappReply", {
    maxRequests: 30, windowMs: 60 * 1000,
  });
  await requireOrganizerManager({db, organizerId: data.organizerId, actorUid, need: "messages"});
  const whatsapp = await openChannel(db, "conversationReply", "whatsapp");
  const now = deps.now();
  const messageId = organizerWhatsappMessageId(
    data.organizerId,
    `reply|${data.threadId}|${data.idempotencyKey}`
  );
  const operationId = organizerWhatsappReplyOperationId(
    data.organizerId,
    data.threadId,
    data.idempotencyKey
  );
  const bodyHash = sha256(data.body);
  const messageRef = db.collection("organizerWhatsappMessages").doc(messageId);
  const threadRef = db.collection("organizerWhatsappThreads")
    .doc(data.threadId);
  const expiresAt = admin.firestore.Timestamp.fromMillis(
    now.toMillis() + whatsappThreadRetentionMillis
  );
  const operationRef = db.collection("organizerWhatsappReplyOperations")
    .doc(operationId);
  const reservation = await db.runTransaction(async (tx) => {
    const [operationSnapshot, messageSnapshot, threadSnapshot] =
      await Promise.all([
        tx.get(operationRef),
        tx.get(messageRef),
        tx.get(threadRef),
      ]);
    const existingMessage = readRecordIfAny(messageSnapshot,
      validateOrganizerWhatsappMessageDocument);
    if (existingMessage) {
      if (existingMessage.organizerId !== data.organizerId ||
          existingMessage.threadId !== data.threadId ||
          existingMessage.body !== data.body) {
        throw new HttpsError("already-exists", "Reply key is already in use.");
      }
      return {
        kind: "replay" as const,
        response: {
          organizerId: data.organizerId,
          threadId: data.threadId,
          messageId,
          providerMessageId: existingMessage.providerMessageId,
          sentAtMillis: existingMessage.occurredAt.toMillis(),
          replayed: true,
        } satisfies SendOrganizerWhatsappReplyCallableResponse,
      };
    }
    const operation = readRecordIfAny(operationSnapshot,
      validateOrganizerWhatsappReplyOperationDocument);
    if (operation) {
      assertMatchingReplyOperation(operation, {
        organizerId: data.organizerId,
        threadId: data.threadId,
        messageId,
        bodyHash,
        expectedLastInboundAtMillis: data.expectedLastInboundAtMillis,
      });
      throw new HttpsError(
        operation.state === "unknown" ? "failed-precondition" : "aborted",
        operation.state === "unknown" ?
          "WhatsApp accepted an attempt with an unknown outcome. Refresh " +
            "before deciding whether to send a new reply." :
          "This WhatsApp reply is already being delivered."
      );
    }
    if (!whatsapp) throw new HttpsError("unavailable", WHATSAPP_PAUSED);
    const thread = readRecordIfAny(threadSnapshot,
      validateOrganizerWhatsappThreadDocument);
    if (!thread || thread.organizerId !== data.organizerId ||
        thread.expiresAt.toMillis() <= now.toMillis()) {
      throw new HttpsError("not-found", "WhatsApp thread not found.");
    }
    if (thread.lastInboundAt.toMillis() !==
        data.expectedLastInboundAtMillis) {
      throw new HttpsError(
        "aborted",
        "This WhatsApp service window changed. Refresh and try again."
      );
    }
    if (!isWhatsappServiceWindowOpen(
      thread.lastInboundAt.toMillis(),
      now.toMillis()
    )) {
      throw new HttpsError(
        "failed-precondition",
        "The WhatsApp customer-service window is closed. Use an approved " +
          "template instead."
      );
    }
    const contactRef = db.collection("organizerContacts")
      .doc(thread.contactId);
    const connectionRef = db.collection("organizerSenderConnections")
      .doc(thread.connectionId);
    const channelRef = db.collection("organizerContactChannelStates")
      .doc(organizerContactChannelStateId(
        data.organizerId,
        thread.contactId
      ));
    const unknownSender = isUnknownWhatsappSender(thread.contactId);
    const [contactSnapshot, connectionSnapshot, channelSnapshot,
      stopSnapshot, sameNumber] = await Promise.all([
      tx.get(contactRef),
      tx.get(connectionRef),
      tx.get(channelRef),
      unknownSender ? tx.get(db.collection(WHATSAPP_ENDPOINT_STOPS)
        .doc(whatsappStopId(data.organizerId, thread.endpointHash))) : null,
      unknownSender ? tx.get(db.collection("organizerContactChannelStates")
        .where("organizerId", "==", data.organizerId)
        .where("endpointHash", "==", thread.endpointHash)
        .limit(SHARED_NUMBER_LIMIT)) : null,
    ]);
    const contact = readRecordIfAny(contactSnapshot,
      validateOrganizerContactDocument);
    const connection = readRecordIfAny(connectionSnapshot,
      validateOrganizerSenderConnectionDocument);
    const channel = readRecordIfAny(channelSnapshot,
      validateOrganizerContactChannelStateDocument);
    let phoneE164: string | null = null;
    if (unknownSender) {
      phoneE164 = thread.senderPhoneE164 ?? null;
    } else if (contact && contact.organizerId === data.organizerId &&
        contact.deletedAt === null && contact.hiddenAt == null &&
        contact.identityState !== "merged") {
      phoneE164 = contact.phoneE164;
    }
    if (!phoneE164) {
      throw new HttpsError("failed-precondition", unknownSender ?
        "We don’t have this number. Answer them in WhatsApp." :
        "Customer phone is missing.");
    }
    // Nobody holds this conversation, so a stop from the number counts, and
    // so does a block on anyone who shares it. A full page could hide one.
    if (stopSnapshot?.exists ||
        (sameNumber?.docs.length ?? 0) >= SHARED_NUMBER_LIMIT ||
        sameNumber?.docs.some((state) =>
          state.data().adminSuppressed === true ||
          state.data().suppressionStatus === "optedOut")) {
      throw new HttpsError("failed-precondition",
        "WhatsApp messages to this number are stopped.");
    }
    if (!connection || connection.organizerId !== data.organizerId ||
        connection.status !== "active" || !connection.phoneNumberId ||
        !connection.secretVersionResource) {
      throw new HttpsError(
        "failed-precondition",
        "WhatsApp sender must be active."
      );
    }
    if (channel?.adminSuppressed === true ||
        channel?.suppressionStatus === "optedOut") {
      throw new HttpsError(
        "failed-precondition",
        "WhatsApp messages are suppressed for this customer."
      );
    }
    const replyOperation: OrganizerWhatsappReplyOperationDocument = {
      schemaVersion: 1,
      operationId,
      organizerId: data.organizerId,
      threadId: data.threadId,
      contactId: thread.contactId,
      messageId,
      bodyHash,
      expectedLastInboundAtMillis: data.expectedLastInboundAtMillis,
      actorUid,
      state: "pending",
      providerMessageId: null,
      createdAt: now,
      updatedAt: now,
      expiresAt,
    };
    tx.create(operationRef, replyOperation);
    return {
      kind: "reserved" as const,
      whatsapp,
      connection,
      connectionId: thread.connectionId,
      phoneE164,
      contactId: thread.contactId,
    };
  });
  if (reservation.kind === "replay") return reservation.response;

  let accessToken: string;
  try {
    accessToken = await deps.tokenStore.access(
      reservation.connection.secretVersionResource!
    );
  } catch (error) {
    logHiddenCause("reading an organizer’s WhatsApp sign-in", error);
    await deletePendingReplyOperation(db, operationRef, bodyHash);
    throw new HttpsError(
      "internal",
      "WhatsApp sender credentials are unavailable."
    );
  }
  let sent: {providerMessageId: string};
  try {
    sent = await reservation.whatsapp.sendText(deps.provider(), {
      accessToken,
      phoneNumberId: reservation.connection.phoneNumberId!,
      toE164: reservation.phoneE164,
      body: data.body,
    });
  } catch (error) {
    if (error instanceof MetaProviderError && error.httpStatus === null) {
      await markReplyOperationUnknown(db, operationRef, bodyHash, deps.now());
      throw new HttpsError(
        "unavailable",
        "WhatsApp delivery could not be confirmed. Refresh before sending " +
          "another reply."
      );
    }
    await deletePendingReplyOperation(db, operationRef, bodyHash);
    throw whatsappRefusal(error, "WhatsApp didn’t send this reply. It may " +
      "be more than 24 hours since they last wrote.");
  }
  const message: OrganizerWhatsappMessageDocument = {
    schemaVersion: 1,
    messageId,
    threadId: data.threadId,
    organizerId: data.organizerId,
    contactId: reservation.contactId,
    connectionId: reservation.connectionId,
    direction: "outbound",
    body: data.body,
    providerMessageId: sent.providerMessageId,
    actorUid,
    occurredAt: now,
    createdAt: now,
    expiresAt,
  };
  try {
    await db.runTransaction(async (tx) => {
      const [liveOperationSnapshot, liveMessage, liveThreadSnapshot] =
        await Promise.all([
          tx.get(operationRef),
          tx.get(messageRef),
          tx.get(threadRef),
        ]);
      const liveOperation = readRecordIfAny(liveOperationSnapshot,
        validateOrganizerWhatsappReplyOperationDocument);
      if (!liveOperation || liveOperation.state !== "pending" ||
          liveOperation.bodyHash !== bodyHash) {
        throw new HttpsError(
          "aborted",
          "WhatsApp reply reservation changed before completion."
        );
      }
      if (liveMessage.exists) {
        throw new HttpsError(
          "aborted",
          "WhatsApp reply message changed before completion."
        );
      }
      const liveThread = readRecordIfAny(liveThreadSnapshot,
        validateOrganizerWhatsappThreadDocument);
      if (!liveThread || liveThread.organizerId !== data.organizerId) {
        throw new HttpsError("not-found", "WhatsApp thread not found.");
      }
      const isLatest = now.toMillis() >= liveThread.lastMessageAt.toMillis();
      tx.create(messageRef, message);
      tx.update(threadRef, {
        ...(isLatest ? {
          lastMessageBody: data.body,
          lastMessageDirection: "outbound",
          lastMessageAt: now,
        } : {}),
        messageCount: liveThread.messageCount + 1,
        updatedAt: deps.now(),
        expiresAt: laterTimestamp(liveThread.expiresAt, expiresAt),
      });
      tx.update(operationRef, {
        state: "completed",
        providerMessageId: sent.providerMessageId,
        updatedAt: deps.now(),
      });
    });
  } catch (error) {
    logHiddenCause("saving a sent WhatsApp reply", error);
    await markReplyOperationUnknown(db, operationRef, bodyHash, deps.now());
    throw new HttpsError(
      "unavailable",
      `WhatsApp accepted the reply, but ${BRAND.name} could not confirm its ` +
        "saved state. Refresh before sending another reply."
    );
  }
  return {
    organizerId: data.organizerId,
    threadId: data.threadId,
    messageId,
    providerMessageId: sent.providerMessageId,
    sentAtMillis: now.toMillis(),
    replayed: false,
  };
}

export function organizerWhatsappThreadId(
  organizerId: string,
  contactId: string
): string {
  return `owt_${sha256(`${organizerId}|${contactId}`).slice(0, 48)}`;
}

export function organizerWhatsappMessageId(
  organizerId: string,
  providerMessageId: string
): string {
  return `owm_${sha256(`${organizerId}|${providerMessageId}`).slice(0, 48)}`;
}

export function organizerWhatsappReplyOperationId(
  organizerId: string,
  threadId: string,
  idempotencyKey: string
): string {
  return `owro_${sha256(
    `${organizerId}|${threadId}|${idempotencyKey}`
  ).slice(0, 48)}`;
}

function assertMatchingReplyOperation(
  operation: OrganizerWhatsappReplyOperationDocument,
  expected: {
    organizerId: string;
    threadId: string;
    messageId: string;
    bodyHash: string;
    expectedLastInboundAtMillis: number;
  }
): void {
  if (operation.organizerId !== expected.organizerId ||
      operation.threadId !== expected.threadId ||
      operation.messageId !== expected.messageId ||
      operation.bodyHash !== expected.bodyHash ||
      operation.expectedLastInboundAtMillis !==
        expected.expectedLastInboundAtMillis) {
    throw new HttpsError("already-exists", "Reply key is already in use.");
  }
}

async function deletePendingReplyOperation(
  db: FirebaseFirestore.Firestore,
  operationRef: FirebaseFirestore.DocumentReference,
  bodyHash: string
): Promise<void> {
  await db.runTransaction(async (tx) => {
    const snapshot = await tx.get(operationRef);
    const operation = readRecordIfAny(snapshot,
      validateOrganizerWhatsappReplyOperationDocument);
    if (operation?.state === "pending" && operation.bodyHash === bodyHash) {
      tx.delete(operationRef);
    }
  });
}

async function markReplyOperationUnknown(
  db: FirebaseFirestore.Firestore,
  operationRef: FirebaseFirestore.DocumentReference,
  bodyHash: string,
  now: FirebaseFirestore.Timestamp
): Promise<void> {
  await db.runTransaction(async (tx) => {
    const snapshot = await tx.get(operationRef);
    const operation = readRecordIfAny(snapshot,
      validateOrganizerWhatsappReplyOperationDocument);
    if (operation?.state === "pending" && operation.bodyHash === bodyHash) {
      tx.update(operationRef, {state: "unknown", updatedAt: now});
    }
  });
}

export function isWhatsappServiceWindowOpen(
  lastInboundAtMillis: number,
  nowMillis: number
): boolean {
  return nowMillis >= lastInboundAtMillis &&
    nowMillis < lastInboundAtMillis + whatsappServiceWindowMillis;
}

function laterTimestamp(
  left: FirebaseFirestore.Timestamp | undefined,
  right: FirebaseFirestore.Timestamp
): FirebaseFirestore.Timestamp {
  return !left || right.toMillis() > left.toMillis() ? right : left;
}

async function loadRecipientEventId(
  db: FirebaseFirestore.Firestore,
  recipient: OrganizerCampaignRecipientDocument | undefined
): Promise<string | null> {
  if (!recipient) return null;
  const snapshot = await db.collection("organizerCampaigns")
    .doc(recipient.campaignId).get();
  const campaign = readRecordIfAny(snapshot,
    validateOrganizerCampaignDocument);
  return campaign?.organizerId === recipient.organizerId ?
    campaign.eventId : null;
}

function sha256(value: string): string {
  return createHash("sha256").update(value).digest("hex");
}

function normalizePayload(value: unknown): unknown {
  if (!value || typeof value !== "object" || Array.isArray(value)) return value;
  const result = {...value} as Record<string, unknown>;
  for (const key of ["organizerId", "threadId", "body", "cursor"]) {
    if (typeof result[key] === "string") result[key] = result[key].trim();
  }
  return result;
}

const callableLimits = {timeoutSeconds: 60, maxInstances: 20};

export const sendOrganizerWhatsappReply = callableAsWhatsappReader(
  [metaWhatsappAppSecret, organizerWhatsappAccessTokens],
  callableLimits,
  {
    name: "sendOrganizerWhatsappReply",
    policy: organizerManagers,
    input: validateSendOrganizerWhatsappReplyCallablePayload,
    handler: (request) => sendOrganizerWhatsappReplyHandler(request),
  },
);

/** The name a manager sees for a thread's contact. */
export function whatsappContactDisplayName(
  contact: OrganizerContactDocument | undefined,
  organizerId: string,
): string {
  return contact?.organizerId === organizerId ?
    contact.displayNameOverride ?? contact.displayName : "Customer";
}

/**
 * One retained thread as a manager sees it in the inbox list, without the
 * time-dependent service-window flag, as the hostWhatsappThreadViews read
 * model stores it.
 * @param {string} threadId The thread document id.
 * @param {OrganizerWhatsappThreadDocument} thread The thread document.
 * @param {OrganizerContactDocument|undefined} contact Its contact, if any.
 * @return {object} The summary fields.
 */
export function whatsappThreadSummary(
  threadId: string,
  thread: OrganizerWhatsappThreadDocument,
  contact: OrganizerContactDocument | undefined,
): Omit<HostWhatsappThreadViewDocument,
  "organizerId" | "expiresAtMillis" | "version"> {
  return {
    threadId,
    contactId: thread.contactId,
    linkedUid: verifiedWhatsappContactUid(contact, thread.organizerId),
    displayName: whatsappContactDisplayName(contact, thread.organizerId),
    eventIds: thread.eventIds,
    lastMessageBody: thread.lastMessageBody,
    lastMessageDirection: thread.lastMessageDirection,
    lastMessageAtMillis: thread.lastMessageAt.toMillis(),
    lastInboundAtMillis: thread.lastInboundAt.toMillis(),
    serviceWindowExpiresAtMillis: thread.serviceWindowExpiresAt.toMillis(),
  };
}

/** Identity is an explicit CRM assertion, never a name or phone heuristic. */
export function verifiedWhatsappContactUid(
  contact: OrganizerContactDocument | undefined,
  organizerId: string,
): string | null {
  return contact?.organizerId === organizerId &&
      contact.identityState === "verified" &&
      contact.identityConfidence === "verified" &&
      !contact.deletedAt && !contact.hiddenAt && !contact.mergedIntoContactId ?
    contact.linkedUid : null;
}
