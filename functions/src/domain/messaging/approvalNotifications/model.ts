import {DELIVERY_MESSAGES} from "../../../platform/delivery/deliveryMessages";
import {operationContentHash as hash} from "../../../platform/operations/durableActions";
import {
  evaluateDelivery,
  type DeliverySourceAdapter,
} from "../../../platform/delivery/deliveryCore";
import type {EventApprovalNotificationIntent as Intent} from
  "../../../platform/generated/eventApprovalNotificationIntent";
import type {EventApprovalNotificationAttempt as Attempt} from
  "../../../platform/generated/eventApprovalNotificationAttempt";
import type {EventApprovalNotificationMessageDocument as Message} from
  "../../../platform/generated/eventApprovalNotificationMessageDocument";
import {validateEventApprovalNotificationIntent as validIntent} from
  "../../../platform/generated/validators/eventApprovalNotificationIntent";
import {validateEventApprovalNotificationAttempt as validAttempt} from
  "../../../platform/generated/validators/eventApprovalNotificationAttempt";
import {validateEventApprovalNotificationMessageDocument as validMessage} from
  "../../../platform/generated/validators/eventApprovalNotificationMessageDocument";
import {BRAND, brandWebUrl} from "../../../platform/generated/brand";
import {storeLinkLines} from "../../../platform/links/storeLinks";
export type {Intent, Attempt, Message};
export type Binding = Attempt["binding"];
export const messages = DELIVERY_MESSAGES;
export const preferenceId = (eventId: string, uid: string) =>
  "eap_" + hash([eventId, uid]);
export const eventUrl = (eventId: string) =>
  brandWebUrl("/events/") + encodeURIComponent(eventId) + "/";
export const terms = {
  version: "event-approval-v1" as const,
  phone:
    "Send updates about this application on WhatsApp, with SMS " +
    `fallback, from ${BRAND.name} and this organizer. Optional; turn off ` +
    "any time.",
  email:
    "Email me updates about this application. Optional; turn off " +
    "any time.",
};
export const messageId = (intent: Intent) =>
  "outbox:" + hash([intent.context, intent.lane, intent.revision]);
export function parseIntent(value: unknown): Intent {
  if (
    !validIntent(value) ||
    value.expiresAt <= value.createdAt ||
    value.createdAt !== value.context.approvedAtMillis ||
    JSON.stringify(value.permittedRoutes) !==
      JSON.stringify(
        value.lane === "email" ?
          ["approvalEmail"] :
          ["approvalWhatsapp", "approvalSms"],
      )
  ) {
    throw invalid();
  }
  return value;
}
export function parseAttempt(value: unknown): Attempt {
  if (
    !validAttempt(value) ||
    value.state.at < value.createdAt ||
    value.createdAt < value.authorization.checkedAt ||
    value.createdAt >= value.authorization.validUntil
  ) {
    throw invalid();
  }
  return value;
}
export function parseMessage(value: unknown): Message {
  if (!validMessage(value)) throw invalid();
  parseIntent(value.intent);
  value.attempts.forEach(parseAttempt);
  if (
    value.messageId !== messageId(value.intent) ||
    value.updatedAt < value.createdAt ||
    value.createdAt < value.intent.createdAt ||
    value.attempts.some((a) => a.createdAt < value.createdAt)
  ) {
    throw invalid();
  }
  evaluateDelivery(
    {
      intent: value.intent,
      attempts: value.attempts,
      lifecycle: value.lifecycle,
      now: value.updatedAt,
      gate: {kind: "stop", reason: "validation"},
      routes: [],
    },
    adapter,
  );
  return value;
}
export function newMessage(intent: Intent, now: number): Message {
  parseIntent(intent);
  if (now >= intent.expiresAt) throw invalid();
  return parseMessage({
    schemaVersion: 1,
    source: "approvalNotification",
    messageId: messageId(intent),
    revision: 0,
    intent,
    lifecycle: "active",
    attempts: [],
    deliveryConflict: false,
    createdAt: now,
    updatedAt: now,
  });
}
export const adapter: DeliverySourceAdapter<
  Intent["context"],
  Binding,
  Intent,
  Attempt,
  Message
> = {
  collection: messages,
  messageId,
  parseIntent,
  parseAttempt,
  parseRecord: parseMessage,
  newRecord: newMessage,
  instructionRevisionOf: () => 1,
  sameContext: (a, b) => hash(a) === hash(b),
  recordStopReason: () => null,
  routeIdOf: (a) => a.binding.routeId,
  assertDispatchCandidate: (candidate, intent, now) => {
    if (candidate.mode !== "live") throw invalid();
    parseAttempt({
      schemaVersion: 1,
      attemptId: "validation",
      intentId: intent.intentId,
      intentRevision: 1,
      ordinal: 1,
      createdAt: now,
      mode: "live",
      context: intent.context,
      binding: candidate.binding,
      authorization: {
        permissionRevision: "validation",
        checkedAt: now,
        validUntil: now + 1,
        instructionRevision: 1,
      },
      state: {kind: "reserved", at: now, reconcileAfter: now},
    });
  },
  withAttempts: (record, attempts) => ({...record, attempts}),
  withLifecycle: (record, lifecycle) => ({...record, lifecycle}),
  withDeliveryConflict: (record, deliveryConflict) => ({
    ...record,
    deliveryConflict,
  }),
};
function invalid() {
  return new Error("Invalid approval notification");
}

export const timestampMillis = (value: {
  _seconds: number;
  _nanoseconds: number;
}) => value._seconds * 1000 + value._nanoseconds / 1_000_000;

/**
 * The approval email's body. The Catch app's store links follow once the
 * brand record has them; until then the email names none.
 * @param {string} url The event page's address, or this message's own link.
 * @param {string[]} appLinks Store link lines (packages/brand/brand.json).
 * @return {string} Plain-text body.
 */
export function approvalEmailText(url: string,
  appLinks: string[] = storeLinkLines("consumer")): string {
  return [
    `Your application has been approved. Sign in to view your next steps: ${
      url}`,
    "Approval is not a booking confirmation. You may still need to accept " +
      "an offer or complete payment.",
    ...(appLinks.length > 0 ? ["", "Get the app:", ...appLinks] : []),
  ].join("\n");
}
