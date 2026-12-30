import type {EventAssistanceMessageDocument as MessageRecord} from
  "../../../../platform/generated/eventAssistanceMessageDocument";
import {validateEventAssistanceMessageDocument} from
  "../../../../platform/generated/validators/eventAssistanceMessageDocument";
import {operationContentHash} from "../../../../platform/operations/durableActions";
import {
  parseMessageIntent, planMessageDelivery,
} from "./messageProtocol";
import type {
  DeliveryDecision,
  DeliveryEvaluationInput,
} from "./messagingPolicy";
import {sameMessageContext} from "./messagingPolicy";

export type {MessageRecord};
export type OutboxFacts = Pick<DeliveryEvaluationInput, "gate" | "routes">;
export type LiveAttempt = Extract<MessageRecord["attempts"][number],
  {mode: "live"}>;

export function assistanceMessageId(intent: MessageRecord["intent"]): string {
  return "outbox:" + operationContentHash([
    intent.context, intent.intentId, intent.revision,
  ]);
}

export function parseMessageRecord(value: unknown): MessageRecord {
  if (!validateEventAssistanceMessageDocument(value)) {
    throw new Error("Invalid event message record");
  }
  parseMessageIntent(value.intent);
  if (value.handoff && (value.intent.context.mode !== "live" ||
      value.handoff.at < value.createdAt ||
      value.handoff.at > value.updatedAt)) {
    throw new Error("Invalid message handoff evidence");
  }
  if (value.messageId !== assistanceMessageId(value.intent) ||
      value.createdAt < value.intent.createdAt ||
      value.updatedAt < value.createdAt ||
      value.attempts.some((attempt) => attempt.createdAt < value.createdAt) ||
      value.attempts.length > value.intent.deliveryPolicy.maxAttempts) {
    throw new Error("Event message identity or history is invalid");
  }
  // Validate complete history even when a message no longer needs dispatch.
  planMessageDelivery({intent: value.intent, attempts: value.attempts,
    lifecycle: value.lifecycle, now: value.updatedAt,
    gate: {kind: "stop", reason: "hostStopped"}, routes: []});
  if (value.response) {
    const response = value.response;
    const choice = value.intent.choices.find((c) =>
      c.choiceId === response.choiceId);
    if (!choice ||
        !sameMessageContext(response.context, value.intent.context) ||
        response.intentId !== value.intent.intentId ||
        response.intentRevision !== value.intent.revision ||
        response.eventId !== value.intent.eventId ||
        response.attendeeId !== value.intent.attendeeId ||
        response.episodeId !== value.intent.episodeId ||
        response.receivedAt < value.intent.createdAt ||
        response.receivedAt > value.updatedAt ||
        operationContentHash(choice.value) !==
          operationContentHash(response.value)) {
      throw new Error("Recorded response is outside the message");
    }
  }
  return value;
}

export function newMessageRecord(
  value: unknown, now: number
): MessageRecord {
  const intent = structuredClone(parseMessageIntent(value));
  if (!Number.isSafeInteger(now) || now >= intent.expiresAt) {
    throw new Error("Message intent expired or clock invalid");
  }
  return parseMessageRecord({schemaVersion: 1,
    messageId: assistanceMessageId(intent), revision: 0, intent,
    lifecycle: "active", response: null, attempts: [], deliveryConflict: false,
    createdAt: now, updatedAt: now});
}

export function evaluateOutbox(
  record: MessageRecord, facts: OutboxFacts, now: number
): DeliveryDecision {
  if (record.handoff) return {kind: "stop", reason: "hostStopped"};
  if (record.deliveryConflict) {
    return {kind: "hostDecision", reason: "conflictingDeliveryEvidence"};
  }
  return planMessageDelivery({...facts, intent: record.intent,
    attempts: record.attempts, lifecycle: record.lifecycle, now});
}

/** Permission for one provider attempt, returned only after commit. */
export interface LiveDispatchPermit {
  messageId: string;
  intent: MessageRecord["intent"];
  attempt: LiveAttempt;
  validUntil: number;
}
export type PermitResult<T = undefined> =
  | {kind: "claimed"; record: MessageRecord;
      permit: LiveDispatchPermit; resource: T}
  | {kind: "withheld"; record: MessageRecord;
      reason: "notReserved" | "rehearsal" | "authorityChanged" |
        "authorizationExpired" | "deliveryConflict" | "resourceUnavailable"};
