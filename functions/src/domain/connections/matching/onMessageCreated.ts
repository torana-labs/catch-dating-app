import * as admin from "firebase-admin";
import * as logger from "firebase-functions/logger";
import type {
  ChatMessageDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {notificationProfileAvatar} from
  "../../../platform/push/notifications";
import type {PushAppRole} from
  "../../../platform/push/consumerPushToken";
import {sendMessage, type SendToDevice} from
  "../../../platform/messaging/sendMessage";
import {
  classifyCommandReceipt,
  commandReceiptRef,
  writeCommandReceipt,
} from "../../../platform/records/commandReceipts";
import {organizerManagerUserIds} from "../../../platform/access/organizerHosts";
import {moderateText} from "../../safety/moderation/textFilter";
import {BRAND} from "../../../platform/generated/brand";
import {readRecord, readRecordIfAny} from
  "../../../platform/records/checkedReads";
import {validateChatMessageDocument} from
  "../../../platform/generated/validators/chatMessageDocument";
import {validateHostProfileDocument} from
  "../../../platform/generated/validators/hostProfileDocument";
import {validateMatchDocument} from
  "../../../platform/generated/validators/matchDocument";
import {validateOrganizerDocument} from
  "../../../platform/generated/validators/organizerDocument";
import {validatePublicProfileDocument} from
  "../../../platform/generated/validators/publicProfileDocument";

export interface MessageCreatedEvent {
  id?: string;
  params: {
    matchId: string;
    messageId: string;
  };
  data?: {
    data(): FirebaseFirestore.DocumentData | undefined;
  };
}

export interface MessageCreatedDeps {
  firestore: () => FirebaseFirestore.Firestore;
  serverTimestamp: () => FirebaseFirestore.FieldValue;
  sendNotification?: SendToDevice;
  /** Reports the message to insights, which owns the signal facts. */
  recordChatSignal: (db: FirebaseFirestore.Firestore, message: {
    matchId: string;
    messageId: string;
    message: ChatMessageDocument;
    recipientId: string;
    isFirstMessage: boolean;
  }) => Promise<void>;
  /** Rebuilds an event's scorecard, which insights owns. */
  refreshScorecard: (eventId: string) => Promise<unknown>;
}

export const messageCreatedPlatformDeps:
Omit<MessageCreatedDeps, "recordChatSignal" | "refreshScorecard"> = {
  firestore: () => admin.firestore(),
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
};

type TimestampLike = {seconds: number; nanoseconds: number};

function isTimestampLike(value: unknown): value is TimestampLike {
  return typeof value === "object" && value !== null &&
    typeof (value as TimestampLike).seconds === "number" &&
    typeof (value as TimestampLike).nanoseconds === "number";
}

/**
 * Whether a message was sent before the match's current last message, so a
 * late or out-of-order delivery must not replace the newer preview. A
 * message or match without a stored time is never older.
 * @param {unknown} sentAt The message's sentAt.
 * @param {unknown} lastMessageAt The match's lastMessageAt.
 * @return {boolean} True when the match already shows a newer message.
 */
export function sentBeforeLastMessage(sentAt: unknown,
  lastMessageAt: unknown): boolean {
  if (!isTimestampLike(sentAt) || !isTimestampLike(lastMessageAt)) {
    return false;
  }
  return sentAt.seconds < lastMessageAt.seconds ||
    (sentAt.seconds === lastMessageAt.seconds &&
      sentAt.nanoseconds < lastMessageAt.nanoseconds);
}

/**
 * Applies server-owned match metadata for a newly created chat message. The
 * message is re-read in the transaction (it may since be redacted or
 * deleted), and its preview replaces the match's only when no newer message
 * is already shown, so deliveries in any order end at the latest message.
 * The receipt keeps a retried event to one write and one push.
 * @param {MessageCreatedEvent} event Firestore message-created event.
 * @param {MessageCreatedDeps} deps Injectable dependencies for tests.
 */
export async function onMessageCreatedHandler(
  event: MessageCreatedEvent,
  deps: MessageCreatedDeps
): Promise<void> {
  const {matchId, messageId} = event.params;
  if (!event.data?.data()) return;

  const db = deps.firestore();
  const eventId = event.id ?? `${matchId}_${messageId}`;
  const matchRef = db.collection("matches").doc(matchId);
  const messageRef = matchRef.collection("messages").doc(messageId);
  const receiptRef = commandReceiptRef(db, "onMessageCreated", eventId);
  // The stored message, as last read inside the transaction.
  let message = readRecord(event.data,
    validateChatMessageDocument);
  let displayMessage = message;

  let recipientId: string | null = null;
  let shouldNotify = false;
  let isFirstMessage = false;
  let notificationTitle = "New message";
  let notificationBody = buildMessageBody(displayMessage);
  let scorecardEventIds: string[] = [];
  let isDatingConversation = false;
  const pushContext: {role: PushAppRole; allowed: boolean} = {
    role: "consumer", allowed: true,
  };
  let actorAvatarUrl: string | undefined;

  await db.runTransaction(async (tx) => {
    // Firestore may retry this callback. Only its final attempt may dispatch.
    shouldNotify = false;
    pushContext.role = "consumer";
    pushContext.allowed = true;
    const [receiptSnap, matchDoc, messageDoc] = await Promise.all([
      tx.get(receiptRef),
      tx.get(matchRef),
      tx.get(messageRef),
    ]);

    const nowMillis = Date.now();
    const receipt = classifyCommandReceipt(receiptSnap, {
      command: "onMessageCreated", nowMillis,
    });
    // A message deleted before this ran is neither previewed nor pushed.
    if (receipt.kind !== "none" || !matchDoc.exists || !messageDoc.exists) {
      return;
    }
    message = readRecord(messageDoc,
      validateChatMessageDocument);
    // Never surface blocked content through the push or the denormalized
    // lastMessagePreview. moderateChatMessage redacts the stored message on
    // a separate (racing) trigger, so the push/preview redact independently.
    displayMessage =
      message.text && moderateText(message.text).action === "block" ?
        {...message, text: "[message removed for review]"} :
        message;
    const senderProfileDoc = await tx.get(
      db.collection("publicProfiles").doc(message.senderId));

    const match = readRecord(matchDoc,
      validateMatchDocument);
    if (match.status === "blocked" || match.status === "closed" ||
        ![match.user1Id, match.user2Id].includes(message.senderId)) {
      logger.info("Skipping notification for blocked match", {matchId});
      return;
    }
    isDatingConversation =
      match.conversationType == null || match.conversationType === "match";
    scorecardEventIds = isDatingConversation && Array.isArray(match.eventIds) ?
      match.eventIds : [];
    recipientId =
      match.user1Id === message.senderId ? match.user2Id : match.user1Id;
    const deletedRecipient = await tx.get(
      db.collection("deletedUsers").doc(recipientId)
    );
    if (deletedRecipient.exists) return;
    isFirstMessage = match.lastMessageAt == null;
    const senderProfile = readRecordIfAny(senderProfileDoc,
      validatePublicProfileDocument);
    let senderName = senderProfile?.name ?? "New message";
    actorAvatarUrl = notificationProfileAvatar(senderProfile);
    if (match.conversationType === "organizerHostInquiry") {
      const organizerId = match.organizerId;
      // Never guess Host identity from lexically sorted participant ids.
      const organizerSnap = organizerId ? await tx.get(
        db.collection("organizers").doc(organizerId)
      ) : undefined;
      const managers = organizerSnap?.exists ? organizerManagerUserIds(
        readRecord(organizerSnap,
          validateOrganizerDocument)
      ) : [];
      if (managers.includes(recipientId)) pushContext.role = "host";
      else if (!managers.includes(message.senderId)) {
        pushContext.allowed = false;
      }
      // Missing/stale organizer membership suppresses delivery, not the
      // independent server-owned preview/unread update for a stored message.
      if (managers.includes(message.senderId)) {
        const hostSnap = await tx.get(
          db.collection("hostProfiles").doc(message.senderId)
        );
        const host = readRecordIfAny(hostSnap,
          validateHostProfileDocument);
        // Professional replies must not expose the sender's guest identity.
        senderName = host?.displayName ?? BRAND.stores.hostAppName;
        actorAvatarUrl = host?.avatarUrl ?? undefined;
      }
    }
    notificationTitle = senderName;
    notificationBody = buildMessageBody(displayMessage);
    const messageSentAt = message.sentAt ?? deps.serverTimestamp();

    // Keep match-list metadata server-owned. The client writes only the
    // message. The receipt makes this increment idempotent across retries.
    // A message older than the one the match shows is still pushed, but
    // leaves the newer preview and unread flags alone.
    if (!sentBeforeLastMessage(message.sentAt, match.lastMessageAt)) {
      tx.update(matchRef, {
        lastMessageAt: messageSentAt,
        lastMessagePreview: buildMessagePreview(displayMessage),
        lastMessageSenderId: message.senderId,
        [`unreadCounts.${message.senderId}`]: 0,
        [`unreadCounts.${recipientId}`]: 1,
      });
    }

    writeCommandReceipt(tx, receiptRef, {
      command: "onMessageCreated", retention: "trigger", nowMillis,
    });

    shouldNotify = pushContext.allowed;
  });

  await refreshScorecardsForEvents(scorecardEventIds, deps);

  if (!shouldNotify || !recipientId) {
    return;
  }

  if (isDatingConversation) {
    await deps.recordChatSignal(db, {
      matchId,
      messageId,
      message,
      recipientId,
      isFirstMessage,
    });
  }

  await sendMessage(db, {
    type: "chatMessage",
    uid: recipientId,
    app: pushContext.role,
    content: {
      title: notificationTitle,
      body: notificationBody,
      type: "message",
      matchId,
      messageId,
      notificationId: `message_${matchId}_${messageId}`,
      recipientUid: recipientId,
      appRole: pushContext.role,
      actorName: notificationTitle,
      actorAvatarUrl,
    },
  }, deps.sendNotification);
}

/**
 * Refreshes host scorecards touched by a chat message.
 * @param {string[]} eventIds Event ids attached to the match.
 * @param {MessageCreatedDeps} deps Injectable dependencies.
 */
async function refreshScorecardsForEvents(
  eventIds: string[],
  deps: MessageCreatedDeps
): Promise<void> {
  await Promise.all(eventIds.map((eventId) => deps.refreshScorecard(eventId)));
}

/**
 * Builds the match-list preview for the latest chat message.
 *
 * @param {ChatMessageDocument} message Chat message document data.
 * @return {string} Preview text for the match list.
 */
function buildMessagePreview(message: ChatMessageDocument): string {
  if (message.imageUrl) {
    return "Image";
  }

  const text = message.text.trim();
  return text.length > 80 ? text.slice(0, 80) + "…" : text;
}

/**
 * Builds the user-facing body for message push and activity notifications.
 * @param {ChatMessageDocument} message Chat message document data.
 * @return {string} Notification body text.
 */
function buildMessageBody(message: ChatMessageDocument): string {
  if (message.imageUrl) return "Sent a photo";

  const text = message.text.trim();
  return text.length > 100 ? text.slice(0, 100) + "…" : text;
}
