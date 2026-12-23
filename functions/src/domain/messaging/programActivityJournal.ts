import {MOMENT_SENDS_COLLECTION} from "../../moments/momentDocuments";
import type {ProgramActivityOutcome} from "./programMomentSends";

/** A programme delivery, as the runner's journal records it. */
export interface ProgramActivityJournalEntry {
  runId: string;
  momentId: string;
  recipientKey: string;
  dayKey: string;
  createdAtMillis: number;
  deliveryMessageId: string;
  /** Every attempt was proven never sent. */
  definitelyUnsent: boolean;
  outcome: ProgramActivityOutcome | null;
  /** Set when the send asks staff to act, for their attention boards. */
  staffAttention: {
    organizerId: string;
    programId: string;
    duty: unknown;
    severity: unknown;
    title: string;
  } | null;
}

/**
 * Repairs the runner's journal row for one programme delivery from what the
 * delivery outbox committed. Returns whether it wrote anything.
 */
export async function projectProgramActivityJournal(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  entry: ProgramActivityJournalEntry
): Promise<boolean> {
  const {outcome, recipientKey} = entry;
  const ref = db.collection(MOMENT_SENDS_COLLECTION)
    .doc(`${entry.runId}_${recipientKey}`);
  const prior = await tx.get(ref);
  const journal = prior.data();
  const same = journal?.deliveryMessageId === entry.deliveryMessageId &&
    journal.momentId === entry.momentId &&
    journal.recipientKey === recipientKey;
  if (entry.definitelyUnsent && same && journal?.deliveryState === "unknown") {
    // The outbox keeps complete attempt history. Correct only this
    // provisional projection when stronger proof excludes every send.
    tx.update(ref, {decision: "suppressed", reason: "hostReview",
      deliveryState: "notDispatched"});
    return true;
  }
  if (!outcome || outcome.kind === "retry" ||
      (outcome.kind === "suppressed" && !outcome.activityRecorded)) {
    return false;
  }
  const deliveryState = outcome.kind === "sent" ? outcome.deliveryState : null;
  if (prior.exists) {
    if (!same || !["unknown", "notDispatched"]
      .includes(journal?.deliveryState)) return false;
    if (journal?.deliveryState === deliveryState) return false;
    tx.update(ref, {decision: outcome.kind === "sent" ? "sent" : "suppressed",
      deliveryState,
      reason: outcome.kind === "suppressed" ? outcome.reason : null});
    return true;
  }
  tx.create(ref, {momentId: entry.momentId, recipientKey,
    dayKey: entry.dayKey, createdAtMillis: entry.createdAtMillis,
    decision: outcome.kind === "sent" ? "sent" : "suppressed",
    ...(outcome.kind === "suppressed" ? {reason: outcome.reason} : {}),
    deliveryMessageId: entry.deliveryMessageId,
    deliveryState,
    ...(entry.staffAttention ? {
      runId: entry.runId, actionKind: "staffAttention",
      organizerId: entry.staffAttention.organizerId, scopeKind: "program",
      scopeId: entry.staffAttention.programId,
      duty: entry.staffAttention.duty,
      severity: entry.staffAttention.severity,
      title: entry.staffAttention.title,
    } : {}),
  });
  return true;
}
