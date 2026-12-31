import * as logger from "firebase-functions/logger";
import type {Firestore} from "firebase-admin/firestore";
import {
  messageChargeId,
  noteMessageCharge,
  waitingMessageCharges,
} from "../../payments/money/messageCharges";
import {messages, parseMessage, type Message} from "../transactional/model";
import type {MessageTypeDefinition} from "../transactional/registry";
import {chargeFromKeptReports} from "./deliveryReports";

/** A WhatsApp send that was accepted, from the bridge's outbox record. */
interface AcceptedSend {
  phoneNumberId: string;
  providerMessageId: string;
  acceptedAtMillis: number;
}

function acceptedSends(message: Message): AcceptedSend[] {
  return message.attempts.flatMap(({binding, state}) =>
    binding.routeId === "catchWhatsapp" && state.kind === "accepted" &&
      state.providerMessageId ? [{
        phoneNumberId: binding.senderId.replace(/^catch:/u, ""),
        providerMessageId: state.providerMessageId,
        acceptedAtMillis: state.at}] : []);
}

/**
 * Notes who pays for a message's accepted WhatsApp sends, then prices them
 * from any report that came first. Repeating it changes nothing, and it
 * never sends.
 * @param {Firestore} db Firestore.
 * @param {string} messageId The outbox record.
 * @param {MessageTypeDefinition["billedTo"]} billedTo Who pays.
 * @param {number} nowMillis Now.
 */
export async function chargeAcceptedSends(db: Firestore, messageId: string,
  billedTo: MessageTypeDefinition["billedTo"], nowMillis: number):
  Promise<void> {
  const message = parseMessage((await db.collection(messages).doc(messageId)
    .get()).data());
  const sends = acceptedSends(message);
  if (sends.length === 0) return;
  const {context} = message.intent;
  const payer = await billedTo({db, context});
  if (payer === "us") return;
  if (!payer) {
    logger.error("A WhatsApp message has no organizer to charge.",
      {messageId, messageType: context.messageType});
    return;
  }
  for (const send of sends) {
    await noteMessageCharge(db, {
      chargeId: messageChargeId(send.phoneNumberId, send.providerMessageId),
      ...payer, messageType: context.messageType,
      deliveryMessageId: messageId,
      acceptedAtMillis: send.acceptedAtMillis}, nowMillis);
    await chargeFromKeptReports(db, send, nowMillis);
  }
}

const minuteMillis = 60 * 1000;
const istOffsetMillis = (5 * 60 + 30) * minuteMillis;
const settleMinute = 5 * 60 + 30;
const settleAtOnce = 20;

/**
 * Whether the five-minute sweep that starts now is the day's repair run:
 * 05:30 in India, before the 06:15 bill run. It shares the sweep's schedule
 * because the project is near its limit of deployed Functions.
 */
export function isDailySettleRun(nowMillis: number): boolean {
  const minute = Math.floor((nowMillis + istOffsetMillis) / minuteMillis) %
    (24 * 60);
  return minute >= settleMinute && minute < settleMinute + 5;
}

/**
 * Settles charges whose delivery report was missed while it was being read:
 * the reports are kept 30 days, and so is the wait. Newest first, so sends
 * that never arrive can't hold up the rest. One that fails is logged and
 * tried again the next day.
 * @param {Firestore} db Firestore.
 * @param {number} nowMillis Now.
 * @param {number} limit The most to look at in one run.
 * @return {Promise<object>} How many were waiting and how many failed.
 */
export async function settleWaitingCharges(db: Firestore, nowMillis: number,
  limit = 1000): Promise<{waiting: number; failed: number}> {
  const waiting = await waitingMessageCharges(db, nowMillis, limit);
  let failed = 0;
  const settle = async ({chargeId, deliveryMessageId}: typeof waiting[number]):
    Promise<void> => {
    try {
      const message = parseMessage((await db.collection(messages)
        .doc(deliveryMessageId).get()).data());
      const send = acceptedSends(message).find((item) => messageChargeId(
        item.phoneNumberId, item.providerMessageId) === chargeId);
      if (send) await chargeFromKeptReports(db, send, nowMillis);
    } catch (error) {
      failed++;
      logger.error("A waiting message charge was not settled.", {chargeId,
        error: error instanceof Error ? error.message : String(error)});
    }
  };
  for (let at = 0; at < waiting.length; at += settleAtOnce) {
    await Promise.all(waiting.slice(at, at + settleAtOnce).map(settle));
  }
  if (waiting.length > 0) {
    logger.info("Waiting message charges", {waiting: waiting.length, failed});
  }
  return {waiting: waiting.length, failed};
}
