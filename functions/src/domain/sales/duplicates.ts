import {invalidateFitQueueInTransaction} from "./salesFitQueue/service";
import {salesError} from "./errors";
import {assertSalesMaterialPrivacyOpen} from "./privacyBoundary";
import type {SalesAccount, SalesPrincipal} from "./types";
import {readRecordIfAny} from
  "../../platform/records/checkedReads";
import {validateOrganizerSalesAccountDocument} from
  "../../platform/generated/validators/organizerSalesAccountDocument";

// Two Sales hosts that are one organizer. An assistant can only say it thinks
// so; an employee decides. Merging keeps one host and archives the other with
// a pointer: nothing is moved or deleted, so a merge can be undone. From then
// on the kept host's message history covers both, and an import that finds the
// archived one lands on the kept one.

export type DuplicateDecision = "flag" | "different" | "merge" | "undo";

export interface DuplicateInput {
  organizerId: string;
  requestId: string;
  expectedRevision: number;
  otherOrganizerId: string;
  decision: DuplicateDecision;
  reason: string;
}

const ACCOUNTS = "organizerSalesAccounts";
/** Queries over a host and those merged into it take up to 30 values. */
export const MERGED_LIMIT = 20;
const CLOSED_STAGES = ["closed_won", "closed_lost"];
const STRICTNESS = ["clear", "held", "suppressed"] as const;

/** The host itself and every host merged into it. */
export const mergedHostIds = (organizerId: string,
  account: FirebaseFirestore.DocumentData | undefined): string[] =>
  [organizerId, ...(Array.isArray(account?.mergedOrganizerIds) ?
    account.mergedOrganizerIds as string[] : [])];

/** Work on the duplicate that archiving it would strand. */
async function openWork(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore, organizerId: string): Promise<string[]> {
  const of = (collection: string) => db.collection(collection)
    .where("organizerId", "==", organizerId);
  const [deals, tasks, queue, drafts, proposals] = await Promise.all([
    tx.get(of("salesOpportunities").limit(50)),
    tx.get(of("salesTasks").where("status", "==", "open").limit(1)),
    tx.get(of("salesOutreachQueue").where("state", "in",
      ["ready", "leased"]).limit(1)),
    tx.get(of("salesOutreachDrafts").where("status", "==",
      "pending_review").limit(1)),
    tx.get(of("salesOutreachProposals").where("status", "in",
      ["pending", "approving"]).limit(1)),
  ]);
  return [
    ...(deals.docs.some((doc) =>
      !CLOSED_STAGES.includes(String(doc.data().stage))) ? ["a deal"] : []),
    ...(tasks.size ? ["an open task"] : []),
    ...(queue.size + drafts.size + proposals.size ?
      ["a message waiting"] : []),
  ];
}

/** Flags, clears, merges or separates two hosts. */
export async function settleDuplicate(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore, principal: SalesPrincipal,
  input: DuplicateInput, now: string): Promise<Record<string, unknown>> {
  const {organizerId, otherOrganizerId, decision} = input;
  if (principal.clientId && decision !== "flag") {
    throw salesError("permission-denied", "employee_decides",
      "An employee decides whether two hosts are the same.",
      "Send decision flag, and say why in the reason.");
  }
  if (organizerId === otherOrganizerId) {
    throw salesError("invalid-argument", "same_host",
      "Those are the same record.", "Name two different hosts.");
  }
  if (principal.clientId && principal.allHosts !== true &&
      !principal.organizerIds?.includes(otherOrganizerId)) {
    throw salesError("permission-denied", "outside_hosts",
      "The other host is outside your access.",
      "Tell the Owner which two hosts look the same.");
  }
  await assertSalesMaterialPrivacyOpen(db, {organizerId: otherOrganizerId},
    tx);
  const ref = db.collection(ACCOUNTS).doc(organizerId);
  const otherRef = db.collection(ACCOUNTS).doc(otherOrganizerId);
  const [snap, otherSnap] = await Promise.all([tx.get(ref), tx.get(otherRef)]);
  const account = readRecordIfAny(snap, validateOrganizerSalesAccountDocument);
  const other = readRecordIfAny(otherSnap,
    validateOrganizerSalesAccountDocument);
  if (account?.classification !== "sales_private" ||
      other?.classification !== "sales_private") {
    throw salesError("not-found", "host_not_found",
      "One of those hosts isn't in Sales.", "Find both with hosts.search.");
  }
  if (account.revision !== input.expectedRevision) {
    throw salesError("aborted", "record_changed",
      "This host changed since you opened it.",
      `Read it again, then send expectedRevision ${account.revision}.`);
  }
  const stamp = {updatedAt: now, updatedBy: principal.uid};
  const save = (changes: Partial<SalesAccount>,
    otherChanges: Partial<SalesAccount> | null = null) => {
    const next = {...account, ...changes, ...stamp,
      revision: account.revision + 1};
    tx.set(ref, next);
    invalidateFitQueueInTransaction(tx, db, organizerId, now);
    if (otherChanges) {
      tx.set(otherRef, {...other, ...otherChanges, ...stamp,
        revision: other.revision + 1});
      invalidateFitQueueInTransaction(tx, db, otherOrganizerId, now);
    }
    return {decision, account: next, keptOrganizerId:
      decision === "merge" ? otherOrganizerId : organizerId};
  };

  if (decision === "flag") {
    if (other.mergedIntoOrganizerId || other.researchStatus === "archived") {
      throw salesError("failed-precondition", "other_host_archived",
        "The other host is archived.", "Name the host that is still in use.");
    }
    return save({duplicateReviewRequired: true,
      possibleDuplicateOf: otherOrganizerId});
  }
  if (decision === "different") {
    return save({duplicateReviewRequired: false, possibleDuplicateOf: null});
  }
  if (decision === "undo") {
    if (account.mergedIntoOrganizerId !== otherOrganizerId) {
      throw salesError("failed-precondition", "not_merged",
        "These two hosts aren't merged.", "Refresh the host and look again.");
    }
    // Its own merges stay with it, so the kept host lets go of those too.
    const leaving = new Set(mergedHostIds(organizerId, account));
    return save({researchStatus: "needs_research",
      mergedIntoOrganizerId: null}, {mergedOrganizerIds:
      (other.mergedOrganizerIds ?? []).filter((id) => !leaving.has(id))});
  }

  if (account.researchStatus === "archived" ||
      other.researchStatus === "archived") {
    throw salesError("failed-precondition", "host_archived",
      "One of these hosts is archived.", "Reopen it first, then merge.");
  }
  const stranded = await openWork(tx, db, organizerId);
  if (stranded.length) {
    throw salesError("failed-precondition", "duplicate_has_open_work",
      `The host you are merging away has ${stranded.join(" and ")}.`,
      "Keep that one and merge the other into it, or close its work first.");
  }
  const merged = [...new Set([...(other.mergedOrganizerIds ?? []),
    ...mergedHostIds(organizerId, account)])];
  if (merged.length > MERGED_LIMIT) {
    throw salesError("failed-precondition", "too_many_merged",
      `A host can absorb ${MERGED_LIMIT} others.`,
      "Check these are really one organizer.");
  }
  // Someone who said no to one of them said no to both.
  const stricter = STRICTNESS.indexOf(account.suppressionStatus) >
    STRICTNESS.indexOf(other.suppressionStatus);
  return save({researchStatus: "archived", duplicateReviewRequired: false,
    possibleDuplicateOf: null, mergedIntoOrganizerId: otherOrganizerId}, {
    mergedOrganizerIds: merged,
    ...(other.possibleDuplicateOf === organizerId ?
      {duplicateReviewRequired: false, possibleDuplicateOf: null} : {}),
    ...(stricter ? {suppressionStatus: account.suppressionStatus,
      suppressionReason: account.suppressionReason ?? input.reason,
      suppressionAt: now, suppressionBy: principal.uid} : {}),
  });
}
