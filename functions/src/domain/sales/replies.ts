import {appendOpportunityStageHistory} from "./salesCommercial/service";
import type {MessageHistory} from "./sentMessages";
import type {SalesOpportunity, SalesOpportunityStage, SalesPrincipal} from "./types";
import {readRecordIfAny} from
  "../../platform/records/checkedReads";
import {validateSalesOpportunityDocument} from
  "../../platform/generated/validators/salesOpportunityDocument";
import {validateSalesTaskDocument} from
  "../../platform/generated/validators/salesTaskDocument";

const DAY_MS = 86_400_000;
/** Stages a reply moves forward; a later stage already says more. */
const BEFORE_CONVERSATION = new Set<SalesOpportunityStage>(
  ["new_enquiry", "ready_to_contact", "contacted"]);

export interface ReplyEffects {
  /** Whether any message to this host is on record before the reply. */
  answersMessage: boolean;
  /** The assistant clients whose messages this reply answers. */
  answeredClientIds: string[];
  closedTaskIds: string[];
  opportunityId: string | null;
  opportunityStage: SalesOpportunityStage | null;
  /** The writes; call only after every other read in the transaction. */
  apply: () => void;
}

/**
 * What a logged reply changes. The follow-ups opened by messages sent
 * before the reply close, since the host answered; it makes no difference
 * whether those went through the queue or were logged. The deal those
 * messages were for, or the one the reply names, moves into conversation
 * with a dated next step: answering them. Every read happens here, before
 * any write, so the caller can still refuse the log.
 */
export async function prepareReply(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore, principal: SalesPrincipal, input: {
    organizerId: string; opportunityId: string | null; requestId: string;
    history: MessageHistory; occurredAt: string; now: string;
  }): Promise<ReplyEffects> {
  const sent = input.history.sends.filter((send) =>
    Date.parse(send.occurredAt) <= Date.parse(input.occurredAt));
  const taskIds = [...new Set(sent.flatMap((send) =>
    send.followUpTaskId ? [send.followUpTaskId] : []))];
  const opportunityId = input.opportunityId ??
    sent.find((send) => send.opportunityId)?.opportunityId ?? null;
  const opportunityRef = opportunityId ?
    db.collection("salesOpportunities").doc(opportunityId) : null;
  const [opportunitySnap, ...taskSnaps] = await Promise.all([
    opportunityRef ? tx.get(opportunityRef) : Promise.resolve(null),
    ...taskIds.map((id) => tx.get(db.collection("salesTasks").doc(id)))]);
  const openTasks = taskSnaps.flatMap((snap) => {
    const task = readRecordIfAny(snap,
      validateSalesTaskDocument);
    return task && task.organizerId === input.organizerId &&
      task.kind === "follow_up" && task.status === "open" ?
      [{ref: snap.ref, task}] : [];
  });
  const current = readRecordIfAny(opportunitySnap,
      validateSalesOpportunityDocument);
  const opportunity = current?.organizerId === input.organizerId ?
    current : null;
  const next: SalesOpportunity | null = opportunity &&
    BEFORE_CONVERSATION.has(opportunity.stage) ? {...opportunity,
      stage: "in_conversation", nextStep: "Answer their reply",
      nextStepAt: new Date(Date.parse(input.now) + DAY_MS).toISOString(),
      stageEnteredAt: input.now, revision: opportunity.revision + 1,
      updatedAt: input.now, updatedBy: principal.uid} : null;
  return {
    answersMessage: sent.length > 0,
    answeredClientIds: sent.flatMap((send) =>
      send.clientId ? [send.clientId] : []),
    closedTaskIds: openTasks.map(({task}) => task.taskId),
    opportunityId: opportunity?.opportunityId ?? null,
    opportunityStage: (next ?? opportunity)?.stage ?? null,
    apply: () => {
      for (const {ref, task} of openTasks) {
        tx.update(ref, {status: "completed", revision: task.revision + 1,
          updatedAt: input.now, updatedBy: principal.uid});
      }
      if (opportunity && next && opportunityRef) {
        appendOpportunityStageHistory(tx, db, principal, opportunity, next,
          input.requestId, "They replied.");
        tx.set(opportunityRef, next);
      }
    },
  };
}
