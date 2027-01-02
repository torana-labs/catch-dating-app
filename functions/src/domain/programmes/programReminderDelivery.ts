import type {Firestore} from "firebase-admin/firestore";
import type {MetaWhatsappProvider, OrganizerTokenStore} from
  "../../platform/delivery/organizerWhatsappProvider";
import type {ProgramDeliveryMessageIntent as MessageIntent} from
  "../../platform/generated/programDeliveryMessageIntent";
import {FirestoreDeliveryOutbox} from "../../platform/delivery/firestoreDeliveryOutbox";
import {programDeliveryAdapter, programDeliveryMessageId,
  type MessageRecord as ProgramDeliveryRecord} from "./programDelivery";
import {ProgramDeliveryWorker} from "./programDeliveryWorker";
import type {AnchorFacts, MomentAction, MomentDefinition,
  RunRecord} from "../messaging/moments/momentModel";
import {DEFAULT_SCOPE_TIMEZONE} from "../messaging/moments/momentPlanning";
import type {SuppressionReason} from "../messaging/moments/momentPolicy";
import type {ResolvedRecipient} from "../messaging/moments/momentDocuments";
import type {ProgramReminderOutcome} from
  "../messaging/programMomentSends";

function suppressReason(reason: string): SuppressionReason {
  switch (reason) {
  case "superseded":
  case "cancelled":
  case "responded":
    return "superseded";
  case "expired":
    return "expired";
  case "programEnded":
    return "programEnded";
  case "recipientWithdrawn":
    return "recipientWithdrawn";
  case "permissionRevoked":
  case "suppressed":
    return "permissionRevoked";
  case "deliveryConflict":
  case "conflictingDeliveryEvidence":
    return "deliveryConflict";
  default:
    // noEligibleRoute, attemptLimit, policyRejected, recipientNeedsReview,
    // providerOwnsFallback — durable stops needing organizer review.
    return "hostReview";
  }
}

const RECOVERY_WINDOW_MS = 6 * 3_600_000;

function recipientOf(recipient: ResolvedRecipient):
  MessageIntent["recipient"] | null {
  const [kind, key] = recipient.recipientKey.split(":", 2);
  if ((kind === "guest" || kind === "household") && key) {
    return {kind, recipientKey: key};
  }
  return null;
}

/** The template that tells guests their car is ready. */
const CARS_TEMPLATE = "program_transport_ready";

/** A function that starts by 4 am still belongs to the evening before. */
const NIGHT_ENDS_AFTER_MS = 4 * 3_600_000;

/** How many never-sent copies of one message are kept before giving up. */
const MAX_REPLACEMENTS = 5;

/**
 * What makes two sends the same message to one guest. A run is named after
 * its time and its function's revision, so an edit after the first send plans
 * a second run. Cars leave once for each day a function is held: moving it an
 * hour is not news, moving it to tomorrow is. Every other message goes out once
 * for the time it was due.
 */
function occurrenceOf(
  moment: MomentDefinition, run: RunRecord, facts: AnchorFacts,
  action: Extract<MomentAction, {kind: "sendTemplate"}>
): string {
  const {initiation, audience} = moment;
  if (action.templateId === CARS_TEMPLATE &&
      audience.kind === "functionGuests" &&
      initiation.kind === "anchored" &&
      initiation.anchorKind === "functionStart") {
    const startsAt = facts.functions[audience.functionId]?.startsAtMillis ??
      run.nominalDueAtMillis ?? run.dueAtMillis;
    const day = new Intl.DateTimeFormat("en-CA", {
      timeZone: facts.scope.timeZone ?? DEFAULT_SCOPE_TIMEZONE,
      year: "numeric", month: "2-digit", day: "2-digit",
    }).format(startsAt - NIGHT_ENDS_AFTER_MS);
    return `cars:${audience.functionId}:${day}`;
  }
  return run.nominalDueAtMillis === undefined ? run.runId :
    `${moment.momentId}:${run.nominalDueAtMillis}`;
}

/** Whether a message reached the provider, or may have. */
function mayHaveGoneOut(record: ProgramDeliveryRecord): boolean {
  return record.attempts.some(({state}) => state.kind !== "reserved" &&
    state.kind !== "notDispatched" && state.kind !== "failed");
}

/**
 * Build the immutable program reminder intent for one moment-run ×
 * recipient occurrence. The intent freezes approved content (template
 * identity + variables) and the moment's instruction revision; credentials
 * and endpoints are re-read inside delivery transactions, never stored here.
 */
export function programReminderIntent(
  moment: MomentDefinition, run: RunRecord, facts: AnchorFacts,
  recipient: ResolvedRecipient, action: Extract<MomentAction,
    {kind: "sendTemplate"}>, now: number
): MessageIntent {
  const target = recipientOf(recipient);
  if (moment.scope.kind !== "program" || !target ||
      !facts.scope.organizerId) {
    throw new Error("Program reminder intent requires program scope");
  }
  const programId = moment.scope.programId;
  return {
    schemaVersion: 1,
    intentId: `moment:${occurrenceOf(moment, run, facts, action)}:${
      recipient.recipientKey}`.slice(0, 160),
    revision: 1,
    context: {mode: "live", programId,
      organizerId: facts.scope.organizerId},
    programId,
    recipient: target,
    workflow: {kind: "programMoment", momentId: moment.momentId,
      runId: run.runId},
    createdAt: now,
    expiresAt: now + RECOVERY_WINDOW_MS,
    permittedRoutes: ["organizerProgramWhatsapp"],
    deliveryPolicy: {maxAttempts: 3, maxAttemptsPerRoute: 2,
      minimumRetrySeconds: 60},
    kind: "programReminder",
    title: moment.name,
    body: `${action.templateId}`,
    whatsapp: {connectionId: action.connectionId,
      templateId: action.templateId, variables: {...action.variables}},
    instructionRevision: moment.revision,
  };
}

/**
 * Enqueue the durable intent and dispatch it through the shared delivery
 * core. The outbox owns reservation, claim, provider outcome, and receipt
 * reconciliation — the Moments runner stays a scheduling/orchestration
 * layer and never calls a provider itself on this path.
 */
export async function deliverProgramReminder(params: {
  db: Firestore;
  provider: Pick<MetaWhatsappProvider, "sendTemplate">;
  credentials: Pick<OrganizerTokenStore, "accessBound">;
  moment: MomentDefinition;
  run: RunRecord;
  facts: AnchorFacts;
  recipient: ResolvedRecipient;
  action: Extract<MomentAction, {kind: "sendTemplate"}>;
  now: () => number;
}): Promise<ProgramReminderOutcome> {
  const {db, provider, credentials, moment, run, facts, recipient, action,
    now} = params;
  const outbox = new FirestoreDeliveryOutbox(db, programDeliveryAdapter,
    async () => {
      throw new Error("Intent producer cannot reserve a dispatch");
    }, now);
  let candidate = programReminderIntent(
    moment, run, facts, recipient, action, now());
  let messageId = programDeliveryMessageId(candidate);
  let existing = await outbox.get(messageId);
  // An earlier run already carried this message, or this run did before the
  // moment was paused or edited. Send it again only if that copy never left,
  // and close that copy first so it no longer can.
  while (existing && (existing.intent.workflow.runId !== run.runId ||
      existing.intent.instructionRevision !== moment.revision)) {
    if (mayHaveGoneOut(existing) || candidate.revision >= MAX_REPLACEMENTS) {
      return {kind: "suppressed", reason: "superseded"};
    }
    if (existing.lifecycle === "active") {
      await outbox.close(messageId, existing.revision, "superseded");
    }
    candidate = {...candidate, revision: candidate.revision + 1};
    messageId = programDeliveryMessageId(candidate);
    existing = await outbox.get(messageId);
  }
  // The first committed intent owns its recovery window. Only timestamps
  // are reused: enqueue still rejects any changed immutable business data.
  const withOriginalWindow = (stored: {intent: MessageIntent} | null) =>
    stored ? {...candidate, createdAt: stored.intent.createdAt,
      expiresAt: stored.intent.expiresAt} : candidate;
  let record: Awaited<ReturnType<typeof outbox.enqueue>>;
  try {
    record = await outbox.enqueue(withOriginalWindow(existing));
  } catch (error) {
    // A concurrent first writer or an uncertain commit may have persisted
    // the intent after our read. Recover once, only from committed truth;
    // failed reads still reject and a missing record preserves the error.
    const committed = await outbox.get(messageId);
    if (committed === null) throw error;
    record = await outbox.enqueue(withOriginalWindow(committed));
  }
  const worker = new ProgramDeliveryWorker(db, provider, credentials, now);
  const result = await worker.dispatch(record.messageId);
  switch (result.kind) {
  case "submitted":
    // accepted and unknown both leave durable truth on the attempt record;
    // an unknown outcome reconciles via delayed receipts, not a resend.
    return {kind: "sent"};
  case "withheld":
    return result.reason === "deliveryConflict" ?
      {kind: "suppressed", reason: "deliveryConflict"} :
      {kind: "retry", reason: result.reason};
  case "waiting":
    if (result.decision.kind === "stop" ||
        result.decision.kind === "hostDecision") {
      return {kind: "suppressed",
        reason: suppressReason(result.decision.reason)};
    }
    if (result.decision.kind === "delivered") {
      return {kind: "sent"};
    }
    return {kind: "retry", reason: result.decision.kind};
  }
}
