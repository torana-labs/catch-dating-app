import {createHash} from "node:crypto";
import {appendOpportunityStageHistory} from "./salesCommercial/service";
import {mergedHostIds} from "./duplicates";
import type {OutreachQueueEntry} from "./outreach";
import type {SalesAccount, SalesActivity, SalesOpportunity,
  SalesOpportunityStage, SalesPrincipal, SalesTask} from "./types";
import {readRecord, readRecordIfAny, readRecords} from
  "../../platform/records/checkedReads";
import {validateSalesOpportunityDocument} from
  "../../platform/generated/validators/salesOpportunityDocument";
import {validateSalesActivityDocument} from
  "../../platform/generated/validators/salesActivityDocument";
import {validateSalesOutreachQueueEntryDocument} from
  "../../platform/generated/validators/salesOutreachQueueEntryDocument";
import {validateSalesTaskDocument} from
  "../../platform/generated/validators/salesTaskDocument";

// What a sent message changes, however it was sent. A message from the
// outreach queue (confirmOutreach) and one a person or assistant sent
// outside it (activities.log) go through the same routine here, so both move
// the deal, open the follow-up and count the same way.

const HISTORY_LIMIT = 200;
const DAY_MS = 86_400_000;
/** The deal a first message opens when the host has none. */
const FIRST_MOTION = "first_workflow_pilot";
const FOLLOW_UP = "Follow up on outreach";
const BEFORE_CONTACT = new Set<SalesOpportunityStage>(
  ["new_enquiry", "ready_to_contact"]);
const CLOSED = new Set<SalesOpportunityStage>(["closed_won", "closed_lost"]);

const sha = (value: string) =>
  createHash("sha256").update(value).digest("hex");
const at = (value: string | null | undefined) => Date.parse(String(value));

/** One message on record, from the queue or logged. */
export interface RecordedSend {
  activity: SalesActivity | null;
  occurredAt: string;
  opportunityId: string | null;
  followUpTaskId: string | null;
  /** The assistant client that sent it, or null for an employee. */
  clientId: string | null;
  /**
   * Whether a later message to this host continues a conversation the daily
   * cap already knows. An assistant's own log of a past message doesn't, or
   * logging would be a way around the cap.
   */
  opensConversation: boolean;
}

export interface MessageHistory {
  sends: RecordedSend[];
  replies: SalesActivity[];
  queue: OutreachQueueEntry[];
}

/**
 * Every message and reply on record for a host, and for any duplicate merged
 * into it. Reads only.
 */
export async function readMessageHistory(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore, organizerId: string):
  Promise<MessageHistory> {
  const ids = mergedHostIds(organizerId, (await tx.get(db
    .collection("organizerSalesAccounts").doc(organizerId))).data());
  const ofHost = (collection: string) => ids.length === 1 ?
    db.collection(collection).where("organizerId", "==", organizerId) :
    db.collection(collection).where("organizerId", "in", ids);
  const activities = ofHost("salesActivities");
  const [sent, replied, queued] = await Promise.all([
    tx.get(activities.where("type", "==", "outreach_sent_manual")
      .limit(HISTORY_LIMIT)),
    tx.get(activities.where("type", "==", "reply").limit(HISTORY_LIMIT)),
    tx.get(ofHost("salesOutreachQueue").limit(HISTORY_LIMIT)),
  ]);
  const queue = readRecords(queued.docs,
    validateSalesOutreachQueueEntryDocument).map(({data}) => data);
  const sends = new Map<string, RecordedSend>();
  for (const {snap: doc, data: activity} of readRecords(sent.docs, validateSalesActivityDocument)) {
    sends.set(activity.activityId ?? doc.id, {activity,
      occurredAt: activity.occurredAt, opportunityId: activity.opportunityId,
      followUpTaskId: activity.followUpTaskId ?? null,
      clientId: activity.loggedByClientId ?? null,
      opensConversation: !activity.loggedByClientId ||
        !!activity.newConversationDate});
  }
  for (const entry of queue) {
    if (entry.state !== "sent" || !entry.sentAt) continue;
    const key = entry.activityId ?? `queue:${entry.draftId}`;
    sends.set(key, {activity: sends.get(key)?.activity ?? null,
      occurredAt: entry.sentAt, opportunityId: entry.opportunityId,
      followUpTaskId: entry.followUpTaskId,
      clientId: entry.lease?.holderClientId ?? null, opensConversation: true});
  }
  return {queue,
    sends: [...sends.values()].sort((left, right) =>
      at(right.occurredAt) - at(left.occurredAt)),
    replies: readRecords(replied.docs, validateSalesActivityDocument).map(({data}) => data)};
}

/** Whether a host's conversation already has a place in a day's count. */
export function countedOn(history: MessageHistory, date: string): boolean {
  return history.queue.some((entry) => entry.newThreadDate === date &&
      (entry.state === "sent" || entry.state === "leased")) ||
    history.sends.some((send) =>
      send.activity?.newConversationDate === date);
}

/** Whether a message to this host now would open a new conversation. */
export function opensNewConversation(history: MessageHistory,
  date: string): boolean {
  return !countedOn(history, date) &&
    !history.sends.some((send) => send.opensConversation);
}

export interface SentMessageEffects {
  followUpTaskId: string | null;
  followUpDueAt: string | null;
  closedTaskIds: string[];
  opportunityId: string | null;
  opportunityStage: SalesOpportunityStage | null;
  /** The writes; call only after every other read in the transaction. */
  apply: () => void;
}

/**
 * What one sent message changes: a deal nobody had contacted moves to
 * contacted, or a first deal opens there; the follow-ups of earlier messages
 * close; and a new one opens. A message recorded late, with a newer message
 * or a reply already on record, opens none. Neither does one to a host on
 * hold. Every read happens here, before any write.
 */
export async function prepareSentMessage(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore, principal: SalesPrincipal, input: {
    account: SalesAccount; activityId: string; requestId: string;
    history: MessageHistory; occurredAt: string; now: string;
    opportunityId: string | null; contactId: string | null;
    followUpTaskId: string;
    /** From the outreach policy; without one, the next day. */
    followUpDays: number | null;
  }): Promise<SentMessageEffects> {
  const {account, history, now} = input;
  const {organizerId} = account;
  const deals = db.collection("salesOpportunities");
  const overtaken = history.replies.some((reply) =>
    at(reply.occurredAt) >= at(input.occurredAt)) ||
    history.sends.some((send) => at(send.occurredAt) > at(input.occurredAt));
  const earlierTasks = overtaken ? [] : [...new Set(history.sends.flatMap(
    (send) => send.followUpTaskId ? [send.followUpTaskId] : []))];
  const [found, ...taskSnaps] = await Promise.all([
    input.opportunityId ?
      tx.get(deals.doc(input.opportunityId)).then((snap) =>
        snap.exists ? [readRecord(snap,
          validateSalesOpportunityDocument)] : []) :
      tx.get(deals.where("organizerId", "==", organizerId).limit(50))
        .then((snap) => snap.docs.map((doc) =>
          readRecord(doc, validateSalesOpportunityDocument))),
    ...earlierTasks.map((id) => tx.get(db.collection("salesTasks").doc(id))),
  ]);
  const own = found.filter((deal) => deal.organizerId === organizerId)
    .sort((left, right) => at(right.updatedAt) - at(left.updatedAt));
  const deal = own.find((row) => !CLOSED.has(row.stage)) ?? null;
  const openTasks = taskSnaps.flatMap((snap) => {
    const task = readRecordIfAny(snap, validateSalesTaskDocument);
    return task?.organizerId === organizerId && task.kind === "follow_up" &&
      task.status === "open" ? [{ref: snap.ref, task}] : [];
  });
  const onHold = account.suppressionStatus !== "clear" ||
    account.duplicateReviewRequired;
  const dueAt = new Date(Math.max(at(now),
    at(input.occurredAt) + (input.followUpDays ?? 1) * DAY_MS)).toISOString();
  const task: SalesTask | null = overtaken || onHold ? null : {
    schemaVersion: 1, classification: "sales_private",
    taskId: input.followUpTaskId, organizerId, contactId: input.contactId,
    revision: 1, kind: "follow_up", title: FOLLOW_UP, dueAt,
    ownerUid: account.assignedOwnerUid ?? principal.uid, status: "open",
    sentActivityId: input.activityId,
    createdAt: now, updatedAt: now, updatedBy: principal.uid};
  const contacted = {stage: "contacted" as const, nextStep: FOLLOW_UP,
    nextStepAt: dueAt, stageEnteredAt: now, updatedAt: now,
    updatedBy: principal.uid};
  let next: SalesOpportunity | null = null;
  if (deal && BEFORE_CONTACT.has(deal.stage)) {
    next = {...deal, ...contacted, revision: deal.revision + 1};
  } else if (!own.length && !input.opportunityId) {
    next = {schemaVersion: 1, classification: "sales_private",
      opportunityId: `opportunity-${sha(`sent\u0000${input.activityId}`)
        .slice(0, 24)}`,
      organizerId, revision: 1, motion: FIRST_MOTION, ...contacted,
      ownerUid: account.assignedOwnerUid ?? principal.uid, createdAt: now};
  }
  const current = next ?? deal;
  return {
    followUpTaskId: task?.taskId ?? null,
    followUpDueAt: task?.dueAt ?? null,
    closedTaskIds: openTasks.map((open) => open.task.taskId),
    opportunityId: current?.opportunityId ?? own[0]?.opportunityId ?? null,
    opportunityStage: (current ?? own[0])?.stage ?? null,
    apply: () => {
      for (const open of openTasks) {
        tx.update(open.ref, {status: "completed",
          revision: open.task.revision + 1, updatedAt: now,
          updatedBy: principal.uid});
      }
      if (task) {
        tx.create(db.collection("salesTasks").doc(task.taskId), task);
      }
      if (next) {
        appendOpportunityStageHistory(tx, db, principal, deal, next,
          input.requestId, null);
        tx.set(deals.doc(next.opportunityId), next);
      }
    },
  };
}
