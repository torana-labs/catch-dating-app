import {
  defaultSupportInboxDeps,
  recordWhatsappSupportReceipt,
  supportConversationId,
} from "../supportInbox/conversations";
import type {RecordMessageResult} from "../supportInbox/conversations";
import {getFirestore} from "firebase-admin/firestore";
import {defineBoolean, defineString} from "firebase-functions/params";
import type {FirestoreEvent, QueryDocumentSnapshot} from
  "firebase-functions/v2/firestore";
import type {NominationSteps} from "../nominations";
import type {Firestore} from "firebase-admin/firestore";
import {chargeFromReceipt} from "../messageCharges/deliveryReports";
import {safeMillis} from "./whatsappReply";
import {CATCH_RECEIPTS, readCatchReceipt, isCatchStopReceipt,
  persistCatchStopReceipt} from "./whatsappEndpointStops";
import type {CatchReceipt} from "./whatsappEndpointStops";
import {routeCatchWhatsappInbound} from "./inboundRouter";
import type {CatchRouteOutcome} from "./inboundRouter";
import {
  catchAutoReplyWithId,
  inboundRouterDeps,
  messageNominationsEnabled,
} from "./inboundRouterRuntime";
import {acknowledgeSupportSender} from "./supportAcknowledgement";
import {applySupportWhatsappStatus} from "../supportInbox/whatsappReplies";

export interface CatchReceiptScope {wabaId: string; phoneNumberId: string}
function inScope(scope: CatchReceiptScope,
  value: CatchReceiptScope): boolean {
  return /^[0-9]{1,32}$/u.test(scope.wabaId) &&
    /^[0-9]{1,32}$/u.test(scope.phoneNumberId) &&
    scope.wabaId === value.wabaId &&
    scope.phoneNumberId === value.phoneNumberId;
}

/**
 * Receipt-created dispatcher; no provider I/O or send claims. routeInbound,
 * when supplied, receives each in-scope inbound non-STOP receipt (Supply
 * Intake reads nominations out of them); it never sees STOPs or statuses.
 */
export async function processCatchWhatsappReceipt(db: Firestore,
  eventId: string, scope: CatchReceiptScope, nowMillis: number,
  routeInbound?: (receipt: CatchReceipt) => Promise<unknown>):
  Promise<"applied" | "unchanged" | "unmatched" | "deferred"> {
  if (!/^cwhe_[a-f0-9]{64}$/u.test(eventId) || !safeMillis(nowMillis)) {
    throw new Error("Invalid Catch receipt identity");
  }
  const snapshot = await db.collection(CATCH_RECEIPTS).doc(eventId).get();
  if (!snapshot.exists) return "unmatched";
  const event = readCatchReceipt(snapshot.data());
  if (event.eventId !== eventId || !inScope(scope, event)) return "unmatched";
  if (isCatchStopReceipt(event)) {
    // Idempotent repair also supports explicitly replayed retained receipts.
    // This does not prove completeness of history lost to TTL.
    await persistCatchStopReceipt(db, event, nowMillis);
    return "applied";
  }
  if (event.eventKind !== "status") {
    if (event.eventKind === "inbound" && routeInbound) {
      await routeInbound(event);
    }
    return "unchanged";
  }
  await chargeFromReceipt(db, event, nowMillis);
  return consumeSupportReplyStatus(db, event, nowMillis);
}

/**
 * A status for a Support reply or acknowledgement sent from Catch's number:
 * the recipient's conversation holds the message with that WhatsApp id.
 * Deferred when none does yet; the sender applies early statuses itself
 * once it saves the id.
 */
export async function consumeSupportReplyStatus(db: Firestore,
  event: CatchReceipt, nowMillis: number):
  Promise<"applied" | "unchanged" | "deferred"> {
  if (event.eventKind !== "status" || !event.deliveryStatus ||
      !/^[1-9][0-9]{6,14}$/u.test(event.participantId) ||
      (event.deliveryStatus !== "failed" && event.errorCodes.length > 0) ||
      event.expiresAt.toMillis() <= nowMillis) return "deferred";
  const outcome = await applySupportWhatsappStatus(db, {
    conversationId: supportConversationId("whatsapp",
      "+" + event.participantId),
    providerMessageId: event.messageId,
    deliveryStatus: event.deliveryStatus,
    errorCode: event.errorCodes[0] ?? null,
  });
  return outcome === "unmatched" ? "deferred" : outcome;
}

// This gate enables receipt projection only. It grants no sending authority.
const consumersEnabled = defineBoolean(
  "CATCH_WHATSAPP_RECEIPT_CONSUMERS_ENABLED", {default: false});
const consumerWaba = defineString("CATCH_WHATSAPP_WABA_ID", {default: ""});
const consumerPhone = defineString("CATCH_WHATSAPP_PHONE_NUMBER_ID",
  {default: ""});
export function configuredConsumerScope(): CatchReceiptScope | null {
  if (!consumersEnabled.value()) return null;
  const scope = {wabaId: consumerWaba.value().trim(),
    phoneNumberId: consumerPhone.value().trim()};
  if (!inScope(scope, scope)) throw new Error("Invalid Catch consumer scope");
  return scope;
}

// The same switch as staff replies from Admin: off, nothing is sent.
const supportRepliesEnabled = defineBoolean("CATCH_WHATSAPP_REPLIES_ENABLED",
  {default: false});

/**
 * Where an inbound message goes. Typed text from a registered nominator can
 * be a nomination; everything else (any text while nominations are off, and
 * every photo, voice note, document, location or button reply, which only
 * ever carry a placeholder) lands in the Support inbox for the team. A
 * support message that opens a conversation gets the acknowledgement.
 */
export function supportInboundRoute(deps: {
  nominations: boolean;
  route: (receipt: CatchReceipt) => Promise<CatchRouteOutcome>;
  record: (receipt: CatchReceipt) => Promise<RecordMessageResult | null>;
  acknowledge: (receipt: CatchReceipt, recorded: RecordMessageResult | null) =>
    Promise<unknown>;
}) {
  return async (receipt: CatchReceipt): Promise<void> => {
    const typed = receipt.messageType === "text" && !receipt.textTruncated;
    const outcome = deps.nominations && typed ?
      await deps.route(receipt) : "support";
    if (outcome !== "support" && outcome !== "clarify") return;
    const recorded = await deps.record(receipt);
    // A clarifying question was just sent; don't also acknowledge.
    if (outcome === "support") await deps.acknowledge(receipt, recorded);
  };
}

/** Handles one stored receipt; nominations are read only while switched on. */
export async function consumeCatchWhatsappReceipt(
  event: FirestoreEvent<QueryDocumentSnapshot | undefined, {eventId: string}>,
  nominationSteps: (db: Firestore) => NominationSteps
): Promise<void> {
  const scope = configuredConsumerScope();
  if (!scope || !event.data) return;
  const db = getFirestore();
  const nominations = messageNominationsEnabled.value();
  const routeInbound = supportInboundRoute({
    nominations,
    route: (receipt) => routeCatchWhatsappInbound(
      inboundRouterDeps(db, scope, nominationSteps(db)), receipt),
    record: (receipt) =>
      recordWhatsappSupportReceipt(defaultSupportInboxDeps, receipt),
    acknowledge: (receipt, recorded) => acknowledgeSupportSender({
      enabled: supportRepliesEnabled.value(),
      support: defaultSupportInboxDeps,
      reply: catchAutoReplyWithId(db, scope),
    }, receipt, recorded),
  });
  await processCatchWhatsappReceipt(db, event.params.eventId, scope,
    Date.now(), routeInbound);
}
