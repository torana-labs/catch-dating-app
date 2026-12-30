import type {AdminBuildSalesOutreachInputResponse} from
  "../../../generated/contracts/adminBuildSalesOutreachInputResponse";
import type {DraftSourceRequest, DraftArtifact, DraftJob} from "../../../shared/domain/salesOutreach";
export type {DraftSourceRequest, DraftArtifact, DraftJob} from "../../../shared/domain/salesOutreach";
export type DraftFacts = AdminBuildSalesOutreachInputResponse;
import type {SalesAccountDetail, SalesContact, SalesEvidence,
  SalesPage} from "./salesTypes";

export type EvidenceClaim = "identity" | "recurrence" | "operation" |
  "stack" | "other";
export interface IntelligenceFactor {
  id: string; weight: number; claimKeys: EvidenceClaim[]; maxAgeDays: number;
}
export interface IntelligencePolicy {
  policyId: string; version: string; revision: number;
  status: "active" | "paused"; factors: IntelligenceFactor[];
  priorityBands: {high: number; medium: number};
  promptVersion: string; playbookVersion: string;
}
export interface FactorAssessment {
  assessmentId: string; organizerId: string; factorId: string;
  revision: number; state: "known" | "unknown" | "disputed";
  value: number | null; evidenceIds: string[]; reason: string | null;
  reviewedAt: string; reviewerUid: string;
}
export interface ApprovedClause {
  clauseId: string; organizerId: string; revision: number;
  kind: "observation" | "capability" | "reference" | "cta";
  text: string; state: "draft" | "approved" | "withdrawn";
  evidenceIds: string[]; validUntil: string;
  permission: "not_required" | "private_mention" | "withdrawn";
  reviewedAt: string | null;
  partnerCitations?: Array<{evidenceId: string; sourceHash: string}>;
  partnerCitationOptions?: Array<{evidenceId: string; sourceHash: string;
    sourceRef: string; observedAt: string; validThrough: string | null;
    excerpt: string | null; confidence: "high" | "medium" | "low"}>;
}
export interface IntelligenceCatalog {
  policy: IntelligencePolicy | null;
  assessments: FactorAssessment[];
  clauses: ApprovedClause[];
  evaluatedAt: string;
}
export interface ScoreSnapshot {
  status: "complete" | "needs_research" | "review_required";
  score: number | null; priority: "high" | "medium" | "low" | "unranked";
  policyVersion: string; evaluatedAt: string;
  factors: Array<{factorId: string; state: FactorAssessment["state"];
    value: number | null; evidenceIds: string[]; reason: string | null}>;
}

/** Why a message has no tracked link: its words already link to the site, or the link wouldn't fit. */
export type SalesLinkNotice = "untracked_link_in_text" | "too_long";

/** Recorded opens of the link we sent. None of them says who opened it. */
export interface SalesLinkOpens {
  /** After the confirmed send, and nothing marks them as automatic. */
  person: number;
  /** Previews, mail scanners and prefetches. */
  automatic: number;
  unclear: number;
  beforeSent: number;
  lastPersonAt: string | null;
  /** The link reached its limit, so later opens weren't recorded. */
  capped: boolean;
}

export interface DraftSummary {
  draftId: string; contactId: string; opportunityId: string;
  subject: string | null; status: "pending_review" | "approved" | "rejected";
  contentHash: string; createdAt: string; reviewedAt: string | null;
  /** Absent from a server that doesn't report links yet. */
  link?: string | null; linkNotice?: SalesLinkNotice | null; linkOpens?: SalesLinkOpens | null;
}

export interface DraftDetail {
  draftId: string; draft: DraftArtifact;
  /** The whole message as it is sent, link included. */
  sendText: string;
  status: DraftSummary["status"];
  reviewedAt: string | null; reviewedBy: string | null;
  /** Why a reviewer sent it back. */
  reviewReason?: string | null;
  sendAuthority: false;
}

export interface MutationResult {
  draftId: string; exactContentHash: string; sendAuthority: false;
  providerConfirmed: false;
}
export interface IntelligenceApi {
  catalog(organizerId: string): Promise<IntelligenceCatalog>;
  score(organizerId: string): Promise<{snapshot: ScoreSnapshot}>;
  account(organizerId: string): Promise<SalesAccountDetail>;
  contacts(organizerId: string, cursor?: string): Promise<SalesPage<SalesContact>>;
  evidence(organizerId: string, cursor?: string): Promise<SalesPage<SalesEvidence>>;
  drafts(organizerId: string): Promise<{rows: DraftSummary[]}>;
  draft(draftId: string): Promise<DraftDetail>;
  job(requestId: string): Promise<DraftJob>;
  assess(input: {requestId: string; organizerId: string; factorId: string;
    expectedRevision: number; state: FactorAssessment["state"];
    value: number | null; evidenceIds: string[]; reason: string | null}):
    Promise<{assessment: FactorAssessment}>;
  savePolicy(input: {requestId: string; expectedRevision: number;
    policy: Omit<IntelligencePolicy, "revision">}):
    Promise<{policy: IntelligencePolicy}>;
  saveClause(input: {requestId: string; clauseId: string; organizerId: string;
    expectedRevision: number; kind: ApprovedClause["kind"]; text: string;
    evidenceIds: string[]; validUntil: string;
    permission: ApprovedClause["permission"]}):
    Promise<{clause: ApprovedClause}>;
  reviewClause(input: {requestId: string; clauseId: string;
    expectedRevision: number; decision: "approve" | "withdraw";
    partnerCitations?: Array<{evidenceId: string; sourceHash: string}>}):
    Promise<{clause: ApprovedClause}>;
  /** The facts and approved wording a draft would be written from; refused when this host can't be drafted for. */
  draftFacts(sourceRequest: DraftSourceRequest): Promise<DraftFacts>;
  generate(input: {requestId: string; sourceRequest: DraftSourceRequest}):
    Promise<{status: "running" | "completed" | "failed";
      result?: {draftId: string; contentHash: string} | null;
      retryAfterSeconds?: number; idempotentReplay?: boolean; failure?: string}>;
  copy(input: {requestId: string; draftId: string;
    expectedContentHash: string}):
    Promise<MutationResult & {subject: string | null; text: string;
      copiedAt: string}>;
}
