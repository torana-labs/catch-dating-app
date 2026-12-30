import type {SalesActionReceiptDocument} from
  "../../platform/generated/firestoreAdminTypes";
import type {CommercialAction, CommercialRead} from "./salesCommercial/types";
export type SalesResearchStatus =
  | "new"
  | "needs_research"
  | "ready_for_review"
  | "qualified"
  | "benchmark_only"
  | "no_fit"
  | "archived";
export type SalesTaskStatus = "open" | "completed" | "cancelled";
export type SalesTaskKind =
  | "research"
  | "reply"
  | "follow_up"
  | "demo"
  | "pilot"
  | "duplicate_review"
  | "opt_out"
  | "service_commitment";
export type SalesOpportunityStage =
  | "new_enquiry"
  | "ready_to_contact"
  | "contacted"
  | "in_conversation"
  | "demo_arranged"
  | "demo_completed"
  | "pilot_agreed"
  | "pilot_running"
  | "commercial_discussion"
  | "closed_won"
  | "closed_lost";

/** Resolved afresh by the caller; delegated clients have explicit scopes. */
export interface SalesPrincipal {
  uid: string;
  roles: readonly string[];
  clientId?: string;
  clientAuthUid?: string;
  delegationId?: string;
  organizerIds?: readonly string[];
  allowedActions?: readonly string[];
  fieldIds?: readonly string[];
  readEndpoints?: boolean;
  /** A delegated client limited to the outreach queue, across organizers. */
  queueWide?: boolean;
  /** A delegated client the Owner gave every Sales host. */
  allHosts?: boolean;
  /** organizerIds are the hosts assigned to this person right now. */
  assignedHosts?: boolean;
}

export interface SalesAccount {
  schemaVersion: 1;
  classification: "sales_private";
  organizerId: string;
  revision: number;
  researchStatus: SalesResearchStatus;
  assignedOwnerUid: string | null;
  summary: string | null;
  nextAction: string | null;
  suppressionStatus: "clear" | "held" | "suppressed";
  suppressionReason?: string | null;
  suppressionAt?: string | null;
  suppressionBy?: string | null;
  duplicateReviewRequired: boolean;
  /** The host someone thinks this one repeats, until an employee decides. */
  possibleDuplicateOf?: string | null;
  /** Set on a host merged away: the one that was kept. */
  mergedIntoOrganizerId?: string | null;
  /** Set on a kept host: every host merged into it. */
  mergedOrganizerIds?: string[];
  qualificationPolicy: {
    policyId: string;
    version: string;
    policyHash: string;
  } | null;
  name: string;
  city: string | null;
  market: string | null;
  marketLabel: string | null;
  eventTypes: string[];
  cohortIds: string[];
  /** Last reviewed import or correction that asserted cohort membership. */
  cohortMutationId?: string | null;
  searchTokens: string[];
  createdAt: string;
  updatedAt: string;
  updatedBy: string;
}

export interface SalesTask {
  schemaVersion: 1;
  classification: "sales_private";
  taskId: string;
  organizerId: string;
  contactId: string | null;
  revision: number;
  kind: SalesTaskKind;
  title: string;
  dueAt: string | null;
  ownerUid: string;
  status: SalesTaskStatus;
  /** The message this follow-up is for; it needs no reviewed person. */
  sentActivityId?: string;
  createdAt: string;
  updatedAt: string;
  updatedBy: string;
}

export interface SalesOpportunity {
  schemaVersion: 1;
  classification: "sales_private";
  opportunityId: string;
  organizerId: string;
  revision: number;
  motion: string;
  stage: SalesOpportunityStage;
  ownerUid: string;
  nextStep: string | null;
  nextStepAt: string | null;
  stageEnteredAt: string;
  createdAt: string;
  updatedAt: string;
  updatedBy: string;
}

export interface SalesActivity {
  schemaVersion: 1;
  classification: "sales_private";
  activityId: string;
  organizerId: string;
  opportunityId: string | null;
  type:
    | "note"
    | "reply"
    | "call"
    | "demo"
    | "pilot"
    | "correction"
    | "outreach_sent_manual"
    | "claim_requested"
    | "claim_approved"
    | "claim_rejected"
    | "demo_started"
    | "demo_completed"
    | "listing_approved";
  source?: {
    kind: "organizer_claim";
    claimRequestId: string;
    transitionId: string;
  } | {
    kind: "sales_demo";
    sessionId: string;
    blueprintId: string;
    blueprintRevision: number;
    invitationId: string;
  } | {
    kind: "supply_intake";
    requestId: string;
    approvalId: string;
    origin: "admin_nomination" | "sales_inbound_intent" |
      "message_nomination" | "discovery_run" | "none";
  };
  channel: "email" | "whatsapp" | "instagram_dm" | "other" | null;
  outcome: "actor_attested_sent" | null;
  providerConfirmed: false;
  occurredAt: string;
  recordedAt: string;
  note: string;
  actorUid: string;
  /** Set on a send confirmed from the outreach queue. */
  draftId?: string;
  recipientType?: "organizer_account" | "person";
  /** The follow-up a recorded message opened. */
  followUpTaskId?: string;
  /** Local date a message logged outside the queue counts against the cap. */
  newConversationDate?: string;
  /** Recorded on a later local date than it happened. */
  backfilled?: true;
  /** The assistant client that logged it; absent for an employee. */
  loggedByClientId?: string;
}

export interface SalesCustomField {
  schemaVersion: 1;
  classification: "sales_private";
  fieldId: string;
  label: string;
  normalizedLabel: string;
  type: "string" | "number" | "boolean" | "date" | "enum";
  recordType: "account";
  helpText: string | null;
  enumOptions: string[];
  revision: 1;
  createdAt: string;
  createdBy: string;
}

export type SalesReadAction =
  | CommercialRead
  | "hosts.search"
  | "hosts.get"
  | "tasks.list"
  | "opportunities.list"
  | "fields.list"
  | "receipts.get"
  | "intents.list"
  | "imports.list"
  | "imports.hosts"
  | "imports.preview"
  | "imports.compensation.preview"
  | "imports.history.preview"
  | "imports.history.list"
  | "imports.history.rows.list"
  | "contacts.list"
  | "evidence.list"
  | "evidenceProposals.list"
  | "outreach.status";
export type SalesMutationAction =
  | CommercialAction
  | "hosts.create"
  | "hosts.update"
  | "tasks.upsert"
  | "opportunities.upsert"
  | "activities.log"
  | "fields.create"
  | "fields.setValue"
  | "intents.link"
  | "imports.apply"
  | "imports.compensation.apply"
  | "imports.history.apply"
  | "contacts.upsert"
  | "evidence.add"
  | "evidence.propose"
  | "evidence.reviewProposal"
  | "accounts.setSuppression"
  | "hosts.settleDuplicate"
  | "contacts.setContactability"
  | "outreach.next"
  | "outreach.confirm"
  | "outreach.policy.save"
  | "outreach.templates.save"
  | "qualification.policy.save";

export interface SalesActionReceipt {
  schemaVersion: 1;
  classification: "sales_private";
  requestId: string;
  requestHash: string;
  action: SalesActionReceiptDocument["action"];
  actorUid: string;
  clientId: string | null;
  clientAuthUid: string | null;
  delegationId: string | null;
  organizerId: string | null;
  createdAt: string;
  result: unknown;
}
