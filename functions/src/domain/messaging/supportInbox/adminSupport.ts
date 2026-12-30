import {randomUUID} from "node:crypto";
import * as admin from "firebase-admin";
import {defineBoolean, defineString} from "firebase-functions/params";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {CATCH_ENDPOINT_STOPS} from "../catchMessaging/whatsappEndpointStops";
import {catchEndpointHash, catchStopId} from
  "../catchMessaging/whatsappReply";
import {supportReplyState, type SupportReplyState} from "./whatsappReplies";
import {
  pageRemainingMessageExpiry,
  readFirstMessagePage,
  writeMessagePageExpiry,
} from "./retention";
import {supportExpiresAtMillis} from "../../../platform/records/supportRetention";
import {requireAdminRole} from "../../../platform/access/adminAuth";
import {
  setAdminAuditLogInTransaction,
  writeAdminAuditLog,
} from "../../../platform/access/adminAudit";
import {checkRateLimit as defaultCheckRateLimit} from "../../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import type {SupportConversationDocument, SupportSavedReplyDocument} from "../../../platform/generated/firestoreAdminTypes";
import type {AdminListSupportConversationsCallablePayload} from
  "../../../platform/generated/adminListSupportConversationsCallablePayload";
import type {AdminListSupportConversationsCallableResponse} from
  "../../../platform/generated/adminListSupportConversationsCallableResponse";
import type {AdminGetSupportConversationCallablePayload} from
  "../../../platform/generated/adminGetSupportConversationCallablePayload";
import type {AdminGetSupportConversationCallableResponse} from
  "../../../platform/generated/adminGetSupportConversationCallableResponse";
import type {AdminUpdateSupportConversationCallablePayload} from
  "../../../platform/generated/adminUpdateSupportConversationCallablePayload";
import type {AdminUpdateSupportConversationCallableResponse} from
  "../../../platform/generated/adminUpdateSupportConversationCallableResponse";
import type {AdminRecordSupportMessageCallablePayload} from
  "../../../platform/generated/adminRecordSupportMessageCallablePayload";
import type {AdminRecordSupportMessageCallableResponse} from
  "../../../platform/generated/adminRecordSupportMessageCallableResponse";
import type {AdminListSupportSavedRepliesCallableResponse} from
  "../../../platform/generated/adminListSupportSavedRepliesCallableResponse";
import type {AdminUpsertSupportSavedReplyCallablePayload} from
  "../../../platform/generated/adminUpsertSupportSavedReplyCallablePayload";
import type {AdminUpsertSupportSavedReplyCallableResponse} from
  "../../../platform/generated/adminUpsertSupportSavedReplyCallableResponse";
import {validateAdminListSupportConversationsCallablePayload} from
  "../../../platform/generated/validators/adminListSupportConversationsInput";
import {validateAdminGetSupportConversationCallablePayload} from
  "../../../platform/generated/validators/adminGetSupportConversationInput";
import {validateAdminUpdateSupportConversationCallablePayload} from
  "../../../platform/generated/validators/adminUpdateSupportConversationInput";
import {validateAdminRecordSupportMessageCallablePayload} from
  "../../../platform/generated/validators/adminRecordSupportMessageInput";
import {validateAdminListSupportSavedRepliesCallablePayload} from
  "../../../platform/generated/validators/adminListSupportSavedRepliesInput";
import {validateAdminUpsertSupportSavedReplyCallablePayload} from
  "../../../platform/generated/validators/adminUpsertSupportSavedReplyInput";
import {
  SUPPORT_CONVERSATIONS,
  SUPPORT_ROLES,
  SUPPORT_SAVED_REPLIES,
  SupportInboxDeps,
  defaultSupportInboxDeps,
  recordSupportMessage,
} from "./conversations";
import {adminRoles} from "../../../platform/callables/policies";
import {callable} from "../../../platform/callables/callable";
import {readRecord, readRecordIfAny, readRecords} from
  "../../../platform/records/checkedReads";
import {validateSupportSavedReplyDocument} from
  "../../../platform/generated/validators/supportSavedReplyDocument";
import {validateSupportConversationDocument} from
  "../../../platform/generated/validators/supportConversationDocument";
import {validateSupportConversationMessageDocument} from
  "../../../platform/generated/validators/supportConversationMessageDocument";

export {SUPPORT_ROLES} from "./conversations";

type Conversation = SupportConversationDocument;

export interface AdminSupportDeps extends SupportInboxDeps {
  serverTimestamp: () => FirebaseFirestore.FieldValue;
  checkRateLimit?: typeof defaultCheckRateLimit;
  /**
   * Whether staff can send WhatsApp replies from Catch's number, and the
   * number's ids for the STOP lookup. Absent: replies are recorded only.
   */
  whatsappReplies?: () => {enabled: boolean; wabaId: string;
    phoneNumberId: string};
}

// The switch and account ids adminSendCatchWhatsappReply uses.
const repliesEnabled = defineBoolean("CATCH_WHATSAPP_REPLIES_ENABLED",
  {default: false});
const catchWabaId = defineString("CATCH_WHATSAPP_WABA_ID", {default: ""});
const catchPhoneNumberId = defineString("CATCH_WHATSAPP_PHONE_NUMBER_ID",
  {default: ""});

const defaultDeps: AdminSupportDeps = {
  ...defaultSupportInboxDeps,
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
  checkRateLimit: defaultCheckRateLimit,
  whatsappReplies: () => ({enabled: repliesEnabled.value(),
    wabaId: catchWabaId.value().trim(),
    phoneNumberId: catchPhoneNumberId.value().trim()}),
};

/**
 * How staff can reply to this conversation now: send from Catch's number
 * inside the window, or record a reply sent another way.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {Conversation} conversation The conversation.
 * @param {AdminSupportDeps} deps Dependencies.
 * @return {Promise<SupportReplyState>} Reply state.
 */
async function replyStateFor(db: FirebaseFirestore.Firestore,
  conversation: Conversation, deps: AdminSupportDeps):
  Promise<SupportReplyState> {
  const config = deps.whatsappReplies?.();
  const sendingOn = Boolean(config?.enabled &&
    /^[0-9]{1,32}$/u.test(config.wabaId) &&
    /^[0-9]{1,32}$/u.test(config.phoneNumberId));
  const stopped = sendingOn && conversation.channel === "whatsapp" ?
    (await db.collection(CATCH_ENDPOINT_STOPS).doc(catchStopId(config!,
      catchEndpointHash(conversation.contactAddress))).get()).exists :
    false;
  return supportReplyState(conversation, {sendingOn, stopped,
    nowMillis: deps.now().toMillis()});
}

function millis(value: FirebaseFirestore.Timestamp | null | undefined):
  number | null {
  return value ? value.toMillis() : null;
}

function summary(conversation: Conversation) {
  return {
    conversationId: conversation.conversationId,
    channel: conversation.channel,
    contactLabel: conversation.contactLabel,
    displayName: conversation.displayName,
    audience: conversation.audience,
    subject: conversation.subject,
    status: conversation.status,
    ownerUid: conversation.ownerUid,
    waitingSinceMillis: millis(conversation.waitingSince),
    lastMessageAtMillis: millis(conversation.lastMessageAt) ?? 0,
    lastMessagePreview: conversation.lastMessagePreview,
    linkCount: conversation.links.length,
  };
}

/**
 * Lists the Support inbox. Open conversations show the longest waiting
 * first; the others most recent first.
 * @param {CallableRequest<unknown>} request Callable request.
 * @param {AdminSupportDeps} deps Dependencies.
 * @return {Promise<AdminListSupportConversationsCallableResponse>} Items.
 */
export async function adminListSupportConversationsHandler(
  request: CallableRequest<unknown>,
  deps: AdminSupportDeps = defaultDeps
): Promise<AdminListSupportConversationsCallableResponse> {
  const context = requireAdminRole(request, SUPPORT_ROLES);
  const payload = validateCallableWithAjv<
    AdminListSupportConversationsCallablePayload>(request,
      validateAdminListSupportConversationsCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, context.uid, "adminListSupportConversations",
    {maxRequests: 60, windowMs: 60_000});
  const collection = db.collection(SUPPORT_CONVERSATIONS);
  const [open, waiting, closed] = await Promise.all([
    collection.where("status", "==", "open").limit(500).get(),
    collection.where("status", "==", "waitingOnThem").limit(500).get(),
    payload.view === "closed" ?
      collection.where("status", "==", "closed").limit(500).get() :
      Promise.resolve(null),
  ]);
  const openItems = readRecords(open.docs,
    validateSupportConversationDocument).map(({data}) => data);
  const waitingItems = readRecords(waiting.docs,
    validateSupportConversationDocument).map(({data}) => data);
  const mine = openItems.filter((item) => item.ownerUid === context.uid);
  let items: Conversation[];
  if (payload.view === "open") items = openItems;
  else if (payload.view === "mine") items = mine;
  else if (payload.view === "waitingOnThem") items = waitingItems;
  else {
    items = readRecords((closed?.docs ?? []),
      validateSupportConversationDocument).map(({data}) => data);
  }
  if (payload.audience) {
    items = items.filter((item) => item.audience === payload.audience);
  }
  const waitingFirst = payload.view === "open" || payload.view === "mine";
  items.sort((a, b) => waitingFirst ?
    (millis(a.waitingSince) ?? Number.MAX_SAFE_INTEGER) -
      (millis(b.waitingSince) ?? Number.MAX_SAFE_INTEGER) :
    (millis(b.lastMessageAt) ?? 0) - (millis(a.lastMessageAt) ?? 0));
  return {
    items: items.slice(0, payload.limit).map(summary),
    counts: {
      open: openItems.length,
      mine: mine.length,
      waitingOnThem: waitingItems.length,
    },
  };
}

/**
 * Opens one conversation; the full address makes it an audited read.
 * @param {CallableRequest<unknown>} request Callable request.
 * @param {AdminSupportDeps} deps Dependencies.
 * @return {Promise<AdminGetSupportConversationCallableResponse>} Detail.
 */
export async function adminGetSupportConversationHandler(
  request: CallableRequest<unknown>,
  deps: AdminSupportDeps = defaultDeps
): Promise<AdminGetSupportConversationCallableResponse> {
  const context = requireAdminRole(request, SUPPORT_ROLES);
  const payload = validateCallableWithAjv<
    AdminGetSupportConversationCallablePayload>(request,
      validateAdminGetSupportConversationCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, context.uid, "adminGetSupportConversation",
    {maxRequests: 60, windowMs: 60_000});
  const snap = await db.collection(SUPPORT_CONVERSATIONS)
    .doc(payload.conversationId).get();
  if (!snap.exists) {
    throw new HttpsError("not-found", "Conversation not found.");
  }
  const conversation = readRecord(snap, validateSupportConversationDocument);
  const messages = readRecords((await db.collection(
    `${SUPPORT_CONVERSATIONS}/${payload.conversationId}/messages`)
    .orderBy("at", "desc").limit(200).get())
    .docs,
  validateSupportConversationMessageDocument).map(({data}) => data).reverse();
  const reply = await replyStateFor(db, conversation, deps);
  await writeAdminAuditLog(db, context, {
    action: "adminGetSupportConversation",
    targetPath: `${SUPPORT_CONVERSATIONS}/${payload.conversationId}`,
    request,
    serverTimestamp: deps.serverTimestamp,
  });
  return {
    conversation: {
      ...summary(conversation),
      contactAddress: conversation.contactAddress,
      uid: conversation.uid,
      organizerId: conversation.organizerId,
      links: conversation.links,
      reply,
    },
    messages: messages.map((message) => ({
      messageId: message.messageId,
      direction: message.direction,
      text: message.text,
      authorUid: message.authorUid,
      atMillis: millis(message.at) ?? 0,
      deliveryState: message.deliveryState,
      ...(message.deliveryErrorCode !== undefined ?
        {deliveryErrorCode: message.deliveryErrorCode} : {}),
    })),
  };
}

/**
 * Sets owner, status and links.
 * @param {CallableRequest<unknown>} request Callable request.
 * @param {AdminSupportDeps} deps Dependencies.
 * @return {Promise<AdminUpdateSupportConversationCallableResponse>} Result.
 */
export async function adminUpdateSupportConversationHandler(
  request: CallableRequest<unknown>,
  deps: AdminSupportDeps = defaultDeps
): Promise<AdminUpdateSupportConversationCallableResponse> {
  const context = requireAdminRole(request, SUPPORT_ROLES);
  const payload = validateCallableWithAjv<
    AdminUpdateSupportConversationCallablePayload>(request,
      validateAdminUpdateSupportConversationCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, context.uid,
    "adminUpdateSupportConversation", {maxRequests: 30, windowMs: 60_000});
  const paths = payload.links.map((link) => link.path);
  if (new Set(paths).size !== paths.length) {
    throw new HttpsError("invalid-argument", "Each link appears once.");
  }
  const ref = db.collection(SUPPORT_CONVERSATIONS).doc(payload.conversationId);
  // Closing stamps the conversation and its messages with their TTL expiry;
  // reopening clears it. The first page goes with the status change.
  let expiry: {page: FirebaseFirestore.QueryDocumentSnapshot[];
    expiresAt: FirebaseFirestore.Timestamp | null} | null = null;
  await db.runTransaction(async (tx) => {
    expiry = null;
    const [snap, ...linked] = await Promise.all([
      tx.get(ref),
      ...paths.map((path) => tx.get(db.doc(path))),
    ]);
    if (!snap.exists) {
      throw new HttpsError("not-found", "Conversation not found.");
    }
    const missing = linked.findIndex((doc) => !doc.exists);
    if (missing >= 0) {
      throw new HttpsError("not-found",
        `Linked record not found: ${paths[missing]}.`);
    }
    const before = readRecord(snap, validateSupportConversationDocument);
    const closing = payload.status === "closed" && before.status !== "closed";
    const reopening = payload.status !== "closed" &&
      before.status === "closed";
    const page = closing || reopening ?
      await readFirstMessagePage(tx, db, payload.conversationId) : null;
    const now = deps.now();
    const expiresAt = closing ? admin.firestore.Timestamp.fromMillis(
      supportExpiresAtMillis(now.toMillis())) : null;
    tx.update(ref, {
      ownerUid: payload.ownerUid,
      status: payload.status,
      links: payload.links,
      ...(payload.status === "closed" ? {waitingSince: null} : {}),
      ...(page ? {expiresAt} : {}),
      updatedAt: now,
    });
    if (page) {
      writeMessagePageExpiry(tx, page, expiresAt);
      expiry = {page, expiresAt};
    }
    setAdminAuditLogInTransaction(tx, db, context, {
      action: "adminUpdateSupportConversation",
      targetPath: ref.path,
      request,
      before: {status: before.status, ownerUid: before.ownerUid,
        links: before.links.length},
      after: {status: payload.status, ownerUid: payload.ownerUid,
        links: payload.links.length},
      serverTimestamp: deps.serverTimestamp,
    });
  });
  const written = expiry as {page: FirebaseFirestore.QueryDocumentSnapshot[];
    expiresAt: FirebaseFirestore.Timestamp | null} | null;
  if (written) {
    await pageRemainingMessageExpiry(db, payload.conversationId,
      written.page, written.expiresAt);
  }
  return {
    conversationId: payload.conversationId,
    status: payload.status,
    ownerUid: payload.ownerUid,
    linkCount: payload.links.length,
  };
}

/**
 * Records a reply, a logged email or a note.
 * @param {CallableRequest<unknown>} request Callable request.
 * @param {AdminSupportDeps} deps Dependencies.
 * @return {Promise<AdminRecordSupportMessageCallableResponse>} Ids.
 */
export async function adminRecordSupportMessageHandler(
  request: CallableRequest<unknown>,
  deps: AdminSupportDeps = defaultDeps
): Promise<AdminRecordSupportMessageCallableResponse> {
  const context = requireAdminRole(request, SUPPORT_ROLES);
  const payload = validateCallableWithAjv<
    AdminRecordSupportMessageCallablePayload>(request,
      validateAdminRecordSupportMessageCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, context.uid, "adminRecordSupportMessage",
    {maxRequests: 30, windowMs: 60_000});
  let contactAddress = payload.contactAddress;
  if (payload.conversationId) {
    const snap = await db.collection(SUPPORT_CONVERSATIONS)
      .doc(payload.conversationId).get();
    const conversation = readRecordIfAny(snap,
      validateSupportConversationDocument);
    if (!conversation || conversation.channel !== payload.channel) {
      throw new HttpsError("not-found", "Conversation not found.");
    }
    contactAddress = conversation.contactAddress;
  } else if (payload.channel !== "email" || payload.direction !== "inbound") {
    throw new HttpsError("invalid-argument",
      "Only a logged email can start a conversation.");
  }
  if (!contactAddress ||
      (payload.channel === "email" && !/^[^@\s]+@[^@\s]+\.[^@\s]+$/u
        .test(contactAddress.trim()))) {
    throw new HttpsError("invalid-argument", "A contact address is needed.");
  }
  if (payload.savedReplyId) {
    const reply = await db.collection(SUPPORT_SAVED_REPLIES)
      .doc(payload.savedReplyId).get();
    if (!reply.exists) {
      throw new HttpsError("not-found", "Saved reply not found.");
    }
  }
  const result = await recordSupportMessage(deps, {
    channel: payload.channel,
    contactAddress,
    displayName: payload.displayName,
    direction: payload.direction,
    text: payload.text,
    authorUid: context.uid,
    sourceEventId: null,
    savedReplyId: payload.savedReplyId,
    deliveryState: payload.direction === "inbound" ? "received" : "recorded",
  });
  await writeAdminAuditLog(db, context, {
    action: "adminRecordSupportMessage",
    targetPath: `${SUPPORT_CONVERSATIONS}/${result.conversationId}`,
    request,
    after: {direction: payload.direction, messageId: result.messageId},
    serverTimestamp: deps.serverTimestamp,
  });
  return {conversationId: result.conversationId, messageId: result.messageId};
}

/**
 * Lists saved replies.
 * @param {CallableRequest<unknown>} request Callable request.
 * @param {AdminSupportDeps} deps Dependencies.
 * @return {Promise<AdminListSupportSavedRepliesCallableResponse>} Items.
 */
export async function adminListSupportSavedRepliesHandler(
  request: CallableRequest<unknown>,
  deps: AdminSupportDeps = defaultDeps
): Promise<AdminListSupportSavedRepliesCallableResponse> {
  requireAdminRole(request, SUPPORT_ROLES);
  validateCallableWithAjv(request,
    validateAdminListSupportSavedRepliesCallablePayload,
    (data) => data ?? {});
  const snap = await deps.firestore().collection(SUPPORT_SAVED_REPLIES)
    .limit(200).get();
  return {
    items: readRecords(snap.docs,
      validateSupportSavedReplyDocument).map(({data: record}) => record)
      .sort((a, b) => a.title.localeCompare(b.title))
      .map((reply) => ({
        replyId: reply.replyId,
        title: reply.title,
        body: reply.body,
        active: reply.active,
        updatedAtMillis: millis(reply.updatedAt) ?? 0,
      })),
  };
}

/**
 * Adds or edits a saved reply.
 * @param {CallableRequest<unknown>} request Callable request.
 * @param {AdminSupportDeps} deps Dependencies.
 * @return {Promise<AdminUpsertSupportSavedReplyCallableResponse>} Id.
 */
export async function adminUpsertSupportSavedReplyHandler(
  request: CallableRequest<unknown>,
  deps: AdminSupportDeps = defaultDeps
): Promise<AdminUpsertSupportSavedReplyCallableResponse> {
  const context = requireAdminRole(request, SUPPORT_ROLES);
  const payload = validateCallableWithAjv<
    AdminUpsertSupportSavedReplyCallablePayload>(request,
      validateAdminUpsertSupportSavedReplyCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, context.uid, "adminUpsertSupportSavedReply",
    {maxRequests: 30, windowMs: 60_000});
  const replyId = payload.replyId ?? randomUUID().replace(/-/gu, "");
  const ref = db.collection(SUPPORT_SAVED_REPLIES).doc(replyId);
  await db.runTransaction(async (tx) => {
    const existing = await tx.get(ref);
    if (payload.replyId && !existing.exists) {
      throw new HttpsError("not-found", "Saved reply not found.");
    }
    tx.set(ref, {
      schemaVersion: 1,
      replyId,
      title: payload.title.trim(),
      body: payload.body.trim(),
      active: payload.active,
      updatedAt: deps.now(),
      updatedByUid: context.uid,
    } satisfies SupportSavedReplyDocument);
    setAdminAuditLogInTransaction(tx, db, context, {
      action: "adminUpsertSupportSavedReply",
      targetPath: ref.path,
      request,
      after: {title: payload.title.trim(), active: payload.active},
      serverTimestamp: deps.serverTimestamp,
    });
  });
  return {replyId};
}

export const adminListSupportConversations = callable({
  name: "adminListSupportConversations",
  policy: adminRoles(SUPPORT_ROLES),
  input: validateAdminListSupportConversationsCallablePayload,
  handler: (request) => adminListSupportConversationsHandler(request),
});
export const adminGetSupportConversation = callable({
  name: "adminGetSupportConversation",
  policy: adminRoles(SUPPORT_ROLES),
  input: validateAdminGetSupportConversationCallablePayload,
  handler: (request) => adminGetSupportConversationHandler(request),
});
export const adminUpdateSupportConversation = callable({
  name: "adminUpdateSupportConversation",
  policy: adminRoles(SUPPORT_ROLES),
  input: validateAdminUpdateSupportConversationCallablePayload,
  handler: (request) => adminUpdateSupportConversationHandler(request),
});
export const adminRecordSupportMessage = callable({
  name: "adminRecordSupportMessage",
  policy: adminRoles(SUPPORT_ROLES),
  input: validateAdminRecordSupportMessageCallablePayload,
  handler: (request) => adminRecordSupportMessageHandler(request),
});
export const adminListSupportSavedReplies = callable({
  name: "adminListSupportSavedReplies",
  policy: adminRoles(SUPPORT_ROLES),
  input: validateAdminListSupportSavedRepliesCallablePayload,
  handler: (request) => adminListSupportSavedRepliesHandler(request),
});
export const adminUpsertSupportSavedReply = callable({
  name: "adminUpsertSupportSavedReply",
  policy: adminRoles(SUPPORT_ROLES),
  input: validateAdminUpsertSupportSavedReplyCallablePayload,
  handler: (request) => adminUpsertSupportSavedReplyHandler(request),
});
