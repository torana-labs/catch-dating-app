import {loadAdminCallableValidators} from
  "../../../generated/validators/adminCallableValidators";
import {httpsCallable} from "firebase/functions";
import {functions} from "../../../shared/api/firebaseFunctions";
import {dataMode} from "../../../shared/api/dataMode";
import {listOrganizerDetails, loadOrganizerDetails} from "../../../shared/api/adminApi";
import type {AdminOrganizerListRow} from "../../../shared/types/adminTypes";
import type {
  SalesAccount, SalesAccountDetail, SalesAccountSummary, SalesActivity,
  SalesCreateAccountInput, SalesCreateCustomFieldInput, SalesCustomFieldDefinition,
  SalesCustomFieldValue, SalesInboundIntent, SalesLinkInboundIntentInput,
  SalesListAccountsInput,
  SalesListInboundIntentsInput, SalesListOpportunitiesInput, SalesListTasksInput,
  SalesNominateOrganizerInput, SalesNomination, SalesOpportunity, SalesPage,
  SalesRecordActivityInput, SalesSetCustomFieldValueInput,
  SalesTask, SalesUpdateAccountInput,
  SalesUpsertOpportunityInput, SalesUpsertTaskInput,
  SalesContact, SalesContactInput, SalesEvidence, SalesEvidenceInput,
  SalesImportPacket, SalesImportPreview, SalesSetAccountSuppressionInput, SalesSettleDuplicateInput,
  SalesImportBatch, SalesImportCompensationInput, SalesImportCompensationPreview,
  SalesHeldLead, SalesHeldLeadInput, SalesHeldLeadPreview, SalesImportForecast, SalesImportForecastInput,
  SalesImportHost, SalesImportResult,
  SalesImportCompensationResult,
  SalesSetContactabilityInput, SalesEvidenceProposal, SalesReviewEvidenceProposalInput, SalesImportedRoute,
  SalesPolicySignal} from "./salesTypes";

type MutationReceipt = {requestId: string; revision: number};

async function call<Request extends object, Response>(name: string, payload: Request): Promise<Response> {
  // Firebase encodes undefined object fields as null. Optional request fields
  // must remain absent; explicit null values still represent intentional clears.
  const request = Object.fromEntries(
    Object.entries(payload).filter(([, value]) => value !== undefined)
  ) as Request;
  const {validateAdminCallableRequest, validateAdminCallableResponse} =
    await loadAdminCallableValidators(name);
  validateAdminCallableRequest(name, request);
  return httpsCallable<Request, Response>(functions, name)(request).then(
    (result) => {
      validateAdminCallableResponse(name, result.data);
      return result.data;
    }
  );
}

const sampleNames = [
  ["Quayside Supper Club", "Mumbai", "social"],
  ["Northside Walks", "Delhi", "walks"],
  ["The Saffron Table", "Bengaluru", "dinners"],
  ["Meetup Circle", "Pune", "community"],
  ["City Stories", "Hyderabad", "culture"],
  ["Mango Grove Events", "Jaipur", "music"],
  ["Blue Door Collective", "Chennai", "workshops"],
  ["Weekend Assembly", "Kolkata", "social"],
  ["Common Ground", "Ahmedabad", "community"],
  ["Seaside Sessions", "Goa", "music"],
] as const;

const sampleDetails = new Map<string, SalesAccountDetail>(sampleNames.map(
  ([name, city, eventType], index) => {
    const organizerId = `sample-sales-${index + 1}`;
    const researchStatus = index < 3 ? "qualified" :
      index < 6 ? "needs_research" : "ready_for_review";
    return [organizerId, {
      account: {
        organizerId, revision: 1, researchStatus,
        assignedOwnerUid: index % 2 ? "sample-colleague" : "sample-owner",
        summary: `${name} runs ${eventType} events in ${city}. This is sample research for workspace review.`,
        nextAction: index < 4 ? "Confirm the next event and workflow" :
          "Review the organizer's current process",
      },
      organizerSummary: {
        name, city, market: "India", eventTypes: [eventType],
        appVisibility: "hidden", claimStatus: "unclaimed",
      },
      activities: [],
      tasks: index < 5 ? [{
        taskId: `sample-task-${index + 1}`, organizerId, kind: "follow_up",
        title: "Review research and agree a next step",
        dueAt: new Date(Date.now() + (index - 2) * 86_400_000).toISOString(),
        ownerUid: index % 2 ? "sample-colleague" : "sample-owner",
        status: "open", revision: 1,
      }] : [],
      opportunities: index < 4 ? [{
        opportunityId: `sample-opportunity-${index + 1}`, organizerId,
        motion: "first_workflow_pilot", stage: "new_enquiry",
        ownerUid: index % 2 ? "sample-colleague" : "sample-owner",
        nextStep: "Confirm the next event", nextStepAt: new Date(
          Date.now() + 3 * 86_400_000
        ).toISOString(), revision: 1,
      }] : [],
      customValues: [],
    }];
  }
));

const [sampleKept, sampleRepeat] = [sampleDetails.get("sample-sales-1"), sampleDetails.get("sample-sales-6")];
if (sampleKept && sampleRepeat) {
  sampleRepeat.duplicate = {mergedInto: null, merged: [],
    mayRepeat: {organizerId: "sample-sales-1", name: sampleKept.organizerSummary.name, revision: 1}};
}

const sampleReceipts = new Map<string, unknown>();
const sampleCustomFields: SalesCustomFieldDefinition[] = [
  {fieldId: "sales.ticket_platform_today", label: "Ticket platform today", type: "enum", recordType: "account",
    enumOptions: ["Luma", "BookMyShow", "UPI", "Other"], revision: 1},
  {fieldId: "sales.events_a_month", label: "Events a month", type: "number", recordType: "account",
    helpText: "how many they run, roughly", revision: 1},
  {fieldId: "sales.who_decides", label: "Who decides", type: "string", recordType: "account",
    helpText: "the person who says yes", revision: 1},
];
const sampleHostIds = [...sampleDetails.keys()];
const sampleContacts = new Map<string, SalesContact[]>(sampleHostIds.slice(0, 3).map((organizerId) => [organizerId, [{
  contactId: `${organizerId}-founder`, displayName: "Kavya Rao", relationship: {revision: 1, role: "Founder", decisionInfluence: "decision_maker",
    primary: true, contactabilityStatus: "unknown", contactabilityReason: null, draftReviewEvidenceId: null, sendAuthority: false,
    endpoints: [{kind: "email", value: "kavya@example.com", verificationStatus: "unverified"}]},
}]]));
const sampleEvidence = new Map<string, SalesEvidence[]>(sampleHostIds.slice(0, 3).map((organizerId) => [organizerId, [{
  evidenceId: `${organizerId}-founder-evidence`, organizerId, contactId: `${organizerId}-founder`, claimKey: "identity", sourceType: "public_web",
  sourceRef: "https://example.com/about", observedAt: "2026-10-28T09:00:00.000Z", confidence: "high", normalizedValue: "Kavya Rao runs the events",
} as SalesEvidence, {
  evidenceId: `${organizerId}-terms-evidence`, organizerId, contactId: null, claimKey: "operation", sourceType: "first_party",
  sourceRef: "Email from the host agreeing terms", observedAt: "2026-10-30T09:00:00.000Z", confidence: "high", normalizedValue: "The host agreed the terms",
} as SalesEvidence]]));
const sampleProposals = new Map<string, SalesEvidenceProposal[]>([...sampleDetails.keys()].slice(0, 3).map((organizerId, index) => [organizerId, [{
  proposalId: `sample-proposal-${index + 1}`, organizerId, revision: 1, status: "pending", clientId: "sample-assistant",
  createdAt: "2026-10-30T09:00:00.000Z", reviewReason: null,
  evidence: {organizerId, claimKey: "recurrence", sourceType: "public_web", sourceRef: "https://example.test/events",
    observedAt: "2026-10-29T09:00:00.000Z", confidence: "medium", normalizedValue: "About four events a month",
    excerpt: "Every week, somewhere new."},
}]]));

function sampleDetail(organizerId: string): SalesAccountDetail {
  const detail = sampleDetails.get(organizerId);
  if (!detail) throw new Error("Host was not found in this sample workspace.");
  return detail;
}

function replayOrStore<T>(requestId: string, create: () => T): T {
  if (sampleReceipts.has(requestId)) return sampleReceipts.get(requestId) as T;
  const result = create();
  sampleReceipts.set(requestId, result);
  return result;
}

function pageRows<T>(rows: T[], cursor: string | undefined, limit: number): SalesPage<T> {
  const offset = cursor ? Number(cursor) : 0;
  if (!Number.isInteger(offset) || offset < 0) throw new Error("Invalid page cursor.");
  const page = rows.slice(offset, offset + limit);
  return {rows: page, nextCursor: offset + limit < rows.length ?
    String(offset + limit) : null};
}

export async function listSalesAccounts(
  input: SalesListAccountsInput
): Promise<SalesPage<SalesAccountSummary>> {
  if (dataMode() !== "sample") {
    return call("adminListSalesAccounts", input);
  }
  const query = input.query?.trim().toLocaleLowerCase() ?? "";
  const rows = [...sampleDetails.values()].map((detail): SalesAccountSummary => ({
    organizerId: detail.account.organizerId,
    name: detail.organizerSummary.name,
    city: detail.organizerSummary.city,
    market: detail.organizerSummary.market,
    marketLabel: detail.organizerSummary.marketLabel,
    eventTypes: detail.organizerSummary.eventTypes,
    researchStatus: detail.account.researchStatus,
    fitLabel: detail.account.researchStatus === "qualified" ? "Strong fit" : null,
    stage: detail.opportunities[0]?.stage ?? null,
    assignedOwnerUid: detail.account.assignedOwnerUid,
    nextAction: detail.account.nextAction,
  })).filter((row) =>
    (!query || [row.name, row.city, row.market, row.organizerId]
      .filter((value): value is string => Boolean(value))
      .flatMap((value) => value.toLocaleLowerCase().split(/[^a-z0-9]+/u))
      .includes(query)) &&
    (!input.ownerUid || row.assignedOwnerUid === input.ownerUid) &&
    (!input.researchStatus || row.researchStatus === input.researchStatus)
  ).sort((a, b) => a.organizerId.localeCompare(b.organizerId));
  return pageRows(rows, input.cursor, input.limit ?? 25);
}

export async function searchCanonicalOrganizers(query: string): Promise<AdminOrganizerListRow[]> {
  const response = await listOrganizerDetails({query, limit: 25});
  return response.rows;
}

export async function getCanonicalOrganizerName(organizerId: string): Promise<string | null> {
  const response = await loadOrganizerDetails({organizerId});
  return response.organizer.name ?? null;
}

export async function getSalesAccount(organizerId: string): Promise<SalesAccountDetail> {
  if (dataMode() !== "sample") {
    return call("adminGetSalesAccount", {organizerId});
  }
  return structuredClone(sampleDetail(organizerId));
}

export async function listSalesTasks(
  input: SalesListTasksInput
): Promise<SalesPage<SalesTask>> {
  if (dataMode() !== "sample") return call("adminListSalesTasks", input);
  const rows = [...sampleDetails.values()].flatMap((detail) => detail.tasks)
    .filter((task) => (!input.status || task.status === input.status) &&
      (!input.ownerUid || task.ownerUid === input.ownerUid))
    .sort((a, b) => (a.dueAt ?? "").localeCompare(b.dueAt ?? "") ||
      a.taskId.localeCompare(b.taskId));
  return pageRows(rows, input.cursor, input.limit ?? 25);
}

export async function listSalesOpportunities(
  input: SalesListOpportunitiesInput
): Promise<SalesPage<SalesOpportunity>> {
  if (dataMode() !== "sample") return call("adminListSalesOpportunities", input);
  const rows = [...sampleDetails.values()].flatMap((detail) => detail.opportunities)
    .filter((item) => (!input.stage || item.stage === input.stage) &&
      (!input.ownerUid || item.ownerUid === input.ownerUid))
    .sort((a, b) => (a.nextStepAt ?? "").localeCompare(b.nextStepAt ?? "") ||
      a.opportunityId.localeCompare(b.opportunityId));
  return pageRows(rows, input.cursor, input.limit ?? 25);
}

export async function listSalesCustomFields(): Promise<{
  rows: SalesCustomFieldDefinition[];
}> {
  if (dataMode() !== "sample") return call("adminListSalesCustomFields", {});
  return {rows: structuredClone(sampleCustomFields)};
}

export async function createSalesCustomField(input: SalesCreateCustomFieldInput): Promise<{
  field: SalesCustomFieldDefinition; receipt: MutationReceipt;
}> {
  if (dataMode() !== "sample") return call("adminCreateSalesCustomField", input);
  return replayOrStore(input.requestId, () => {
    if (sampleCustomFields.some((field) => field.fieldId === input.field.fieldId)) {
      throw new Error("A field with this name already exists. Review existing fields first.");
    }
    const field: SalesCustomFieldDefinition = {...input.field, revision: 1};
    sampleCustomFields.push(field);
    return {field, receipt: {requestId: input.requestId, revision: 1}};
  });
}

export async function setSalesCustomFieldValue(
  input: SalesSetCustomFieldValueInput
): Promise<{organizerId: string; fieldId: string; value: unknown;
  revision: number; receipt: MutationReceipt}> {
  if (dataMode() !== "sample") return call("adminSetSalesCustomFieldValue", input);
  return replayOrStore(input.requestId, () => {
    const detail = sampleDetail(input.organizerId);
    const current = detail.customValues?.find((item) => item.fieldId === input.fieldId);
    if ((current?.revision ?? 0) !== input.expectedRevision) {
      throw new Error("Someone updated this field. Reload before saving.");
    }
    const value: SalesCustomFieldValue = {fieldId: input.fieldId,
      value: input.value, revision: input.expectedRevision + 1};
    detail.customValues = [...(detail.customValues ?? []).filter((item) =>
      item.fieldId !== input.fieldId), value];
    return {organizerId: input.organizerId, fieldId: input.fieldId,
      value: input.value, revision: value.revision,
      receipt: {requestId: input.requestId, revision: value.revision}};
  });
}

export async function updateSalesAccount(input: SalesUpdateAccountInput): Promise<{
  account: SalesAccount; receipt: MutationReceipt;
}> {
  if (dataMode() !== "sample") return call("adminUpdateSalesAccount", input);
  return replayOrStore(input.requestId, () => {
    const detail = sampleDetail(input.organizerId);
    if (detail.account.revision !== input.expectedRevision) {
      throw new Error("Someone updated this host. Reload and compare changes before saving.");
    }
    detail.account = {...detail.account, ...input.patch,
      revision: detail.account.revision + 1};
    return {account: structuredClone(detail.account), receipt: {
      requestId: input.requestId, revision: detail.account.revision,
    }};
  });
}

export async function createSalesAccount(input: SalesCreateAccountInput): Promise<{
  account: SalesAccount; receipt: MutationReceipt;
}> {
  if (dataMode() !== "sample") return call("adminCreateSalesAccount", input);
  return replayOrStore(input.requestId, () => {
    if (sampleDetails.has(input.organizerId)) {
      throw new Error("This organizer already has a Sales record.");
    }
    const account: SalesAccount = {organizerId: input.organizerId, revision: 1,
      researchStatus: "new", assignedOwnerUid: "sample-owner", summary: null,
      nextAction: null};
    sampleDetails.set(input.organizerId, {
      account, organizerSummary: {name: input.organizerId,
        city: null, market: null, eventTypes: [], appVisibility: "hidden",
        claimStatus: "unclaimed"},
      tasks: [], opportunities: [], activities: [], customValues: [],
    });
    return {account, receipt: {requestId: input.requestId, revision: 1}};
  });
}

/** Queues the organizer for Supply Intake; staff review the listing it builds. */
export async function nominateSalesOrganizer(
  input: SalesNominateOrganizerInput
): Promise<SalesNomination> {
  if (dataMode() !== "sample") return call("adminNominateOrganizer", input);
  return replayOrStore(input.requestId, () => ({
    requestId: `nom-${"0".repeat(40)}`, created: true, status: "queued" as const,
  }));
}

export async function upsertSalesTask(input: SalesUpsertTaskInput): Promise<{
  task: SalesTask; receipt: MutationReceipt;
}> {
  if (dataMode() !== "sample") return call("adminUpsertSalesTask", input);
  return replayOrStore(input.requestId, () => {
    const detail = sampleDetail(input.organizerId);
    const current = detail.tasks.find((task) => task.taskId === input.taskId);
    if (current && current.revision !== input.expectedRevision) {
      throw new Error("Someone updated this task. Reload before saving.");
    }
    const task: SalesTask = {
      taskId: current?.taskId ?? crypto.randomUUID(),
      organizerId: input.organizerId, ...input.task,
      revision: (current?.revision ?? 0) + 1,
    };
    detail.tasks = current ? detail.tasks.map((row) =>
      row.taskId === task.taskId ? task : row) : [...detail.tasks, task];
    return {task, receipt: {requestId: input.requestId, revision: task.revision}};
  });
}

export async function recordSalesActivity(input: SalesRecordActivityInput): Promise<{
  activity: SalesActivity; receipt: MutationReceipt;
  /** For a reply: the follow-ups it closed and where the deal now stands. */
  closedTaskIds?: string[]; opportunityStage?: string | null;
  /** For a message sent elsewhere: its follow-up, and whether it used one of today's new conversations. */
  followUpDueAt?: string | null; countsTowardDailyLimit?: boolean;
  /** The same message or reply was on record, so nothing changed. */
  alreadyRecorded?: boolean;
}> {
  if (dataMode() !== "sample") return call("adminRecordSalesActivity", input);
  return replayOrStore(input.requestId, () => {
    const detail = sampleDetail(input.organizerId);
    const activity: SalesActivity = {
      activityId: crypto.randomUUID(), type: input.type,
      occurredAt: input.occurredAt, note: input.note,
      channel: input.channel ?? null,
      outcome: input.type === "outreach_sent_manual" ? "actor_attested_sent" : null,
      providerConfirmed: false,
    };
    detail.activities.unshift(activity);
    return {activity, receipt: {requestId: input.requestId, revision: 1}};
  });
}

export async function upsertSalesOpportunity(
  input: SalesUpsertOpportunityInput
): Promise<{opportunity: SalesOpportunity; receipt: MutationReceipt}> {
  if (dataMode() !== "sample") return call("adminUpsertSalesOpportunity", input);
  return replayOrStore(input.requestId, () => {
    const detail = sampleDetail(input.organizerId);
    const current = detail.opportunities.find((item) =>
      item.opportunityId === input.opportunityId);
    if (current && current.revision !== input.expectedRevision) {
      throw new Error("Someone updated this opportunity. Reload before saving.");
    }
    const opportunity: SalesOpportunity = {
      opportunityId: current?.opportunityId ?? crypto.randomUUID(),
      organizerId: input.organizerId, ...input.fields,
      revision: (current?.revision ?? 0) + 1,
    };
    detail.opportunities = current ? detail.opportunities.map((item) =>
      item.opportunityId === opportunity.opportunityId ? opportunity : item) :
      [...detail.opportunities, opportunity];
    return {opportunity, receipt: {requestId: input.requestId,
      revision: opportunity.revision}};
  });
}

export async function listSalesContacts(organizerId: string, cursor?: string):
Promise<SalesPage<SalesContact> & {importedRoutes?: SalesImportedRoute[]}> {
  if (dataMode() !== "sample") return call("adminListSalesContacts", {
    organizerId, limit: 25, cursor,
  });
  return pageRows(structuredClone(sampleContacts.get(organizerId) ?? []), cursor, 25);
}

export async function listSalesEvidence(organizerId: string, cursor?: string):
Promise<SalesPage<SalesEvidence> & {signals?: SalesPolicySignal[]}> {
  if (dataMode() !== "sample") return call("adminListSalesEvidence", {
    organizerId, limit: 25, cursor,
  });
  return pageRows(structuredClone(sampleEvidence.get(organizerId) ?? []), cursor, 25);
}

export async function upsertSalesContact(input: SalesContactInput): Promise<{
  contact: {contactId: string; displayName: string};
  relationship: SalesContact["relationship"]; receipt: MutationReceipt;
}> {
  if (dataMode() !== "sample") return call("adminUpsertSalesContact", input);
  return replayOrStore(input.requestId, () => {
    sampleDetail(input.organizerId);
    const rows = sampleContacts.get(input.organizerId) ?? [];
    const current = rows.find((item) => item.contactId === input.contactId);
    if ((current?.relationship.revision ?? 0) !== input.expectedRevision) {
      throw new Error("Contact relationship changed since review.");
    }
    const contactId = current?.contactId ?? crypto.randomUUID();
    const relationship: SalesContact["relationship"] = {
      ...input.relationship, revision: input.expectedRevision + 1,
      contactabilityStatus: current?.relationship.contactabilityStatus ?? "unknown",
      contactabilityReason: current?.relationship.contactabilityReason ?? null,
      draftReviewEvidenceId: current?.relationship.draftReviewEvidenceId ?? null,
      sendAuthority: false,
    };
    const row = {contactId, displayName: input.contact.displayName, relationship};
    sampleContacts.set(input.organizerId, [...rows.filter((item) =>
      item.contactId !== contactId), row]);
    return {contact: {contactId, displayName: row.displayName}, relationship,
      receipt: {requestId: input.requestId, revision: relationship.revision}};
  });
}

export async function addSalesEvidence(input: SalesEvidenceInput): Promise<{
  evidence: SalesEvidence; receipt: MutationReceipt;
}> {
  if (dataMode() !== "sample") return call("adminAddSalesEvidence", input);
  return replayOrStore(input.requestId, () => {
    sampleDetail(input.organizerId);
    if (input.contactId && !(sampleContacts.get(input.organizerId) ?? [])
      .some((row) => row.contactId === input.contactId)) {
      throw new Error("Contact evidence requires an existing relationship.");
    }
    const evidence: SalesEvidence = {
      evidenceId: crypto.randomUUID(), organizerId: input.organizerId,
      contactId: input.contactId ?? null, claimKey: input.claimKey,
      signalId: input.signalId ?? null, sourceType: input.sourceType,
      sourceRef: input.sourceRef, observedAt: input.observedAt,
      validThrough: input.validThrough ?? null, confidence: input.confidence,
      normalizedValue: input.normalizedValue ?? null, excerpt: input.excerpt ?? null,
    };
    sampleEvidence.set(input.organizerId, [evidence,
      ...(sampleEvidence.get(input.organizerId) ?? [])]);
    return {evidence, receipt: {requestId: input.requestId, revision: 1}};
  });
}

export async function setSalesAccountSuppression(
  input: SalesSetAccountSuppressionInput
): Promise<{account: SalesAccount; decision: unknown; receipt: MutationReceipt}> {
  if (dataMode() !== "sample") return call("adminSetSalesAccountSuppression", input);
  return replayOrStore(input.requestId, () => {
    const detail = sampleDetail(input.organizerId);
    if (detail.account.revision !== input.expectedRevision) {
      throw new Error("Account changed since review.");
    }
    detail.account = {...detail.account, suppressionStatus: input.status,
      revision: detail.account.revision + 1};
    return {account: structuredClone(detail.account), decision: {reason: input.reason},
      receipt: {requestId: input.requestId, revision: detail.account.revision}};
  });
}

/** Merges this host into another, takes a merge back, or records that two hosts differ. */
export async function settleSalesDuplicate(input: SalesSettleDuplicateInput): Promise<{account: SalesAccount}> {
  if (dataMode() !== "sample") return call("adminSettleSalesDuplicate", input);
  return replayOrStore(input.requestId, () => {
    const [detail, other] = [sampleDetail(input.organizerId), sampleDetail(input.otherOrganizerId)];
    if (detail.account.revision !== input.expectedRevision) throw new Error("Account changed since review.");
    const link = ({account, organizerSummary}: SalesAccountDetail) =>
      ({organizerId: account.organizerId, name: organizerSummary.name, revision: account.revision});
    const merged = (other.duplicate?.merged ?? []).filter((row) => row.organizerId !== input.organizerId);
    if (input.decision === "merge") {
      detail.duplicate = {mayRepeat: null, mergedInto: link(other), merged: detail.duplicate?.merged ?? []};
      other.duplicate = {mayRepeat: null, mergedInto: null, merged: [...merged, link(detail)]};
    } else {
      detail.duplicate = null;
      if (input.decision === "undo") other.duplicate = merged.length ? {mayRepeat: null, mergedInto: null, merged} : null;
    }
    detail.account = {...detail.account, revision: detail.account.revision + 1,
      ...(input.decision === "different" ? {} : {researchStatus: input.decision === "merge" ? "archived" as const : "needs_research" as const})};
    return {account: structuredClone(detail.account)};
  });
}

export async function setSalesContactability(
  input: SalesSetContactabilityInput
): Promise<{relationship: SalesContact["relationship"];
  decision: unknown; receipt: MutationReceipt}> {
  if (dataMode() !== "sample") return call("adminSetSalesContactability", input);
  return replayOrStore(input.requestId, () => {
    const rows = sampleContacts.get(input.organizerId) ?? [];
    const current = rows.find((row) => row.contactId === input.contactId);
    if (!current) throw new Error("Contact was not found.");
    if (current.relationship.revision !== input.expectedRevision) {
      throw new Error("Contact relationship changed since review.");
    }
    if (input.status === "draft_reviewed" && !(sampleEvidence.get(input.organizerId) ?? [])
      .some((row) => row.evidenceId === input.evidenceId &&
        row.contactId === input.contactId)) {
      throw new Error("Reviewed contact evidence is required.");
    }
    const relationship: SalesContact["relationship"] = {
      ...current.relationship, revision: current.relationship.revision + 1,
      contactabilityStatus: input.status, contactabilityReason: input.reason,
      draftReviewEvidenceId: input.status === "draft_reviewed" ? input.evidenceId : null,
      sendAuthority: false,
    };
    sampleContacts.set(input.organizerId, rows.map((row) =>
      row.contactId === input.contactId ? {...row, relationship} : row));
    return {relationship, decision: {reason: input.reason},
      receipt: {requestId: input.requestId, revision: relationship.revision}};
  });
}

const sampleImports: SalesImportBatch[] = [
  {importId: "import-sample-october-2", sourceId: "october-outreach-list", rowCount: 20,
    counts: {created: 17, matched: 1, duplicate: 1, unresolved: 1, rejected: 0},
    appliedAt: "2026-10-28T11:20:00.000Z", appliedBy: "sample-owner"},
  {importId: "import-sample-october-1", sourceId: "october-outreach-list", rowCount: 25,
    counts: {created: 22, matched: 2, duplicate: 0, unresolved: 1, rejected: 0},
    appliedAt: "2026-10-28T11:10:00.000Z", appliedBy: "sample-owner"},
  {importId: "import-sample-bandra", sourceId: "bandra-run-clubs", rowCount: 12,
    counts: {created: 12, matched: 0, duplicate: 0, unresolved: 0, rejected: 0},
    appliedAt: "2026-10-14T09:00:00.000Z", appliedBy: "sample-teammate"},
];
const sampleCorrected = new Set<string>();

export async function listSalesImports(
  input: {limit?: number; cursor?: string}
): Promise<SalesPage<SalesImportBatch>> {
  if (dataMode() !== "sample") return call("adminListSalesImports", input);
  return pageRows(structuredClone(sampleImports), input.cursor, input.limit ?? 25);
}

export async function listSalesImportHosts(importId: string): Promise<{rows: SalesImportHost[]}> {
  if (dataMode() !== "sample") return call("adminListSalesImportHosts", {importId});
  const rows = sampleHostIds.slice(0, 2).map((organizerId) => ({importId, organizerId,
    name: sampleDetail(organizerId).organizerSummary.name}));
  return {rows};
}

function sampleImportRows(packet: Pick<SalesImportPacket, "createMissing"> & {
  rows: SalesImportForecastInput["rows"]}): SalesImportPreview["rows"] {
  return packet.rows.map(({sourceRowId, organizerId, identity}) => {
    if (!organizerId) {
      if (packet.createMissing) {
        const {city, ...contact} = identity ?? {};
        const reason = !Object.values(contact).some(Boolean) ? "new_organizer_needs_identity" :
          city ? "new_organizer" : "new_organizer_needs_city";
        return reason === "new_organizer" ?
          {sourceRowId, organizerId: `sample-${sourceRowId}`, disposition: "created", reason, accountRevision: 0} :
          {sourceRowId, organizerId, disposition: "unresolved", reason, accountRevision: null};
      }
      return {sourceRowId, organizerId, disposition: "unresolved", reason: "identity_unresolved", accountRevision: null};
    }
    return sampleDetails.has(organizerId) ?
      {sourceRowId, organizerId, disposition: "matched", reason: "existing_private_account", accountRevision: 1} :
      {sourceRowId, organizerId, disposition: "created", reason: "new_private_companion", accountRevision: null};
  });
}

function sampleImportCounts(rows: SalesImportPreview["rows"]): Record<string, number> {
  const counts: Record<string, number> = {created: 0, matched: 0, duplicate: 0, unresolved: 0, rejected: 0};
  for (const row of rows) counts[row.disposition] += 1;
  return counts;
}

export async function previewSalesImport(packet: SalesImportPacket):
Promise<SalesImportPreview> {
  if (dataMode() !== "sample") return call("adminPreviewSalesImport", packet);
  const rows = sampleImportRows(packet);
  return {previewHash: `sample-${packet.sourceId}-${packet.rows[0]?.sourceRowId ?? ""}`, rows,
    counts: sampleImportCounts(rows), effectsApplied: false};
}

/** The whole file's outcome, with rows that match hosts earlier batches add. */
export async function forecastSalesImport(input: SalesImportForecastInput): Promise<SalesImportForecast> {
  if (dataMode() !== "sample") return call("adminPreviewSalesImport", {scope: "file", ...input});
  const rows = sampleImportRows(input);
  return {scope: "whole_file", packetRowCount: rows.length, counts: sampleImportCounts(rows), effectsApplied: false,
    rows: rows.map(({sourceRowId, disposition, reason}) => ({sourceRowId, disposition, reason}))};
}

const sampleHeldLeads: SalesHeldLead[] = [
  {importId: "import-sample-october-2", rowId: "004", sourceId: "october-outreach-list", sourceRowId: "row-31",
    reason: "new_organizer_needs_identity", name: "Lantern Book Circle", city: "Mumbai", summary: "Monthly readings",
    cells: [{column: "name", value: "Lantern Book Circle"}, {column: "city", value: "Mumbai"},
      {column: "summary", value: "Monthly readings"}, {column: "met_at", value: "October fair"}],
    importedAt: "2026-10-28T11:20:00.000Z"},
  {importId: "import-sample-october-1", rowId: "011", sourceId: "october-outreach-list", sourceRowId: "row-13",
    reason: "new_organizer_needs_city", name: null, city: null, summary: null,
    cells: [{column: "name", value: "Orchard Supper Table"}, {column: "instagram", value: "@orchard.supper.example"}],
    importedAt: "2026-10-28T11:10:00.000Z"},
];

/** Rows of applied imports that need contact details before they can be hosts. */
export async function listSalesHeldLeads(input: {limit?: number; cursor?: string}): Promise<SalesPage<SalesHeldLead>> {
  if (dataMode() !== "sample") return call("adminListSalesImports", {view: "held", ...input});
  return {rows: structuredClone(sampleHeldLeads), nextCursor: null};
}

function sampleHeldRows(held: SalesHeldLeadInput) {
  return sampleImportRows({createMissing: true, rows: [{sourceRowId: held.rowId, organizerId: held.organizerId ?? null,
    name: held.name, identity: held.identity ?? null}]});
}

export async function previewSalesHeldLead(held: SalesHeldLeadInput): Promise<SalesHeldLeadPreview> {
  if (dataMode() !== "sample") return call("adminPreviewSalesImport", {held});
  const rows = sampleHeldRows(held);
  return {previewHash: `sample-${held.importId}-${held.rowId}`, rows, counts: sampleImportCounts(rows), candidates: [],
    effectsApplied: false};
}

function closeSampleLead(importId: string, rowId: string) {
  const index = sampleHeldLeads.findIndex((lead) => lead.importId === importId && lead.rowId === rowId);
  if (index >= 0) sampleHeldLeads.splice(index, 1);
}

export async function applySalesHeldLead(input: {requestId: string; previewHash: string; sourceId: string;
  held: SalesHeldLeadInput}): Promise<SalesImportResult & {receipt: MutationReceipt}> {
  if (dataMode() !== "sample") return call("adminApplySalesImport", input);
  return replayOrStore(input.requestId, () => {
    const rows = sampleHeldRows(input.held);
    const counts = sampleImportCounts(rows);
    const importId = `import-sample-${input.requestId}`;
    sampleImports.unshift({importId, sourceId: input.sourceId, rowCount: 1, counts, fromHeldLead: true,
      appliedAt: new Date().toISOString(), appliedBy: "sample-owner"});
    closeSampleLead(input.held.importId, input.held.rowId);
    return {importId, rows, counts, effectsApplied: true as const,
      receipt: {requestId: input.requestId, revision: 1}};
  });
}

export async function dismissSalesHeldLead(input: {requestId: string; sourceId: string;
  dismiss: {importId: string; rowId: string; reason: string}}): Promise<{status: "dismissed"}> {
  if (dataMode() !== "sample") return call("adminApplySalesImport", input);
  return replayOrStore(input.requestId, () => {
    closeSampleLead(input.dismiss.importId, input.dismiss.rowId);
    return {status: "dismissed" as const};
  });
}

export async function applySalesImport(input: SalesImportPacket & {
  requestId: string; previewHash: string;
}): Promise<SalesImportResult & {receipt: MutationReceipt}> {
  if (dataMode() !== "sample") return call("adminApplySalesImport", input);
  return replayOrStore(input.requestId, () => {
    const rows = sampleImportRows(input);
    const counts = sampleImportCounts(rows);
    const importId = `import-sample-${input.requestId}`;
    sampleImports.unshift({importId, sourceId: input.sourceId, rowCount: input.rows.length, counts,
      appliedAt: new Date().toISOString(), appliedBy: "sample-owner"});
    return {importId, rows, counts, effectsApplied: true as const,
      receipt: {requestId: input.requestId, revision: 1}};
  });
}

export async function previewSalesImportCompensation(
  input: SalesImportCompensationInput
): Promise<SalesImportCompensationPreview> {
  if (dataMode() !== "sample") {
    return call("adminPreviewSalesImportCompensation", input);
  }
  return {...input, mode: "remove_cohorts", blockers: [], accountRevision: 1,
    cohortIdsRemoved: ["sample-outreach"], previewHash: `sample-${input.importId}-${input.organizerId}`,
    alreadyCompensated: sampleCorrected.has(`${input.importId}:${input.organizerId}`)};
}

export async function applySalesImportCompensation(
  input: SalesImportCompensationInput & {requestId: string;
    previewHash: string; reason: string}
): Promise<SalesImportCompensationResult> {
  if (dataMode() !== "sample") {
    return call("adminApplySalesImportCompensation", input);
  }
  return replayOrStore(input.requestId, () => {
    sampleCorrected.add(`${input.importId}:${input.organizerId}`);
    return {importId: input.importId, organizerId: input.organizerId, status: "compensated" as const,
      mode: "remove_cohorts" as const, cohortIdsRemoved: ["sample-outreach"], accountRevision: 2,
      receipt: {requestId: input.requestId, revision: 2}};
  });
}

export async function listSalesEvidenceProposals(organizerId: string, cursor?: string):
Promise<SalesPage<SalesEvidenceProposal>> {
  if (dataMode() === "sample") return pageRows(structuredClone(sampleProposals.get(organizerId) ?? []), cursor, 25);
  return call("adminListSalesEvidenceProposals", {organizerId, limit: 25,
    ...(cursor ? {cursor} : {})});
}
export async function reviewSalesEvidenceProposal(input: SalesReviewEvidenceProposalInput):
Promise<{proposal: SalesEvidenceProposal; receipt: MutationReceipt}> {
  if (dataMode() !== "sample") return call("adminReviewSalesEvidenceProposal", input);
  return replayOrStore(input.requestId, () => {
    const rows = sampleProposals.get(input.organizerId) ?? [];
    const index = rows.findIndex((row) => row.proposalId === input.proposalId);
    const current = rows[index];
    if (!current) throw new Error("Suggestion was not found in this sample workspace.");
    if (current.revision !== input.expectedRevision) throw new Error("Suggestion changed since review.");
    const proposal: SalesEvidenceProposal = {...current, revision: current.revision + 1,
      status: input.decision === "accept" ? "accepted" : "rejected", reviewReason: input.reason};
    rows[index] = proposal;
    if (input.decision === "accept") {
      sampleEvidence.set(input.organizerId, [{evidenceId: crypto.randomUUID(), ...proposal.evidence, contactId: null,
        signalId: input.signalId === undefined ? proposal.evidence.signalId ?? null : input.signalId,
        validThrough: null, normalizedValue: proposal.evidence.normalizedValue ?? null, excerpt: proposal.evidence.excerpt ?? null},
      ...(sampleEvidence.get(input.organizerId) ?? [])]);
    }
    return {proposal: structuredClone(proposal), receipt: {requestId: input.requestId, revision: proposal.revision}};
  });
}

// The outreach queue. Agents work it through the Admin action CLI or the
// Sales assistant API; Admin reads its status and saves its policy.
export type SalesOutreachStatus = {
  policy: (SalesOutreachPolicy & {revision: number}) | null;
  quota: {date: string; timeZone: string; cap: number; used: number; left: number} | null;
  waiting: number;
  leased: number;
  /** What this person has in hand, so a refreshed page still shows it. Absent until the backend that sends it deploys. */
  inHand?: SalesInHandOutreach[];
  /** Drafts waiting for approval and drafts sent back. */
  drafts?: {pending: number; rejected: number};
  /** How many approved messages can go out now, and why the rest can't. */
  sendable?: number;
  blockers?: Array<{reason: string; count: number; remedy: string}>;
  /** Handed out and never reported; absent until the backend that sends it deploys. */
  unconfirmed?: {count: number; items: SalesUnconfirmedOutreach[]};
  /** Which qualification policy is active, never its rules. */
  qualification: {policyId: string | null; version: string | null; policyHash: string | null;
    revision: number; rules: number; holds: number} | null;
  /** The Owner's template library: copy clauses may repeat exactly. */
  templates: {revision: number; items: SalesOutreachTemplate[]} | null;
};
/** A message whose sender didn't say whether it was sent. */
export type SalesUnconfirmedOutreach = {
  draftId: string; organizerId: string; organizerName: string; instagramHandle: string | null;
  channel: "instagram_dm" | "email" | null; leasedAt: string | null;
};
export type SalesOutreachTemplate = {
  templateId: string; kind: "capability" | "cta"; text: string; offer: "founding_place" | null;
};
export type SalesOutreachPolicy = {
  timeZone: string; rampStartsOn: string; startingDailyCap: number;
  weeklyIncrease: number; maximumDailyCap: number; followUpDays: number;
};

const sampleText = "You host a monthly gig night.\n\nWould a guest list that updates itself help?";
let sampleInHand: SalesInHandOutreach[] = [{draftId: "sample-draft-9", organizerId: "sample-host-9", organizerName: "Seaside Sessions",
  opportunityId: null, channel: "instagram_dm", recipientType: "organizer_account", instagramHandle: "seaside.sessions", subject: null,
  text: sampleText, contentHash: "9".repeat(64), newThread: true, leasedAt: new Date().toISOString(),
  leaseExpiresAt: new Date(Date.now() + 1_800_000).toISOString(), leaseExpired: false}];

export async function getSalesOutreachStatus(): Promise<SalesOutreachStatus> {
  if (dataMode() !== "sample") return call("adminGetSalesOutreachStatus", {});
  return {policy: null, quota: null, waiting: 0, leased: sampleInHand.length, qualification: null, templates: null,
    inHand: structuredClone(sampleInHand)};
}

/** One approved message leased to the caller: send it exactly as written, then confirm it. */
export type SalesOutreachItem = {
  draftId: string; organizerId: string; organizerName: string; opportunityId: string | null;
  channel: "instagram_dm" | "email"; recipientType: "organizer_account" | "person";
  instagramHandle?: string; email?: string; subject: string | null; text: string;
  contentHash: string; newThread: boolean; leaseExpiresAt: string;
};

/** A message this person holds. Its words are absent once it can't be sent any more; it still needs a report. */
export type SalesInHandOutreach = Pick<SalesOutreachItem, "draftId" | "organizerId" | "organizerName" | "channel" | "leaseExpiresAt"> &
  Partial<SalesOutreachItem> & {leasedAt: string; leaseExpired: boolean};

type SalesOutreachLease = {
  items: SalesOutreachItem[];
  held: Array<{draftId: string; organizerId: string; reason: string}>;
  quota: {date: string; timeZone: string; cap: number; used: number; left: number} | null;
};

export async function nextSalesOutreach(input: {requestId: string; limit: number;
  channel?: "email" | "message"}): Promise<SalesOutreachLease> {
  if (dataMode() !== "sample") return call("adminNextSalesOutreach", input);
  return {items: [], held: [], quota: null};
}

export async function confirmSalesOutreach(input: {requestId: string; organizerId: string;
  draftId: string; outcome: "sent" | "not_sent" | "send_again"; occurredAt: string; reason?: string;
  note?: string}): Promise<Record<string, unknown>> {
  if (dataMode() !== "sample") return call("adminConfirmSalesOutreach", input);
  sampleInHand = sampleInHand.filter((item) => item.draftId !== input.draftId);
  return {};
}

export async function saveSalesQualificationPolicy(input: {requestId: string;
  expectedRevision: number; policy: Record<string, unknown>}): Promise<Record<string, unknown>> {
  if (dataMode() !== "sample") return call("adminSaveSalesQualificationPolicy", input);
  throw new Error("The qualification policy isn't available with sample data.");
}

export async function saveSalesOutreachTemplates(input: {requestId: string;
  expectedRevision: number; templates: SalesOutreachTemplate[]}): Promise<Record<string, unknown>> {
  if (dataMode() !== "sample") return call("adminSaveSalesOutreachTemplates", input);
  throw new Error("The template library isn't available with sample data.");
}

export async function saveSalesOutreachPolicy(input: {requestId: string;
  expectedRevision: number; policy: SalesOutreachPolicy}): Promise<Record<string, unknown>> {
  if (dataMode() !== "sample") return call("adminSaveSalesOutreachPolicy", input);
  throw new Error("The outreach policy isn't available with sample data.");
}
