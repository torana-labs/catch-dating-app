import type {ListingFormat} from "../../../shared/config/listingFormats";

export type SalesResearchStatus =
  | "new" | "needs_research" | "ready_for_review" | "qualified"
  | "benchmark_only" | "no_fit" | "archived";

export type SalesTaskStatus = "open" | "completed" | "cancelled";
export type SalesTaskKind = "research" | "reply" | "follow_up" | "demo" |
  "pilot" | "duplicate_review" | "opt_out" | "service_commitment";
export type SalesActivityType = "note" | "reply" | "call" | "demo" |
  "pilot" | "correction" | "outreach_sent_manual";

/** What the organizer has done, from growth facts Sales never edits. */
export type SalesLifecycleStage = "listed" | "claim_requested" | "claimed" |
  "hosted_event" | "paid_booking";
export interface SalesLifecycle {
  stage: SalesLifecycleStage;
  since: string | null;
}

export interface SalesAccountSummary {
  organizerId: string;
  name: string;
  city?: string | null;
  market?: string | null;
  marketLabel?: string | null;
  eventTypes?: string[];
  researchStatus: SalesResearchStatus;
  fitLabel?: string | null;
  stage?: string | null;
  lifecycle?: SalesLifecycle | null;
  assignedOwnerUid?: string | null;
  nextAction?: string | null;
  suppressionStatus?: SalesHoldStatus;
}

export interface SalesAccount {
  organizerId: string;
  revision: number;
  researchStatus: SalesResearchStatus;
  assignedOwnerUid?: string | null;
  summary?: string | null;
  nextAction?: string | null;
  suppressionStatus?: SalesHoldStatus;
}

/** Two records that are, or may be, one organizer. */
export interface SalesDuplicateLink {organizerId: string; name: string; revision: number}
export interface SalesDuplicateLinks {
  /** The host someone thinks this one repeats. */
  mayRepeat: SalesDuplicateLink | null;
  /** This host was merged away into it. */
  mergedInto: SalesDuplicateLink | null;
  /** The hosts merged into this one. */
  merged: SalesDuplicateLink[];
}
export type SalesDuplicateDecision = "different" | "merge" | "undo";
export interface SalesSettleDuplicateInput {
  organizerId: string;
  requestId: string;
  expectedRevision: number;
  otherOrganizerId: string;
  decision: SalesDuplicateDecision;
  reason: string;
}

export interface SalesOrganizerSummary {
  name: string;
  city?: string | null;
  market?: string | null;
  marketLabel?: string | null;
  eventTypes?: string[];
  appVisibility?: string | null;
  claimStatus?: string | null;
  lifecycle?: SalesLifecycle | null;
}

export interface SalesActivity {
  activityId: string;
  type: SalesActivityType;
  occurredAt: string;
  note: string;
  channel?: "email" | "whatsapp" | "instagram_dm" | "other" | null;
  outcome?: "actor_attested_sent" | null;
  providerConfirmed?: boolean;
}

export interface SalesTask {
  taskId: string;
  organizerId: string;
  kind: SalesTaskKind;
  title: string;
  dueAt: string | null;
  ownerUid: string;
  status: SalesTaskStatus;
  revision: number;
  contactId?: string | null;
  reason?: string | null;
}

export interface SalesOpportunity {
  opportunityId: string;
  organizerId: string;
  motion: string;
  stage: string;
  ownerUid: string;
  nextStep: string | null;
  nextStepAt: string | null;
  revision: number;
}

export interface SalesAccountDetail {
  account: SalesAccount;
  /** What the latest import said about the host. */
  imported?: {summary: string | null; instagramHandle: string | null; website: string | null; importedAt: string;
    /** The fit score its sheet gave it, or the scores a mapped import kept. */
    score?: Record<string, string | number | boolean | null> | null} | null;
  duplicate?: SalesDuplicateLinks | null;
  organizerSummary: SalesOrganizerSummary;
  activities: SalesActivity[];
  opportunities: SalesOpportunity[];
  tasks: SalesTask[];
  customValues?: SalesCustomFieldValue[];
}

export type SalesCustomFieldType = "string" | "number" | "boolean" | "date" | "enum";

export interface SalesContact {
  contactId: string;
  displayName: string;
  relationship: {
    revision: number;
    role: string;
    decisionInfluence: "unknown" | "decision_maker" | "influencer" | "operator";
    primary: boolean;
    contactabilityStatus: "unknown" | "draft_reviewed" | "held" | "suppressed";
    contactabilityReason?: string | null;
    draftReviewEvidenceId?: string | null;
    sendAuthority: false;
    endpoints?: SalesEndpoint[];
  };
}

/** One way to reach a person. The server stores each the way it recognizes a repeat. */
export interface SalesEndpoint {
  kind: "email" | "phone" | "instagram" | "website";
  value: string;
  verificationStatus: "unverified" | "verified";
  evidenceId?: string | null;
}

export type SalesHoldStatus = "clear" | "held" | "suppressed";

export interface SalesEvidence {
  evidenceId: string;
  organizerId: string;
  contactId: string | null;
  claimKey: "identity" | "recurrence" | "operation" | "stack" | "other";
  signalId: string | null;
  sourceType: "first_party" | "public_web" | "human_note" | "import_artifact";
  sourceRef: string;
  observedAt: string;
  validThrough: string | null;
  confidence: "high" | "medium" | "low";
  normalizedValue: string | null;
  excerpt: string | null;
}

/** A label the active qualification policy looks for on evidence of one kind. */
export interface SalesPolicySignal {
  claimKey: SalesEvidence["claimKey"];
  signalId: string;
  /** Evidence with this label puts the host on hold. */
  holds: boolean;
}

/** An email or phone a Sales import listed for this host that no contact here holds yet. */
export interface SalesImportedRoute {
  importRowId: string;
  kind: "email" | "phone";
  value: string;
  sourceId: string | null;
  importedAt: string | null;
}

export interface SalesContactInput {
  organizerId: string;
  requestId: string;
  contactId?: string;
  expectedRevision: number;
  linkExisting?: boolean;
  /** The import row the endpoint came from; the server records it as the contact's evidence. */
  importRowId?: string;
  contact: {displayName: string};
  relationship: Pick<SalesContact["relationship"],
    "role" | "decisionInfluence" | "primary" | "endpoints">;
}

export interface SalesEvidenceInput {
  organizerId: string;
  contactId?: string | null;
  requestId: string;
  claimKey: SalesEvidence["claimKey"];
  signalId?: string;
  sourceType: SalesEvidence["sourceType"];
  sourceRef: string;
  observedAt: string;
  validThrough?: string | null;
  confidence: SalesEvidence["confidence"];
  normalizedValue?: string | null;
  excerpt?: string | null;
}

export interface SalesImportPacket {
  sourceId: string;
  contentHash: string;
  mappingVersion: string;
  /** Create a private host, with no public page, for each row that matches none. */
  createMissing?: boolean;
  rows: Array<{sourceRowId: string; organizerId: string | null;
    name: string; researchStatus: SalesResearchStatus; summary?: string | null;
    originalScore?: Record<string, string | number | boolean | null> | null;
    originalCells?: Array<{column: string; value: string}>;
    identity?: SalesImportIdentity | null}>;
}

/** Identity cells for a row with no host ID; the server matches them to a host. */
export interface SalesImportIdentity {
  instagram?: string | null;
  website?: string | null;
  email?: string | null;
  phone?: string | null;
  city?: string | null;
  contact?: string | null;
}

export interface SalesImportPreview {
  previewHash: string;
  rows: Array<{sourceRowId: string; organizerId: string | null;
    disposition: "created" | "matched" | "duplicate" | "unresolved" | "rejected";
    reason: string; accountRevision: number | null;
    identityMethod?: "lead_index" | "organizer_match"; candidateIds?: string[]}>;
  counts: Record<string, number>;
  effectsApplied: false;
}

/** What each row of a whole file would do, batches applied in order. It can't be applied. */
export interface SalesImportForecast {
  scope: "whole_file";
  packetRowCount: number;
  counts: Record<string, number>;
  rows: Array<Pick<SalesImportPreview["rows"][number], "sourceRowId" | "disposition" | "reason">>;
  effectsApplied: false;
}

/** The rows of a whole file a forecast reads. */
export type SalesImportForecastInput = Pick<SalesImportPacket, "sourceId" | "contentHash" | "createMissing"> & {
  rows: Array<Pick<SalesImportPacket["rows"][number], "sourceRowId" | "organizerId" | "name" | "identity">>;
};

/** What an applied batch did. */
export interface SalesImportResult {
  importId: string;
  rows: SalesImportPreview["rows"];
  counts: Record<string, number>;
  effectsApplied: true;
}

/** An imported row with no host yet: a person adds contact details or dismisses it. */
export interface SalesHeldLead {
  importId: string;
  rowId: string;
  sourceId: string;
  sourceRowId: string;
  reason: string;
  /** Null for rows imported before the name was kept beside the file's cells. */
  name: string | null;
  city: string | null;
  summary: string | null;
  /** The file's own columns for this row, blanks left out. */
  cells: Array<{column: string; value: string}>;
  importedAt: string;
}

export interface SalesHeldLeadInput {
  importId: string;
  rowId: string;
  name: string;
  /** One of the preview's candidates, when a person picks it. */
  organizerId?: string;
  identity?: SalesImportIdentity;
}

export interface SalesHeldLeadPreview extends SalesImportPreview {
  /** Hosts this lead could be. A name alone never picks one. */
  candidates: Array<{organizerId: string; name: string; city: string | null}>;
}

/** One applied batch of a reviewed import. Batches of a file share a sourceId. */
export interface SalesImportBatch {
  importId: string;
  sourceId: string;
  rowCount: number;
  counts: Record<string, number>;
  appliedAt: string;
  appliedBy: string;
  /** One lead completed from the "Leads to check" list, not a batch of the file. */
  fromHeldLead?: true;
}

export interface SalesImportHost {
  importId: string;
  organizerId: string;
  name: string;
}

export interface SalesImportCompensationInput {
  importId: string;
  organizerId: string;
}

export interface SalesImportCompensationPreview extends
  SalesImportCompensationInput {
  mode: "archive_companion" | "remove_cohorts" | "blocked";
  blockers: string[];
  accountRevision: number | null;
  cohortIdsRemoved: string[];
  previewHash: string;
  alreadyCompensated: boolean;
}

export interface SalesImportCompensationResult extends
  SalesImportCompensationInput {
  status: "compensated" | "already_compensated";
  mode?: "archive_companion" | "remove_cohorts";
  cohortIdsRemoved?: string[];
  accountRevision?: number;
  receipt: {requestId: string; revision: number | null};
}

export interface SalesCustomFieldDefinition {
  fieldId: string;
  label: string;
  type: SalesCustomFieldType;
  recordType: "account";
  helpText?: string | null;
  enumOptions?: string[];
  revision: number;
}

export interface SalesCustomFieldValue {
  fieldId: string;
  value: string | number | boolean | null;
  revision: number;
}

export interface SalesCreateCustomFieldInput {
  requestId: string;
  field: Pick<SalesCustomFieldDefinition,
    "fieldId" | "label" | "type" | "recordType" | "helpText" | "enumOptions">;
}

export interface SalesSetCustomFieldValueInput {
  organizerId: string;
  requestId: string;
  expectedRevision: number;
  fieldId: string;
  value: string | number | boolean;
}

export interface SalesPage<T> {
  rows: T[];
  nextCursor: string | null;
}

export interface SalesListAccountsInput {
  limit?: 25 | 50;
  cursor?: string;
  query?: string;
  ownerUid?: string;
  researchStatus?: SalesResearchStatus;
}

export interface SalesListTasksInput {
  limit?: 25 | 50;
  cursor?: string;
  status?: SalesTaskStatus;
  ownerUid?: string;
}

export interface SalesListOpportunitiesInput {
  limit?: number;
  cursor?: string;
  stage?: string;
  ownerUid?: string;
}

export type SalesInboundStatus = "needs_identity_review" | "linked" | "dismissed";

export interface SalesInboundIntent {
  source?: "website" | "partner" | "meta_lead_ad";
  intentId: string;
  revision: number;
  status: SalesInboundStatus;
  fullName: string;
  city: string | null;
  createdAt: string;
  organizerId: string | null;
  evidenceStatus: "self_reported";
  hostApplication: Record<string, unknown> | null;
}

export interface SalesListInboundIntentsInput {
  limit?: number;
  cursor?: string;
  status?: SalesInboundStatus;
}

export interface SalesLinkInboundIntentInput {
  intentId: string;
  organizerId: string;
  requestId: string;
  expectedRevision: number;
}

export interface SalesUpdateAccountInput {
  organizerId: string;
  requestId: string;
  expectedRevision: number;
  patch: Partial<Pick<SalesAccount,
    "researchStatus" | "assignedOwnerUid" | "summary" | "nextAction">>;
}

export interface SalesUpsertTaskInput {
  organizerId: string;
  taskId?: string;
  requestId: string;
  expectedRevision: number;
  task: Pick<SalesTask, "kind" | "title" | "dueAt" | "ownerUid" | "status"> &
    {contactId?: string | null};
}

export interface SalesUpsertOpportunityInput {
  financeAttestationId?: string;
  transitionReason?: string;
  organizerId: string;
  opportunityId?: string;
  requestId: string;
  expectedRevision: number;
  fields: Pick<SalesOpportunity,
    "motion" | "stage" | "ownerUid" | "nextStep" | "nextStepAt">;
}

export interface SalesRecordActivityInput {
  organizerId: string;
  requestId: string;
  type: SalesActivityType;
  occurredAt: string;
  note: string;
  opportunityId?: string;
  channel?: "email" | "whatsapp" | "instagram_dm" | "other";
  attestation?: "sent_elsewhere_by_actor";
}

export interface SalesCreateAccountInput {
  organizerId: string;
  requestId: string;
}

/** A new organizer for Supply Intake; a name, a link, or both. */
export interface SalesNominateOrganizerInput {
  requestId: string;
  name: string | null;
  market: string;
  urls: string[];
  notes: string | null;
  categories: string[];
  /** The formats the organizer runs (at least one; never nightlife). */
  formats: ListingFormat[];
}

export interface SalesNomination {
  requestId: string;
  created: boolean;
  status: "queued";
}

export interface SalesSetAccountSuppressionInput {
  organizerId: string;
  requestId: string;
  expectedRevision: number;
  status: "clear" | "held" | "suppressed";
  reason: string;
}

export interface SalesSetContactabilityInput {
  organizerId: string;
  contactId: string;
  requestId: string;
  expectedRevision: number;
  status: SalesContact["relationship"]["contactabilityStatus"];
  reason: string;
  evidenceId?: string;
}

export interface SalesEvidenceProposal {
  proposalId: string;
  organizerId: string;
  revision: number;
  status: "pending" | "accepted" | "rejected";
  evidence: Omit<SalesEvidenceInput, "requestId">;
  createdAt: string;
  clientId: string | null;
  reviewReason: string | null;
}
export interface SalesReviewEvidenceProposalInput {
  organizerId: string;
  proposalId: string;
  requestId: string;
  expectedRevision: number;
  decision: "accept" | "reject";
  reason: string;
  /** The label for accepted evidence; absent keeps the suggested one, null removes it. */
  signalId?: string | null;
}
