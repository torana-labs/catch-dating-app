import {appendOpportunityStageHistory} from "../salesCommercial/service";
import {OUTREACH_QUEUE, type OutreachQueueEntry} from "./outreach";
import type {SalesOpportunity, SalesOpportunityStage, SalesPrincipal,
  SalesTask} from "./types";

/** How many of a host's sent messages a reply looks back over. */
const SENT_SCAN_LIMIT = 25;
const DAY_MS = 86_400_000;
/** Stages a reply moves forward; a later stage already says more. */
const BEFORE_CONVERSATION = new Set<SalesOpportunityStage>(
  ["new_enquiry", "ready_to_contact", "contacted"]);

export interface ReplyEffects {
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
 * before the reply close, since the host answered. The deal those messages
 * were for, or the one the reply names, moves into conversation with a
 * dated next step: answering them. Every read happens here, before any
 * write, so the caller can still refuse the log.
 */
export async function prepareReply(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore, principal: SalesPrincipal, input: {
    organizerId: string; opportunityId: string | null; requestId: string;
    occurredAt: string; now: string;
  }): Promise<ReplyEffects> {
  const sent = (await tx.get(db.collection(OUTREACH_QUEUE)
    .where("organizerId", "==", input.organizerId)
    .where("state", "==", "sent").limit(SENT_SCAN_LIMIT))).docs
    .map((doc) => doc.data() as OutreachQueueEntry)
    .filter((entry) => entry.sentAt &&
      Date.parse(entry.sentAt) <= Date.parse(input.occurredAt))
    .sort((left, right) => String(right.sentAt).localeCompare(
      String(left.sentAt)));
  const taskRefs = sent.flatMap((entry) => entry.followUpTaskId ?
    [db.collection("salesTasks").doc(entry.followUpTaskId)] : []);
  const opportunityId = input.opportunityId ?? sent[0]?.opportunityId ?? null;
  const opportunityRef = opportunityId ?
    db.collection("salesOpportunities").doc(opportunityId) : null;
  const [opportunitySnap, ...taskSnaps] = await Promise.all([
    opportunityRef ? tx.get(opportunityRef) : Promise.resolve(null),
    ...taskRefs.map((ref) => tx.get(ref))]);
  const openTasks = taskSnaps.flatMap((snap) => {
    const task = snap.data() as SalesTask | undefined;
    return task && task.organizerId === input.organizerId &&
      task.kind === "follow_up" && task.status === "open" ?
      [{ref: snap.ref, task}] : [];
  });
  const current = opportunitySnap?.data() as SalesOpportunity | undefined;
  const opportunity = current?.organizerId === input.organizerId ?
    current : null;
  const next: SalesOpportunity | null = opportunity &&
    BEFORE_CONVERSATION.has(opportunity.stage) ? {...opportunity,
      stage: "in_conversation", nextStep: "Answer their reply",
      nextStepAt: new Date(Date.parse(input.now) + DAY_MS).toISOString(),
      stageEnteredAt: input.now, revision: opportunity.revision + 1,
      updatedAt: input.now, updatedBy: principal.uid} : null;
  return {
    answeredClientIds: sent.flatMap((entry) =>
      entry.lease?.holderClientId ? [entry.lease.holderClientId] : []),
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
