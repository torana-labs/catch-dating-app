import {DELIVERY_MESSAGES} from "../../delivery/deliveryMessages";
import {
  evaluateDelivery,
  type DeliverySourceAdapter,
} from "../../delivery/deliveryCore";
import {operationContentHash as hash} from "../../operations/durableActions";
import type {TransactionalMessageIntent as Intent} from
  "../../shared/generated/transactionalMessageIntent";
import type {TransactionalMessageAttempt as Attempt} from
  "../../shared/generated/transactionalMessageAttempt";
import type {TransactionalMessageDocument as Message} from
  "../../shared/generated/transactionalMessageDocument";
import {validateTransactionalMessageIntent as validIntent} from
  "../../shared/generated/validators/transactionalMessageIntent";
import {validateTransactionalMessageAttempt as validAttempt} from
  "../../shared/generated/validators/transactionalMessageAttempt";
import {validateTransactionalMessageDocument as validMessage} from
  "../../shared/generated/validators/transactionalMessageDocument";

/**
 * The messaging bridge's records. A transactional message is one message
 * type (what is said) to one recipient in one lane (email or WhatsApp), from
 * the platform's own sender. Each lane is its own intent in the shared
 * deliveryMessages outbox, so one lane's failure never blocks the other and
 * the shared delivery core never sends a lane twice.
 */
export type {Intent, Attempt, Message};
export type Binding = Attempt["binding"];
export type Context = Intent["context"];
export type MessageType = Context["messageType"];
export type Lane = Intent["lane"];
export type RouteId = Binding["routeId"];

export const messages = DELIVERY_MESSAGES;
export const source = "transactionalMessage" as const;

/** The one route each lane may use. */
export const laneRoute: Readonly<Record<Lane, RouteId>> = {
  email: "catchEmail",
  whatsapp: "catchWhatsapp",
};

/** A message stays sendable this long after the fact it reports. */
export const MESSAGE_LIFETIME_MS = 48 * 3_600_000;

export const messageId = (intent: Intent): string =>
  "outbox:" + hash([source, intent.context, intent.lane, intent.revision]);

/**
 * The intent for one lane of one message. Deterministic: the same subject and
 * lane always give the same intent, so enqueuing twice changes nothing.
 * @param {Context} context Message type, subject and recipient account.
 * @param {Lane} lane Email or WhatsApp.
 * @param {number} createdAt When the reported fact happened.
 * @return {Intent} The intent.
 */
export function newIntent(context: Context, lane: Lane, createdAt: number):
  Intent {
  return parseIntent({
    schemaVersion: 1,
    intentId: "tmi_" + hash([context, lane]),
    revision: 1,
    context,
    createdAt,
    expiresAt: createdAt + MESSAGE_LIFETIME_MS,
    lane,
    permittedRoutes: [laneRoute[lane]],
    deliveryPolicy: {
      maxAttempts: 3,
      maxAttemptsPerRoute: 3,
      minimumRetrySeconds: 60,
    },
  });
}

export function parseIntent(value: unknown): Intent {
  if (
    !validIntent(value) ||
    value.expiresAt <= value.createdAt ||
    value.permittedRoutes.length !== 1 ||
    value.permittedRoutes[0] !== laneRoute[value.lane]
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
    source,
    schemaVersion: 1,
    messageId: messageId(intent),
    revision: 0,
    intent,
    lifecycle: "active",
    attempts: [],
    deliveryConflict: false,
    // Due at once: the sweep sends it if the wake is lost.
    dueAtMillis: now,
    createdAt: now,
    updatedAt: now,
  });
}

export const adapter: DeliverySourceAdapter<
  Context,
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

/** True for a deliveryMessages document this bridge owns. */
export function isTransactionalMessage(value: unknown): boolean {
  return (value as {source?: unknown} | undefined)?.source === source;
}

function invalid() {
  return new Error("Invalid transactional message");
}
