import * as admin from "firebase-admin";
import {onDocumentCreated} from "firebase-functions/v2/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import {logger} from "firebase-functions";
import {requireDoc} from "../../../platform/callables/validation";
import {activityNotificationId, activityNotificationRef,
  allowsPushPreference, sendFcmNotification,
  setActivityNotificationInTransaction, type FcmParams} from
  "../../../platform/push/notifications";
import {conversationPushTokens} from "../../../platform/push/conversationPushTargets";
import {hasBlockingRelationshipInTransaction} from "../../safety/blocking";
import type {EventChatMessageDocument as Message} from
  "../../../platform/generated/firestoreAdminTypes";
import {requireEventChatMember} from "./eventChatAccess";

/** Ordinary messages alert a person at most once an hour in each room. */
export const eventChatQuietMillis = 60 * 60 * 1000;
/** A message whose delivery was held up this long is no longer news. */
const staleMillis = 15 * 60 * 1000;
/** The most people one message can alert, and how many at a time. */
const memberLimit = 1000;
const batchSize = 20;

type AlertKind = "announcement" | "reply" | "message";

const bodies: Record<AlertKind, string> = {
  announcement: "New announcement from the organizer.",
  reply: "Someone replied to your message.",
  message: "New messages in the event chat.",
};

export interface EventChatAlertDeps {
  db: () => FirebaseFirestore.Firestore;
  nowMillis: () => number;
  send: (params: FcmParams) => Promise<void>;
}
const defaults: EventChatAlertDeps = {db: () => admin.firestore(),
  nowMillis: () => Date.now(), send: sendFcmNotification};

/**
 * Tells the people in an event's room about a new message. An announcement
 * reaches everyone and a reply reaches the person it answers; anything else
 * alerts each person at most once an hour, so a busy room stays bearable. No
 * alert carries what was written or by whom.
 *
 * Each alert is recorded with the check that allows it, so a retried event
 * never alerts twice. A phone that cannot be reached is skipped.
 */
export async function alertEventChatMembers(messageId: string,
  deps: EventChatAlertDeps = defaults): Promise<number> {
  const db = deps.db();
  const snap = await db.collection("eventChatMessages").doc(messageId).get();
  if (!snap.exists) return 0;
  const message = requireDoc<Message>(snap, "EventChatMessageDocument");
  if (message.status !== "visible" || !message.uid ||
      deps.nowMillis() - message.createdAt.toMillis() > staleMillis) return 0;
  const [members, parent] = await Promise.all([
    db.collection("eventChatMemberships")
      .where("eventId", "==", message.eventId)
      .where("status", "==", "joined").limit(memberLimit).get(),
    message.replyToMessageId === null ? null :
      db.collection("eventChatMessages").doc(message.replyToMessageId).get(),
  ]);
  if (members.size === memberLimit) {
    logger.warn("Event chat alerts reached their member limit.",
      {eventId: message.eventId, memberLimit});
  }
  const answered = parent?.data()?.uid;
  const people = members.docs.map((row) => row.data())
    .filter((member) => member.uid !== message.uid &&
      member.notificationsMuted !== true)
    .map((member) => ({uid: member.uid as string,
      kind: alertKind(message, member.uid === answered)}));
  let alerted = 0;
  for (let start = 0; start < people.length; start += batchSize) {
    const batch = people.slice(start, start + batchSize);
    const receipts = await db.getAll(...batch.map(({uid, kind}) =>
      activityNotificationRef(db, uid, receiptId(message, messageId, kind))));
    const due = batch.filter(({kind}, index) =>
      isDue(receipts[index], kind, deps.nowMillis()));
    const results = await Promise.allSettled(due.map(({uid, kind}) =>
      alertMember({db, message, messageId, uid, kind, deps})));
    for (const result of results) {
      if (result.status === "rejected") throw result.reason;
      if (result.value) alerted++;
    }
  }
  return alerted;
}

function alertKind(message: Message, answersThem: boolean): AlertKind {
  if (message.kind === "announcement") return "announcement";
  return answersThem ? "reply" : "message";
}

/** Ordinary messages share one record per room; the others have their own. */
function receiptId(message: Message, messageId: string,
  kind: AlertKind): string {
  return activityNotificationId("message", kind === "message" ?
    `eventChatRoom_${message.eventId}` : `eventChat_${messageId}`);
}

function isDue(receipt: FirebaseFirestore.DocumentSnapshot, kind: AlertKind,
  nowMillis: number): boolean {
  if (!receipt.exists) return true;
  if (kind !== "message") return false;
  const last = receipt.data()?.createdAt;
  return typeof last?.toMillis === "function" &&
    nowMillis - last.toMillis() >= eventChatQuietMillis;
}

/** Rechecks everything that may have changed since the message was sent. */
async function alertMember({db, message, messageId, uid, kind, deps}: {
  db: FirebaseFirestore.Firestore; message: Message; messageId: string;
  uid: string; kind: AlertKind; deps: EventChatAlertDeps;
}): Promise<boolean> {
  const notificationId = receiptId(message, messageId, kind);
  const pushes = await db.runTransaction(async (tx) => {
    const recipient = await roomMember(db, tx, message.eventId, uid);
    const sender = await roomMember(db, tx, message.eventId, message.uid!);
    if (!recipient || !sender || recipient.member?.notificationsMuted ||
        recipient.view.organizerId !== message.organizerId ||
        sender.view.organizerId !== message.organizerId ||
        await hasBlockingRelationshipInTransaction(tx, db, uid,
          [message.uid!])) return [];
    const [current, receipt, installations] = await Promise.all([
      tx.get(db.collection("eventChatMessages").doc(messageId)),
      tx.get(activityNotificationRef(db, uid, notificationId)),
      tx.get(db.collection("users").doc(uid).collection("pushInstallations")
        .limit(20)),
    ]);
    if (current.data()?.status !== "visible" ||
        !isDue(receipt, kind, deps.nowMillis())) return [];
    const role = recipient.view.canManage ? "host" : "consumer";
    // A host can post with no profile of their own yet, and hears by default.
    if (role === "host" ? recipient.user?.prefsMessages === false :
      !allowsPushPreference(recipient.user ?? undefined, "messages")) return [];
    const tokens = conversationPushTokens(
      installations.docs.map((row) => row.data()), role);
    if (tokens.length === 0) return [];
    const words = {title: recipient.view.title || "Event chat",
      body: bodies[kind]};
    setActivityNotificationInTransaction(tx, db, {
      id: notificationId, uid, type: "message", ...words,
      createdAt: admin.firestore.Timestamp.fromMillis(deps.nowMillis()),
      eventId: message.eventId, organizerId: message.organizerId,
      actorUid: message.uid!,
    });
    return tokens.map((token): FcmParams => ({token, ...words,
      type: "eventChatMessage", eventId: message.eventId,
      organizerId: message.organizerId, messageId, notificationId,
      recipientUid: uid, appRole: role}));
  });
  await Promise.allSettled(pushes.map((push) => deps.send(push)));
  return pushes.length > 0;
}

/** Someone who can read the room now, or null once they no longer can. */
async function roomMember(db: FirebaseFirestore.Firestore,
  tx: FirebaseFirestore.Transaction, eventId: string, uid: string) {
  try {
    return await requireEventChatMember(db, tx, eventId, uid);
  } catch (error) {
    if (error instanceof HttpsError) return null;
    throw error;
  }
}

export const onEventChatMessageCreated = onDocumentCreated({
  document: "eventChatMessages/{messageId}", retry: true, memory: "256MiB",
  maxInstances: 5,
}, async (event) => {
  await alertEventChatMembers(event.params.messageId);
});
