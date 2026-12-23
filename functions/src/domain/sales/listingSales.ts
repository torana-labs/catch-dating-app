/* eslint-disable max-len */
import type {OrganizerDocument} from "../../shared/generated/firestoreAdminTypes";
import {newSalesAccount} from "../../admin/sales/account";
import type {SalesActivity, SalesOpportunity, SalesTask} from "../../admin/sales/types";

type SalesOrigin = "admin_nomination" | "sales_inbound_intent" | "message_nomination" | "discovery_run" | "none";

/** The Sales activity names only the front doors its contract lists; any other origin reads as none. */
function salesOrigin(kind: string | undefined): SalesOrigin {
  return kind === "admin_nomination" || kind === "sales_inbound_intent" || kind === "message_nomination" ||
    kind === "discovery_run" ? kind : "none";
}

/** Opens the sales work for an organizer a staff approval published. */
export function stageListingSalesRecords(tx: FirebaseFirestore.Transaction, db: FirebaseFirestore.Firestore, input: {
  approvalId: string; organizerId: string; organizer: OrganizerDocument; ownerUid: string; actorUid: string;
  now: string; requestId: string; categories: string[]; originKind: string | undefined; name: string;
  /** Opens the activity note: what happened and which front door it came through. */
  activityLead: string;
}): void {
  const {approvalId, organizerId, ownerUid, actorUid, now} = input;
  const account = {...newSalesAccount(organizerId, input.organizer as unknown as Record<string, unknown>,
    ownerUid, now), eventTypes: input.categories.slice(0, 12), updatedBy: actorUid};
  tx.create(db.collection("organizerSalesAccounts").doc(organizerId), account);
  const opportunityId = `${approvalId}_opportunity`;
  const opportunity: SalesOpportunity = {schemaVersion: 1, classification: "sales_private", opportunityId,
    organizerId, revision: 1, motion: "first_workflow_pilot", stage: "new_enquiry", ownerUid,
    nextStep: `Invite ${input.name} to claim their page`, nextStepAt: null, stageEnteredAt: now,
    createdAt: now, updatedAt: now, updatedBy: actorUid};
  tx.create(db.collection("salesOpportunities").doc(opportunityId), opportunity);
  const task = (suffix: string, kind: SalesTask["kind"], title: string): SalesTask => ({
    schemaVersion: 1, classification: "sales_private", taskId: `${approvalId}_${suffix}`, organizerId,
    contactId: null, revision: 1, kind, title, dueAt: null, ownerUid, status: "open",
    createdAt: now, updatedAt: now, updatedBy: actorUid});
  for (const entry of [task("review", "research", "Check the published listing and its events"),
    task("claim", "follow_up", `Invite ${input.name} to claim their page`)]) {
    tx.create(db.collection("salesTasks").doc(entry.taskId), entry);
  }
  const activityId = `${approvalId}_approved`;
  const activity: SalesActivity = {schemaVersion: 1, classification: "sales_private", activityId, organizerId,
    opportunityId, type: "listing_approved", channel: null, outcome: null, providerConfirmed: false, occurredAt: now,
    recordedAt: now, note: `${input.activityLead}. ` +
      "Published as an unclaimed page, not yet indexed.", actorUid,
    source: {kind: "supply_intake", requestId: input.requestId, approvalId, origin: salesOrigin(input.originKind)}};
  tx.create(db.collection("salesActivities").doc(activityId), activity);
}
