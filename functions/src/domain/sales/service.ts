import type {ValidateFunction} from "ajv";
import {assertSalesMaterialPrivacyOpen, filterSalesPrivacyRows,
  salesMaterialOrganizerIds} from
  "./privacyBoundary";
import {executeCommercialActionInTransaction, executeCommercialRead,
  appendOpportunityStageHistory} from "./salesCommercial/service";
import {validateHostFinanceCloseInTransaction} from
  "./salesCommercial/finance";
import type {CommercialPayload} from "./salesCommercial/types";
import * as admin from "firebase-admin";
import {createHash} from "node:crypto";
import {assertSalesStaffAccount, assertSalesStaffScope,
  isAssignedSalesStaff, SALES_OWNER_ACTIONS, SALES_STAFF_ACTIONS} from
  "./staffAccess";
import {HttpsError} from "firebase-functions/v2/https";
import {createAdminAuditLogInTransaction} from "../../platform/access/adminAudit";
import {validateSalesAction, validateSalesRead} from "./schemas";
import {newSalesAccount} from "./account";
import {salesLifecycle} from "./lifecycle";
import {settleDuplicate, type DuplicateInput} from "./duplicates";
import {salesError} from "./errors";
import {hostChannels, hostHolds, searchHosts} from "./hostDirectory";
import {importedFacts} from "./importedFacts";
import {invalidateFitQueueInTransaction} from "./salesFitQueue/service";
import {proposeSalesEvidence, reviewSalesEvidenceProposal,
  listSalesEvidenceProposals, type ReviewProposalInput} from
  "./evidenceProposals";
import {assertQualifiedByRuntimePolicy, saveQualificationPolicy,
  type QualificationPolicyInput} from "./qualificationPolicy";
import {
  applySalesImport,
  listSalesImportHosts,
  listSalesImports,
  previewSalesImport,
  type ImportApply,
  type ImportDeps,
  type ImportPacket,
} from "./imports";
import {forecastSalesImport, type ForecastInput} from "./importForecast";
import {applyHeldLead, dismissHeldLead, listHeldLeads, previewHeldLead,
  type HeldLeadApply, type HeldLeadDismiss, type HeldLeadInput} from
  "./importHeldLeads";
import {applySalesImportHistory, previewSalesImportHistory,
  listSalesImportHistory, listSalesImportHistoryRows,
  type HistoryApply, type HistoryPacket} from "./importsHistory";
import {applyImportCompensation, previewImportCompensation,
  type ImportCompensationApply, type ImportCompensationInput} from
  "./importsCompensation";
import {
  linkSalesInboundIntent,
  listSalesInboundIntents,
  type LinkInput,
} from "./intents";
import {
  addSalesEvidence,
  listSalesContacts,
  listSalesEvidence,
  upsertSalesContact,
  type ContactInput,
  type EvidenceInput,
} from "./records";
import {prepareReply} from "./replies";
import {opensNewConversation, prepareSentMessage, readMessageHistory} from
  "./sentMessages";
import {QUEUE_WIDE_ACTIONS,
  confirmOutreach,
  localDate,
  nextOutreach,
  outreachPolicy,
  outreachStatus,
  saveOutreachPolicy,
  saveOutreachTemplates,
  type OutreachConfirmInput,
  type OutreachNextInput,
  type OutreachPolicyInput,
  type OutreachSuppressionCheck,
  type OutreachTemplatesInput,
} from "./outreach";
import {messageForReceipt, messageFromReceipt} from "./outreachLinks";
import {
  setAccountSuppression,
  setContactability,
  hasCurrentDraftContact,
  type AccountSuppressionInput,
  type ContactabilityInput,
} from "./suppression";
import type {
  SalesAccount,
  SalesActionReceipt,
  SalesActivity,
  SalesCustomField,
  SalesMutationAction,
  SalesOpportunity,
  SalesOpportunityStage,
  SalesPrincipal,
  SalesReadAction,
  SalesTask,
} from "./types";
import {readRecord, readRecordIfAny, readRecords} from
  "../../platform/records/checkedReads";
import {validateOrganizerSalesAccountDocument} from
  "../../platform/generated/validators/organizerSalesAccountDocument";
import {validateSalesActionReceiptDocument} from
  "../../platform/generated/validators/salesActionReceiptDocument";
import {validateSalesActivityDocument} from
  "../../platform/generated/validators/salesActivityDocument";
import {validateSalesCustomFieldDocument} from
  "../../platform/generated/validators/salesCustomFieldDocument";
import {validateSalesOpportunityDocument} from
  "../../platform/generated/validators/salesOpportunityDocument";
import {validateSalesTaskDocument} from
  "../../platform/generated/validators/salesTaskDocument";

const accountCollection = "organizerSalesAccounts";
const taskCollection = "salesTasks";
const opportunityCollection = "salesOpportunities";
const activityCollection = "salesActivities";
const fieldCollection = "salesCustomFields";
const receiptCollection = "salesActionReceipts";
const outboundTaskKinds = new Set(["follow_up", "demo"]);
const terminalOpportunityStages = new Set(["closed_won", "closed_lost"]);
const maxScopedOrganizers = 30;
/** How far a sender's clock may run ahead. */
const CLOCK_GRACE_MS = 5 * 60_000;

export interface SalesServiceDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => Date;
  /** The do-not-list check for outreach; tests stand in for the registry. */
  outreachSuppression?: OutreachSuppressionCheck;
  /** The import's identity lookup and do-not-list check, for tests. */
  importDeps?: Partial<ImportDeps>;
  authorizeInTransaction?: (
    tx: FirebaseFirestore.Transaction,
    db: FirebaseFirestore.Firestore,
    principal: SalesPrincipal,
    action: string,
    organizerId: string | null,
    fieldId: string | null,
  ) => Promise<void>;
  authorizeRead?: (
    db: FirebaseFirestore.Firestore,
    principal: SalesPrincipal,
    action: string,
    organizerId: string | null,
    fieldId: string | null,
  ) => Promise<void>;
}

const defaultDeps: SalesServiceDeps = {
  firestore: () => admin.firestore(),
  now: () => new Date(),
};

interface CreateHostPayload {
  organizerId: string;
  requestId: string;
}
interface UpdateHostPayload {
  organizerId: string;
  requestId: string;
  expectedRevision: number;
  patch: Partial<
    Pick<
      SalesAccount,
      "researchStatus" | "assignedOwnerUid" | "summary" | "nextAction"
    >
  >;
}
interface UpsertTaskPayload {
  organizerId: string;
  requestId: string;
  taskId?: string;
  expectedRevision: number;
  task: Pick<SalesTask, "kind" | "title" | "dueAt" | "ownerUid" | "status"> & {
    contactId?: string | null;
  };
}
interface UpsertOpportunityPayload {
  financeAttestationId?: string;
  transitionReason?: string;
  organizerId: string;
  requestId: string;
  opportunityId?: string;
  expectedRevision: number;
  fields: Pick<
    SalesOpportunity,
    "motion" | "stage" | "ownerUid" | "nextStep" | "nextStepAt"
  >;
}
interface LogActivityPayload {
  organizerId: string;
  requestId: string;
  opportunityId?: string;
  type: SalesActivity["type"];
  channel?: "email" | "whatsapp" | "instagram_dm" | "other";
  attestation?: "sent_elsewhere_by_actor";
  occurredAt: string;
  note: string;
}
interface CreateFieldPayload {
  requestId: string;
  field: Pick<SalesCustomField, "fieldId" | "label" | "type" | "recordType"> & {
    helpText?: string | null;
    enumOptions?: string[];
  };
}
interface SetFieldValuePayload {
  organizerId: string;
  requestId: string;
  expectedRevision: number;
  fieldId: string;
  value: string | number | boolean | null;
}
type MutationPayload =
  | CommercialPayload
  | CreateHostPayload
  | UpdateHostPayload
  | UpsertTaskPayload
  | UpsertOpportunityPayload
  | LogActivityPayload
  | CreateFieldPayload
  | SetFieldValuePayload
  | ImportApply
  | HeldLeadApply
  | HeldLeadDismiss
  | ImportCompensationApply
  | HistoryApply
  | LinkInput
  | ContactInput
  | EvidenceInput
  | ReviewProposalInput
  | AccountSuppressionInput
  | ContactabilityInput
  | OutreachNextInput
  | OutreachConfirmInput
  | OutreachPolicyInput;

/** Required again with fresh Auth roles inside each transaction attempt. */
export function assertSalesFinanceAuthority(
  principal: SalesPrincipal, action: string, payload: unknown,
): void {
  const data = payload as {fields?: {stage?: string}} | null;
  const finance = (SALES_OWNER_ACTIONS as readonly string[]).includes(action) ||
    action === "opportunities.upsert" && data?.fields?.stage === "closed_won";
  if (finance && (!principal.uid || principal.clientId ||
    !principal.roles.includes("adminOwner"))) {
    throw new HttpsError("permission-denied",
      "Current Admin Owner finance authority is required.");
  }
}

/** Shared domain boundary for Admin and delegated assistant adapters. */
export async function executeSalesAction(
  principal: SalesPrincipal,
  action: SalesMutationAction,
  payload: unknown,
  deps: SalesServiceDeps = defaultDeps,
): Promise<Record<string, unknown>> {
  validateSalesAction(action, payload);
  const input = payload as MutationPayload;
  const organizerId = "organizerId" in input ? input.organizerId : null;
  authorize(principal, action, organizerId);
  if ((isAssignedSalesStaff(principal) || principal.clientId) &&
      action === "hosts.update") {
    const patch = (input as UpdateHostPayload).patch;
    if (Object.keys(patch).some((key) =>
      !["summary", "nextAction"].includes(key))) {
      throw salesError("permission-denied", "owner_review_required",
        "Owner review is required for assignment or qualification changes.",
        "Change only summary and nextAction. An employee sets the rest in " +
        "Sales.");
    }
  }
  assertSalesFinanceAuthority(principal, action, payload);
  if (action === "imports.compensation.apply" &&
      (principal.clientId || !principal.roles.includes("adminOwner"))) {
    throw new HttpsError("permission-denied",
      "Current Admin Owner authority is required for compensation.");
  }
  if ((action === "outreach.policy.save" ||
      action === "outreach.templates.save" ||
      action === "qualification.policy.save") &&
      (principal.clientId || !principal.roles.includes("adminOwner"))) {
    throw new HttpsError("permission-denied",
      "Current Admin Owner authority is required for Sales policies.");
  }
  requireDelegationHooks(principal, deps, true);
  const fieldId =
    "fieldId" in input ?
      input.fieldId :
      "field" in input ?
        input.field.fieldId :
        null;
  if (action === "fields.setValue") {
    assertFieldScope(principal, (input as SetFieldValuePayload).fieldId);
  }
  const db = deps.firestore();
  const requestHash = sha(canonicalJson({action, payload: input}));
  const receiptRef = db
    .collection(receiptCollection)
    .doc(sha(`${principal.uid}\u0000${input.requestId}`));
  const timestamp = deps.now().toISOString();
  return db.runTransaction(async (tx) => {
    if (organizerId) {
      await assertSalesStaffAccount(db, principal, organizerId, tx);
    }
    await deps.authorizeInTransaction?.(
      tx,
      db,
      principal,
      action,
      organizerId,
      fieldId,
    );
    await assertSalesMaterialPrivacyOpen(db, input, tx);
    if (action === "imports.history.apply") {
      await assertHistoryAccountsOpen(db, input, tx);
    }
    const receiptSnapshot = await tx.get(receiptRef);
    if (organizerId && action !== "imports.compensation.apply") {
      const account = await tx.get(db.collection(accountCollection)
        .doc(organizerId));
      if (account.data()?.researchStatus === "archived" &&
          (action !== "hosts.settleDuplicate" || principal.clientId) &&
          (action !== "hosts.update" || principal.clientId ||
            (input as UpdateHostPayload).patch?.researchStatus === undefined ||
            (input as UpdateHostPayload).patch?.researchStatus ===
              "archived")) {
        throw new HttpsError("failed-precondition",
          "Archived Sales companion requires explicit employee reopen.");
      }
    }
    if (receiptSnapshot.exists) {
      const existing = readRecord(receiptSnapshot,
        validateSalesActionReceiptDocument);
      await assertSalesMaterialPrivacyOpen(db, existing, tx);
      if (
        existing.actorUid !== principal.uid ||
        existing.action !== action ||
        existing.requestHash !== requestHash
      ) {
        throw new HttpsError(
          "already-exists",
          "Request id belongs to different sales action material.",
        );
      }
      authorize(principal, action, existing.organizerId);
      assertReceiptScope(principal, existing);
      return fromReceipt(db, existing);
    }
    let result: Record<string, unknown>;
    switch (action) {
    case "commercial.pilots.upsert":
    case "commercial.quotes.revise":
    case "commercial.quotes.approve":
    case "commercial.quotes.accept":
    case "commercial.finance.attest":
      result = await executeCommercialActionInTransaction(tx, db, principal,
        action, input, timestamp);
      break;
    case "hosts.create":
      result = await createHost(
        tx,
        db,
        principal,
          input as CreateHostPayload,
          timestamp,
      );
      break;
    case "hosts.update":
      result = await updateHost(
        tx,
        db,
        principal,
          input as UpdateHostPayload,
          timestamp,
      );
      break;
    case "tasks.upsert":
      result = await upsertTask(
        tx,
        db,
        principal,
          input as UpsertTaskPayload,
          timestamp,
      );
      break;
    case "opportunities.upsert":
      result = await upsertOpportunity(
        tx,
        db,
        principal,
          input as UpsertOpportunityPayload,
          timestamp,
      );
      break;
    case "activities.log":
      result = await logActivity(
        tx,
        db,
        principal,
          input as LogActivityPayload,
          timestamp,
      );
      break;
    case "fields.create":
      result = await createField(
        tx,
        db,
        principal,
          input as CreateFieldPayload,
          timestamp,
      );
      break;
    case "fields.setValue":
      result = await setFieldValue(
        tx,
        db,
        principal,
          input as SetFieldValuePayload,
          timestamp,
      );
      break;
    case "intents.link":
      result = await linkSalesInboundIntent(
        tx,
        db,
        principal,
          input as LinkInput,
          timestamp,
      );
      break;
    case "imports.apply":
      result = "held" in input ?
        await applyHeldLead(tx, db, principal, input, timestamp,
          deps.importDeps) :
        "dismiss" in input ?
          await dismissHeldLead(tx, db, principal, input, timestamp) :
          await applySalesImport(tx, db, principal, input as ImportApply,
            timestamp, deps.importDeps);
      break;
    case "imports.history.apply":
      result = await applySalesImportHistory(tx, db, principal,
        input as HistoryApply, timestamp);
      break;
    case "imports.compensation.apply":
      result = await applyImportCompensation(tx, db, principal,
        input as ImportCompensationApply, timestamp);
      break;
    case "contacts.upsert":
      result = await upsertSalesContact(
        tx,
        db,
        principal,
          input as ContactInput,
          timestamp,
      );
      break;
    case "evidence.propose":
      result = await proposeSalesEvidence(tx, db, principal,
        input as EvidenceInput, timestamp);
      break;
    case "evidence.reviewProposal":
      result = await reviewSalesEvidenceProposal(tx, db, principal,
        input as ReviewProposalInput, timestamp);
      break;
    case "evidence.add":
      result = await addSalesEvidence(
        tx,
        db,
        principal,
          input as EvidenceInput,
          timestamp,
      );
      break;
    case "accounts.setSuppression":
      result = await setAccountSuppression(
        tx,
        db,
        principal,
          input as AccountSuppressionInput,
          timestamp,
      );
      break;
    case "hosts.settleDuplicate":
      result = await settleDuplicate(tx, db, principal,
        input as DuplicateInput, timestamp);
      break;
    case "contacts.setContactability":
      result = await setContactability(
        tx,
        db,
        principal,
          input as ContactabilityInput,
          timestamp,
      );
      break;
    case "outreach.next":
      result = await nextOutreach(tx, db, principal,
        input as OutreachNextInput, timestamp, deps.outreachSuppression);
      break;
    case "outreach.confirm":
      result = await confirmOutreach(tx, db, principal,
        input as OutreachConfirmInput, timestamp);
      break;
    case "outreach.policy.save":
      result = await saveOutreachPolicy(tx, db, principal,
        input as OutreachPolicyInput, timestamp);
      break;
    case "outreach.templates.save":
      result = await saveOutreachTemplates(tx, db, principal,
        input as unknown as OutreachTemplatesInput, timestamp);
      break;
    case "qualification.policy.save":
      result = await saveQualificationPolicy(tx, db, principal,
        input as unknown as QualificationPolicyInput, timestamp);
      break;
    default:
      throw new HttpsError(
        "unimplemented",
        "Sales action is not implemented.",
      );
    }
    const receipt = {
      requestId: input.requestId,
      revision: revisionOfResult(result),
    };
    const response = {...result, receipt};
    tx.create(receiptRef, {
      schemaVersion: 1,
      classification: "sales_private",
      requestId: input.requestId,
      requestHash,
      action,
      actorUid: principal.uid,
      organizerId,
      clientId: principal.clientId ?? null,
      clientAuthUid: principal.clientAuthUid ?? null,
      delegationId: principal.delegationId ?? null,
      createdAt: timestamp,
      result: action === "outreach.next" ? {...response,
        items: (result.items as Record<string, unknown>[])
          .map(messageForReceipt)} : response,
    } satisfies SalesActionReceipt);
    createAdminAuditLogInTransaction(tx, db, principal, {
      action,
      targetPath: organizerId ?
        `${accountCollection}/${organizerId}` :
        fieldCollection,
      requestId: input.requestId,
      ...(principal.delegationId ?
        {after: {delegationId: principal.delegationId}} :
        {}),
    });
    return response;
  });
}

/** Bounded private projections; every delegated read is scoped before query. */
export async function executeSalesRead(
  principal: SalesPrincipal,
  action: SalesReadAction,
  payload: unknown,
  deps: SalesServiceDeps = defaultDeps,
): Promise<Record<string, unknown>> {
  validateSalesRead(action, payload);
  const input = payload as Record<string, unknown>;
  authorize(
    principal,
    action,
    typeof input.organizerId === "string" ? input.organizerId : null,
  );
  requireDelegationHooks(principal, deps, false);
  const db = deps.firestore();
  const organizerId =
    typeof input.organizerId === "string" ? input.organizerId : null;
  const checkCurrent = async (
    name: string,
    id: string | null,
    fieldId: string | null = null,
  ) => {
    await deps.authorizeRead?.(db, principal, name, id, fieldId);
  };
  await checkCurrent(action, organizerId);
  await assertSalesStaffScope(db, principal);
  if (isAssignedSalesStaff(principal) && !principal.organizerIds?.length &&
      ["hosts.search", "tasks.list", "opportunities.list"].includes(action)) {
    return {rows: [], nextCursor: null};
  }
  await assertSalesMaterialPrivacyOpen(db, input);
  let response: Record<string, unknown>;
  switch (action) {
  case "commercial.detail":
  case "commercial.report":
    response = await executeCommercialRead(db, principal, action, input);
    break;
  case "hosts.search":
    response = await listHosts(db, principal, input);
    break;
  case "hosts.get":
    response = await getHost(db, principal, input.organizerId as string,
      deps.now().toISOString());
    break;
  case "tasks.list":
    response = await listRecords<SalesTask>(
      db,
      principal,
      taskCollection,
      validateSalesTaskDocument as unknown as ValidateFunction<SalesTask>,
      input,
      ["ownerUid", "status"],
      deps.now().toISOString(),
    );
    break;
  case "opportunities.list":
    response = await listRecords<SalesOpportunity>(
      db,
      principal,
      opportunityCollection,
      validateSalesOpportunityDocument as unknown as
        ValidateFunction<SalesOpportunity>,
      input,
      ["ownerUid", "stage"],
      deps.now().toISOString(),
    );
    break;
  case "intents.list":
    response = await listSalesInboundIntents(db, principal, input);
    break;
  case "imports.list":
    response = await (input.view === "held" ?
      listHeldLeads : listSalesImports)(db, principal,
      input as {limit?: number; cursor?: string});
    break;
  case "imports.hosts":
    response = await listSalesImportHosts(db, principal,
      input as {importId: string});
    break;
  case "imports.preview":
    response = input.scope === "file" ?
      await forecastSalesImport(db, principal,
        input as unknown as ForecastInput) :
      input.held ?
        await previewHeldLead(db, principal, input.held as HeldLeadInput) :
        await previewSalesImport(db, principal,
          input as unknown as ImportPacket);
    break;
  case "imports.history.preview":
    response = await previewSalesImportHistory(db, principal,
      input as unknown as HistoryPacket);
    break;
  case "imports.history.list":
  case "imports.history.rows.list":
    response = await (action === "imports.history.list" ?
      listSalesImportHistory : listSalesImportHistoryRows)(db, principal,
      input as {organizerId: string; limit?: number; cursor?: string});
    break;
  case "imports.compensation.preview":
    response = await previewImportCompensation(db, principal,
      input as unknown as ImportCompensationInput);
    break;
  case "contacts.list":
    response = await listSalesContacts(db, principal, input);
    break;
  case "evidenceProposals.list":
    response = await listSalesEvidenceProposals(db, principal, input);
    break;
  case "evidence.list":
    response = await listSalesEvidence(db, input);
    break;
  case "outreach.status":
    response = await outreachStatus(db, principal, deps.now().toISOString(),
      deps.outreachSuppression);
    break;
  case "fields.list": {
    const snapshot = await db
      .collection(fieldCollection)
      .orderBy(admin.firestore.FieldPath.documentId())
      .limit(51)
      .get();
    if (snapshot.size > 50) {
      throw new HttpsError(
        "resource-exhausted",
        "Custom field catalog exceeds the reviewed limit.",
      );
    }
    const rows = readRecords(snapshot.docs, validateSalesCustomFieldDocument)
      .map(({data}) => data)
      .filter(
        (field) =>
          !principal.clientId || principal.fieldIds?.includes(field.fieldId),
      );
    response = {rows};
    break;
  }
  case "receipts.get": {
    const ref = db
      .collection(receiptCollection)
      .doc(sha(`${principal.uid}\u0000${input.requestId}`));
    const snap = await ref.get();
    if (!snap.exists) {
      throw new HttpsError("not-found", "Sales receipt not found.");
    }
    const receipt = readRecord(snap, validateSalesActionReceiptDocument);
    assertReceiptScope(principal, receipt);
    authorize(principal, receipt.action, receipt.organizerId);
    assertSalesFinanceAuthority(principal, receipt.action,
      receipt.action === "opportunities.upsert" ?
        {fields: {stage: (receipt.result as {opportunity?: {stage?: string}})
          .opportunity?.stage}} : null);
    const receiptField =
        (receipt.result as { field?: { fieldId?: string }; fieldId?: string })
          .field?.fieldId ??
        (receipt.result as { fieldId?: string }).fieldId ??
        null;
    await deps.authorizeRead?.(
      db,
      principal,
      receipt.action,
      receipt.organizerId,
      receiptField,
    );
    if (receipt.action === "fields.setValue") {
      const result = receipt.result as { fieldId?: string };
      if (result.fieldId) assertFieldScope(principal, result.fieldId);
    }
    if (receipt.action === "imports.history.apply") {
      await assertHistoryAccountsOpen(db, receipt.result);
    }
    response = {receipt: await fromReceipt(db, receipt)};
    break;
  }
  default:
    throw new HttpsError("unimplemented", "Sales read is not implemented.");
  }
  await checkCurrent(action, organizerId);
  await assertSalesMaterialPrivacyOpen(db, input);
  if (action.startsWith("imports.history.")) {
    await assertHistoryAccountsOpen(db, input);
  }
  if (Array.isArray(response.rows) && action !== "imports.preview") {
    response = {...response,
      rows: await filterSalesPrivacyRows(db, response.rows)};
  } else await assertSalesMaterialPrivacyOpen(db, response);
  await assertSalesStaffScope(db, principal);
  return response;
}

/** Generic receipts must not bypass a later archive or privacy hold. */
async function assertHistoryAccountsOpen(db: FirebaseFirestore.Firestore,
  material: unknown, tx?: FirebaseFirestore.Transaction): Promise<void> {
  for (const organizerId of salesMaterialOrganizerIds(material)) {
    const ref = db.collection(accountCollection).doc(organizerId);
    const account = (await (tx ? tx.get(ref) : ref.get())).data();
    if (account?.classification !== "sales_private" ||
        account.researchStatus === "archived" ||
        account.suppressionStatus !== "clear") {
      throw new HttpsError("failed-precondition",
        "Imported history requires an active private Sales account.");
    }
  }
}

async function createHost(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal,
  input: CreateHostPayload,
  now: string,
): Promise<{ account: SalesAccount }> {
  const organizerRef = db.collection("organizers").doc(input.organizerId);
  const accountRef = db.collection(accountCollection).doc(input.organizerId);
  const [organizerSnap, accountSnap] = await Promise.all([
    tx.get(organizerRef),
    tx.get(accountRef),
  ]);
  if (!organizerSnap.exists) {
    throw new HttpsError(
      "not-found",
      "Canonical organizer must be reviewed before a sales account is created.",
    );
  }
  if (accountSnap.exists) {
    throw new HttpsError(
      "already-exists",
      "Sales account already exists for this organizer.",
    );
  }
  const organizer = organizerSnap.data() ?? {};
  const account = newSalesAccount(
    input.organizerId,
    organizer,
    principal.uid,
    now,
  );
  tx.create(accountRef, account);
  invalidateFitQueueInTransaction(tx, db, input.organizerId, now);
  return {account};
}

async function updateHost(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal,
  input: UpdateHostPayload,
  now: string,
): Promise<{ account: SalesAccount }> {
  const ref = db.collection(accountCollection).doc(input.organizerId);
  const snap = await tx.get(ref);
  const current = requiredAccount(snap);
  expectRevision(current.revision, input.expectedRevision);
  if (current.mergedIntoOrganizerId) {
    throw salesError("failed-precondition", "host_merged",
      "This host was merged into another one.",
      "Undo the merge to work on it again.");
  }
  const qualificationPolicy =
    input.patch.researchStatus === "qualified" ?
      await assertQualifiedByRuntimePolicy(tx, db, input.organizerId, now) :
      (current.qualificationPolicy ?? null);
  if (
    input.patch.researchStatus === "no_fit" &&
    !(input.patch.summary ?? current.summary)
  ) {
    throw new HttpsError(
      "failed-precondition",
      "No-fit review requires a recorded reason in the account summary.",
    );
  }
  const next: SalesAccount = {
    ...current,
    ...input.patch,
    qualificationPolicy,
    revision: current.revision + 1,
    updatedAt: now,
    updatedBy: principal.uid,
  };
  tx.set(ref, next);
  invalidateFitQueueInTransaction(tx, db, input.organizerId, now);
  return {account: next};
}

async function upsertTask(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal,
  input: UpsertTaskPayload,
  now: string,
): Promise<{ task: SalesTask }> {
  const taskId =
    input.taskId ??
    `task-${sha(`${principal.uid}\u0000${input.requestId}`).slice(0, 24)}`;
  const accountRef = db.collection(accountCollection).doc(input.organizerId);
  const taskRef = db.collection(taskCollection).doc(taskId);
  const [accountSnap, taskSnap] = await Promise.all([
    tx.get(accountRef),
    tx.get(taskRef),
  ]);
  const account = requiredAccount(accountSnap);
  const current = taskSnap.exists ? readRecord(taskSnap,
    validateSalesTaskDocument) : null;
  if (current && current.organizerId !== input.organizerId) {
    throw new HttpsError(
      "failed-precondition",
      "Task belongs to another organizer.",
    );
  }
  expectRevision(current?.revision ?? 0, input.expectedRevision);
  if (current && current.status !== "open" && input.task.status === "open") {
    throw new HttpsError(
      "failed-precondition",
      "Completed tasks cannot reopen.",
    );
  }
  if (
    input.task.status === "open" &&
    outboundTaskKinds.has(input.task.kind) &&
    (account.suppressionStatus !== "clear" || account.duplicateReviewRequired)
  ) {
    throw new HttpsError(
      "failed-precondition",
      "Outbound task is blocked by suppression or identity review.",
    );
  }
  const contactId = input.task.contactId === undefined ?
    current?.contactId ?? null : input.task.contactId;
  // The follow-up of a recorded message can be moved without a person: the
  // message may have gone to the organizer's own account.
  if (input.task.status === "open" &&
      outboundTaskKinds.has(input.task.kind) && !current?.sentActivityId) {
    if (!contactId) {
      throw new HttpsError(
        "failed-precondition",
        "This task needs the person to contact: send the contactId of a " +
          "reviewed contact on this host.",
      );
    }
    if (!await hasCurrentDraftContact(db, input.organizerId,
      contactId, now, tx)) {
      throw new HttpsError(
        "failed-precondition",
        "Contact is not reviewed for draft consideration.",
      );
    }
  }
  const task: SalesTask = {
    schemaVersion: 1,
    classification: "sales_private",
    taskId,
    organizerId: input.organizerId,
    revision: (current?.revision ?? 0) + 1,
    ...input.task,
    contactId,
    ...(current?.sentActivityId ?
      {sentActivityId: current.sentActivityId} : {}),
    createdAt: current?.createdAt ?? now,
    updatedAt: now,
    updatedBy: principal.uid,
  };
  if (current) tx.set(taskRef, task);
  else tx.create(taskRef, task);
  return {task};
}

async function upsertOpportunity(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal,
  input: UpsertOpportunityPayload,
  now: string,
): Promise<{ opportunity: SalesOpportunity }> {
  const opportunityKey = `${principal.uid}\u0000${input.requestId}`;
  const opportunityId =
    input.opportunityId ?? `opportunity-${sha(opportunityKey).slice(0, 24)}`;
  const accountRef = db.collection(accountCollection).doc(input.organizerId);
  const ref = db.collection(opportunityCollection).doc(opportunityId);
  const [accountSnap, opportunitySnap] = await Promise.all([
    tx.get(accountRef),
    tx.get(ref),
  ]);
  requiredAccount(accountSnap);
  const current = opportunitySnap.exists ?
    readRecord(opportunitySnap, validateSalesOpportunityDocument) :
    null;
  if (current && current.organizerId !== input.organizerId) {
    throw new HttpsError(
      "failed-precondition",
      "Opportunity belongs to another organizer.",
    );
  }
  expectRevision(current?.revision ?? 0, input.expectedRevision);
  if (input.financeAttestationId && input.fields.stage !== "closed_won") {
    throw new HttpsError("invalid-argument",
      "Finance attestation applies only to closed won.");
  }
  const financeCloseProof = input.fields.stage === "closed_won" ?
    await validateHostFinanceCloseInTransaction(tx, db, principal,
      input.organizerId, opportunityId, input.financeAttestationId ?? null,
      now) : null;
  assertOpportunityTransition(
    current?.stage ?? null,
    input.fields.stage,
    input.fields.nextStep,
    input.fields.nextStepAt,
    input.transitionReason,
    Boolean(financeCloseProof),
  );
  if (["pilot_agreed", "pilot_running"].includes(input.fields.stage)) {
    const plan = await tx.get(
      db.collection("salesPilotPlans").doc(opportunityId));
    const expected = input.fields.stage === "pilot_running" ?
      "active" : "reviewed";
    if (!plan.exists || plan.data()?.organizerId !== input.organizerId ||
      plan.data()?.opportunityId !== opportunityId ||
      plan.data()?.status !== expected) {
      throw new HttpsError("failed-precondition",
        "Pilot stage needs the current reviewed or active plan.");
    }
  }
  const opportunity: SalesOpportunity = {
    schemaVersion: 1,
    classification: "sales_private",
    opportunityId,
    organizerId: input.organizerId,
    revision: (current?.revision ?? 0) + 1,
    ...input.fields,
    stageEnteredAt:
      current?.stage === input.fields.stage ? current.stageEnteredAt : now,
    createdAt: current?.createdAt ?? now,
    updatedAt: now,
    updatedBy: principal.uid,
  };
  appendOpportunityStageHistory(tx, db, principal, current, opportunity,
    input.requestId, input.transitionReason ?? null, financeCloseProof);
  if (current) tx.set(ref, opportunity);
  else tx.create(ref, opportunity);
  return {opportunity};
}

/**
 * Logs what happened with a host. A message sent outside the queue counts
 * like one from it: the deal moves, a follow-up opens and a conversation
 * opened today takes a place under the daily limit. A reply closes the
 * follow-ups of the messages before it.
 */
async function logActivity(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal,
  input: LogActivityPayload,
  now: string,
): Promise<Record<string, unknown>> {
  const {organizerId, type} = input;
  const sent = type === "outreach_sent_manual";
  assertLogScope(principal, input);
  const account = requiredAccount(await tx.get(
    db.collection(accountCollection).doc(organizerId)));
  if (sent !==
    (!!input.channel && input.attestation === "sent_elsewhere_by_actor")) {
    throw salesError("invalid-argument", "message_details_required",
      "Manual outbound logs need channel and actor attestation only.",
      "Send channel, and attestation \"sent_elsewhere_by_actor\".");
  }
  if (!sent && (input.channel || input.attestation)) {
    throw salesError("invalid-argument", "message_details_not_allowed",
      "Channel and attestation belong only to manual outbound logs.",
      "Leave out channel and attestation, or log a sent message.");
  }
  if (input.opportunityId) {
    const opportunitySnap = await tx.get(
      db.collection(opportunityCollection).doc(input.opportunityId));
    if (!opportunitySnap.exists ||
      opportunitySnap.data()?.organizerId !== organizerId) {
      throw new HttpsError("failed-precondition",
        "Activity opportunity does not belong to this organizer.");
    }
  }
  const activityId = `activity-${
    sha(`${principal.uid}\u0000${input.requestId}`).slice(0, 24)}`;
  const activityRef = db.collection(activityCollection).doc(activityId);
  const activity: SalesActivity = {
    schemaVersion: 1,
    classification: "sales_private",
    activityId,
    organizerId,
    opportunityId: input.opportunityId ?? null,
    type,
    channel: sent ? (input.channel ?? null) : null,
    outcome: sent ? "actor_attested_sent" : null,
    providerConfirmed: false,
    occurredAt: input.occurredAt,
    recordedAt: now,
    note: input.note,
    actorUid: principal.uid,
  };
  if (!sent && type !== "reply") {
    tx.create(activityRef, activity);
    return {activity};
  }
  if (Date.parse(input.occurredAt) > Date.parse(now) + CLOCK_GRACE_MS) {
    throw salesError("invalid-argument", "date_in_future",
      "A message can't be dated in the future.",
      "Send the time it was sent or received.");
  }
  const [history, policy] = await Promise.all([
    readMessageHistory(tx, db, organizerId), outreachPolicy(tx, db)]);
  const sameKind: SalesActivity[] = sent ? history.sends.flatMap((send) =>
    send.activity && send.activity.channel === input.channel ?
      [send.activity] : []) : history.replies;
  const recorded = sameKind.find((row) =>
    Date.parse(row.occurredAt) === Date.parse(input.occurredAt));
  // Messages recorded before a log moved the deal and opened a follow-up have
  // neither. Logging the same message again fills them in, once.
  const unfinished = sent && recorded && !recorded.opportunityId &&
    !recorded.followUpTaskId ? recorded : null;
  if (recorded && !unfinished) {
    return {activity: recorded, alreadyRecorded: true};
  }
  const zone = policy?.timeZone ?? "UTC";
  const today = localDate(new Date(now), zone);
  const day = localDate(new Date(input.occurredAt), zone);
  const marks = {
    ...(day < today ? {backfilled: true as const} : {}),
    ...(principal.clientId ? {loggedByClientId: principal.clientId} : {})};
  if (!sent) {
    const reply = await prepareReply(tx, db, principal, {organizerId,
      opportunityId: activity.opportunityId, requestId: input.requestId,
      history, occurredAt: input.occurredAt, now});
    if (principal.queueWide &&
        !reply.answeredClientIds.includes(String(principal.clientId))) {
      throw salesError("permission-denied", "not_your_message",
        "Log a reply only from an organizer you messaged before it.",
        "Ask an employee to log this reply.");
    }
    if (!reply.answersMessage) {
      throw salesError("failed-precondition", "no_earlier_message",
        "No message to this host is on record before this reply.",
        "Log the message they answered first, then the reply. For contact " +
        "they started, log a note.");
    }
    const logged = {...activity, ...marks,
      opportunityId: activity.opportunityId ?? reply.opportunityId};
    tx.create(activityRef, logged);
    reply.apply();
    return {activity: logged, closedTaskIds: reply.closedTaskIds,
      opportunityStage: reply.opportunityStage};
  }
  const inHand = history.queue.find((entry) => entry.state === "leased");
  if (inHand && (principal.clientId ||
      inHand.lease?.channel === input.channel)) {
    throw salesError("failed-precondition", "message_in_hand",
      "A message to this host from the outreach queue is waiting for its " +
      "report.", "Report it with outreach.confirm instead of logging it.");
  }
  if (unfinished) {
    const finished = await prepareSentMessage(tx, db, principal, {account,
      activityId: unfinished.activityId, requestId: input.requestId,
      history: {...history, sends: history.sends.filter((send) =>
        send.activity?.activityId !== unfinished.activityId)},
      occurredAt: unfinished.occurredAt, now, contactId: null,
      opportunityId: activity.opportunityId,
      followUpDays: policy?.followUpDays ?? null, followUpTaskId: `task-${
        sha(`sent\u0000${unfinished.activityId}`).slice(0, 24)}`});
    const next: SalesActivity = {...unfinished, ...marks,
      opportunityId: finished.opportunityId,
      ...(finished.followUpTaskId ?
        {followUpTaskId: finished.followUpTaskId} : {})};
    tx.set(db.collection(activityCollection).doc(unfinished.activityId), next);
    finished.apply();
    return {activity: next, alreadyRecorded: true,
      followUpTaskId: finished.followUpTaskId,
      followUpDueAt: finished.followUpDueAt,
      closedTaskIds: finished.closedTaskIds,
      opportunityStage: finished.opportunityStage,
      countsTowardDailyLimit: false};
  }
  const newConversation = day === today &&
    opensNewConversation(history, today);
  const effects = await prepareSentMessage(tx, db, principal, {account,
    activityId, requestId: input.requestId, history,
    occurredAt: input.occurredAt, now,
    opportunityId: activity.opportunityId, contactId: null,
    followUpDays: policy?.followUpDays ?? null,
    followUpTaskId: `task-${sha(`sent\u0000${activityId}`).slice(0, 24)}`});
  const logged: SalesActivity = {...activity, ...marks,
    opportunityId: effects.opportunityId,
    ...(effects.followUpTaskId ?
      {followUpTaskId: effects.followUpTaskId} : {}),
    ...(newConversation ? {newConversationDate: today} : {})};
  tx.create(activityRef, logged);
  effects.apply();
  return {activity: logged, followUpTaskId: effects.followUpTaskId,
    followUpDueAt: effects.followUpDueAt,
    closedTaskIds: effects.closedTaskIds,
    opportunityStage: effects.opportunityStage,
    countsTowardDailyLimit: newConversation};
}

/** Which activities an assistant may log with the permissions it has. */
function assertLogScope(principal: SalesPrincipal, input: LogActivityPayload):
  void {
  // An older queue delegation names no organizers, so it logs only replies,
  // and the deal comes from the message answered, never from the client.
  if (principal.queueWide && (input.type !== "reply" || input.opportunityId)) {
    throw salesError("permission-denied", "wider_access_required",
      "A queue delegation logs only replies, without a deal.",
      "The Owner can widen this assistant's access in Admin, at Settings → " +
      "Assistants.");
  }
  if (principal.clientId && !principal.allowedActions?.includes("hosts.get") &&
      !["reply", "outreach_sent_manual"].includes(input.type)) {
    throw salesError("permission-denied", "records_access_required",
      "This assistant logs only messages it sent and replies to them.",
      "The Owner can allow Sales records in Admin, at Settings → Assistants.");
  }
}

async function createField(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal,
  input: CreateFieldPayload,
  now: string,
): Promise<{ field: SalesCustomField }> {
  if (!input.field.fieldId.startsWith("sales.")) {
    throw new HttpsError(
      "invalid-argument",
      "Private custom field id must use the sales. namespace.",
    );
  }
  assertFieldScope(principal, input.field.fieldId);
  const catalogRef = db.collection("salesSettings").doc("customFields");
  const fieldRef = db.collection(fieldCollection).doc(input.field.fieldId);
  const [catalogSnap, fieldSnap] = await Promise.all([
    tx.get(catalogRef),
    tx.get(fieldRef),
  ]);
  if (fieldSnap.exists) {
    throw new HttpsError("already-exists", "Custom field id exists.");
  }
  const currentCatalog = catalogSnap.exists ? (catalogSnap.data() ?? {}) : {};
  const labelKeys = Array.isArray(currentCatalog.normalizedLabels) ?
    (currentCatalog.normalizedLabels as string[]) :
    [];
  if (labelKeys.length >= 50) {
    throw new HttpsError(
      "resource-exhausted",
      "Private custom field limit reached.",
    );
  }
  const normalizedLabel = input.field.label
    .trim()
    .toLowerCase()
    .replace(/\s+/g, " ");
  if (labelKeys.includes(normalizedLabel)) {
    throw new HttpsError(
      "already-exists",
      "A similar private field already exists.",
    );
  }
  const enumOptions = input.field.enumOptions ?? [];
  if ((input.field.type === "enum") !== enumOptions.length > 0) {
    throw new HttpsError(
      "invalid-argument",
      "Enum fields require options; other types cannot have them.",
    );
  }
  const field: SalesCustomField = {
    schemaVersion: 1,
    classification: "sales_private",
    fieldId: input.field.fieldId,
    label: input.field.label,
    normalizedLabel,
    type: input.field.type,
    recordType: "account",
    helpText: input.field.helpText ?? null,
    enumOptions,
    revision: 1,
    createdAt: now,
    createdBy: principal.uid,
  };
  tx.create(fieldRef, field);
  tx.set(catalogRef, {
    schemaVersion: 1,
    classification: "sales_private",
    normalizedLabels: [...labelKeys, normalizedLabel],
    updatedAt: now,
  });
  return {field};
}

async function setFieldValue(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal,
  input: SetFieldValuePayload,
  now: string,
): Promise<{
  fieldId: string;
  organizerId: string;
  value: SetFieldValuePayload["value"];
  revision: number;
}> {
  const accountRef = db.collection(accountCollection).doc(input.organizerId);
  const fieldRef = db.collection(fieldCollection).doc(input.fieldId);
  const valueRef = accountRef.collection("customValues").doc(input.fieldId);
  const [accountSnap, fieldSnap, valueSnap] = await Promise.all([
    tx.get(accountRef),
    tx.get(fieldRef),
    tx.get(valueRef),
  ]);
  requiredAccount(accountSnap);
  if (!fieldSnap.exists) {
    throw new HttpsError("not-found", "Custom field not found.");
  }
  const field = readRecord(fieldSnap, validateSalesCustomFieldDocument);
  assertFieldValue(field, input.value);
  const currentRevision = valueSnap.exists ?
    Number(valueSnap.data()?.revision) :
    0;
  expectRevision(currentRevision, input.expectedRevision);
  const revision = currentRevision + 1;
  tx.set(valueRef, {
    schemaVersion: 1,
    classification: "sales_private",
    organizerId: input.organizerId,
    fieldId: input.fieldId,
    value: input.value,
    revision,
    updatedAt: now,
    updatedBy: principal.uid,
  });
  return {
    fieldId: input.fieldId,
    organizerId: input.organizerId,
    value: input.value,
    revision,
  };
}

async function listHosts(
  db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal,
  input: Record<string, unknown>,
): Promise<Record<string, unknown>> {
  const {rows, lastId} = await searchHosts(db, scopeIds(principal),
    {...input, limit: Number(input.limit ?? 25)},
    decodeCursor(input.cursor, principal, "hosts.search", input));
  return {rows, nextCursor: lastId ?
    encodeCursor(lastId, principal, "hosts.search", input) : null};
}

/** The hosts this one may repeat, was merged into, or absorbed, by name. */
async function duplicateLinks(db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal, account: SalesAccount):
  Promise<Record<string, unknown> | null> {
  const {possibleDuplicateOf, mergedIntoOrganizerId, mergedOrganizerIds} =
    account;
  if (!possibleDuplicateOf && !mergedIntoOrganizerId &&
      !mergedOrganizerIds?.length) return null;
  const shown = async (id: string | null | undefined) => {
    if (!id || ((principal.clientId || isAssignedSalesStaff(principal)) &&
        principal.allHosts !== true &&
        !principal.organizerIds?.includes(id))) return null;
    const other = readRecordIfAny(await db.collection(accountCollection).doc(id).get(),
      validateOrganizerSalesAccountDocument);
    const [visible] = await filterSalesPrivacyRows(db,
      other ? [other] : []);
    return visible ? {organizerId: id, name: visible.name,
      revision: visible.revision} : null;
  };
  const [mayRepeat, mergedInto, ...merged] = await Promise.all(
    [possibleDuplicateOf, mergedIntoOrganizerId,
      ...(mergedOrganizerIds ?? [])].map(shown));
  return {mayRepeat, mergedInto, merged: merged.filter((row) => row)};
}

async function getHost(
  db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal,
  organizerId: string,
  now: string,
): Promise<Record<string, unknown>> {
  const accountRef = db.collection(accountCollection).doc(organizerId);
  const [
    accountSnap,
    organizerSnap,
    tasksSnap,
    opportunitiesSnap,
    activitiesSnap,
    valuesSnap,
    factsSnap,
  ] = await Promise.all([
    accountRef.get(),
    db.collection("organizers").doc(organizerId).get(),
    db
      .collection(taskCollection)
      .where("organizerId", "==", organizerId)
      .orderBy("updatedAt", "desc")
      .limit(25)
      .get(),
    db
      .collection(opportunityCollection)
      .where("organizerId", "==", organizerId)
      .orderBy("updatedAt", "desc")
      .limit(25)
      .get(),
    db
      .collection(activityCollection)
      .where("organizerId", "==", organizerId)
      .orderBy("occurredAt", "desc")
      .limit(25)
      .get(),
    accountRef.collection("customValues").limit(50).get(),
    db.collection("organizerGrowthFacts").doc(organizerId).get(),
  ]);
  const account = requiredAccount(accountSnap);
  if (!organizerSnap.exists) {
    throw new HttpsError(
      "failed-precondition",
      "Canonical organizer for sales account is missing.",
    );
  }
  const organizer = organizerSnap.data() ?? {};
  const tasks = await filterVisibleTasks(
    db,
    new Map([[organizerId, account]]),
    readRecords(tasksSnap.docs, validateSalesTaskDocument).map(({data}) => data),
    now,
  );
  const [channels, imported] = await Promise.all([
    hostChannels(db, organizerId, organizer, now),
    importedFacts(db, organizerId)]);
  return {
    account: publicAccountShape(account),
    duplicate: await duplicateLinks(db, principal, account),
    imported,
    channels,
    holds: hostHolds(account, channels, activitiesSnap.docs.some((doc) =>
      doc.data().type === "outreach_sent_manual")),
    organizerSummary: {
      name: safeString(organizer.name, 160) ?? account.name,
      city: safeString(organizer.cityName, 160),
      market: safeString(organizer.locationMarketId, 96),
      marketLabel: account.marketLabel ?? null,
      eventTypes: account.eventTypes,
      appVisibility: safeString(organizer.appVisibility, 40),
      claimStatus: safeString(
        (organizer.claim as Record<string, unknown> | undefined)?.state,
        40,
      ),
      lifecycle: salesLifecycle(factsSnap.data()),
    },
    tasks,
    opportunities: readRecords(opportunitiesSnap.docs,
      validateSalesOpportunityDocument).map(
      ({data}) => data,
    ),
    activities: readRecords(activitiesSnap.docs,
      validateSalesActivityDocument).map(({data}) => data),
    customValues: valuesSnap.docs
      .map((doc) => doc.data())
      .filter(
        (value) =>
          !principal.clientId || principal.fieldIds?.includes(value.fieldId),
      ),
  };
}

async function listRecords<T extends { organizerId: string }>(
  db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal,
  collection: string,
  validate: ValidateFunction<T>,
  input: Record<string, unknown>,
  filterFields: string[],
  now: string,
): Promise<Record<string, unknown>> {
  const limit = Number(input.limit ?? 25);
  const scope = scopeIds(principal);
  const cursorState = decodeCursor(input.cursor, principal, collection, input);
  const sortField = collection === taskCollection ? "dueAt" : "nextStepAt";
  let query: FirebaseFirestore.Query = db.collection(collection);
  if (scope) query = query.where("organizerId", "in", scope);
  for (const field of filterFields) {
    if (typeof input[field] === "string") {
      query = query.where(field, "==", input[field]);
    }
  }
  if (typeof input.dueBefore === "string") {
    query = query.where(sortField, "<=",
      new Date(input.dueBefore).toISOString());
  }
  query = query
    .orderBy(sortField)
    .orderBy(admin.firestore.FieldPath.documentId());
  if (cursorState) {
    try {
      const [lastSort, lastId] = JSON.parse(cursorState) as [
        string | null,
        string,
      ];
      if (
        !(lastSort === null || typeof lastSort === "string") ||
        typeof lastId !== "string"
      ) {
        throw new Error();
      }
      query = query.startAfter(lastSort, lastId);
    } catch {
      throw new HttpsError("invalid-argument", "Sales page cursor is invalid.");
    }
  }
  const snapshot = await query.limit(limit + 1).get();
  let rows = readRecords(snapshot.docs.slice(0, limit), validate)
    .map(({data}) => data as T);
  if (collection === taskCollection) {
    const accountIds = [...new Set(rows.map((row) => row.organizerId))];
    const accounts = await Promise.all(
      accountIds.map(async (id) => {
        const snap = await db.collection(accountCollection).doc(id).get();
        return [id, snap.exists ? requiredAccount(snap) : null] as const;
      }),
    );
    const byId = new Map(accounts);
    rows = (await filterVisibleTasks(
      db,
      byId,
      rows as unknown as SalesTask[],
      now,
    )) as unknown as T[];
  }
  return {
    rows,
    nextCursor:
      snapshot.size > limit ?
        encodeCursor(
          JSON.stringify([
            snapshot.docs[limit - 1].get(sortField) ?? null,
            snapshot.docs[limit - 1].id,
          ]),
          principal,
          collection,
          input,
        ) :
        null,
  };
}

function visibleTask(account: SalesAccount, task: SalesTask): boolean {
  return (
    task.status !== "open" ||
    !outboundTaskKinds.has(task.kind) ||
    (account.suppressionStatus === "clear" && !account.duplicateReviewRequired)
  );
}

async function filterVisibleTasks(
  db: FirebaseFirestore.Firestore,
  accounts: Map<string, SalesAccount | null>,
  tasks: SalesTask[],
  now: string,
): Promise<SalesTask[]> {
  const pairs = [
    ...new Set(
      tasks
        .filter(
          (task) =>
            task.status === "open" &&
            outboundTaskKinds.has(task.kind) &&
            !task.sentActivityId &&
            task.contactId,
        )
        .map((task) => `${task.organizerId}\u0000${task.contactId}`),
    ),
  ];
  const reviews = await Promise.all(
    pairs.map(async (key) => {
      const [organizerId, contactId] = key.split("\u0000");
      return [
        key,
        await hasCurrentDraftContact(db, organizerId, contactId, now),
      ] as const;
    }),
  );
  const reviewed = new Map(reviews);
  return tasks.filter((task) => {
    const account = accounts.get(task.organizerId);
    if (!account || !visibleTask(account, task)) return false;
    if (task.status !== "open" || !outboundTaskKinds.has(task.kind)) {
      return true;
    }
    // A message already went out, so its follow-up stands on its own.
    if (task.sentActivityId) return true;
    return (
      !!task.contactId &&
      reviewed.get(`${task.organizerId}\u0000${task.contactId}`) === true
    );
  });
}

function publicAccountShape(
  account: SalesAccount,
): Pick<
  SalesAccount,
  | "organizerId"
  | "revision"
  | "researchStatus"
  | "assignedOwnerUid"
  | "summary"
  | "nextAction"
  | "suppressionStatus"
  | "suppressionReason"
  | "suppressionAt"
  | "duplicateReviewRequired"
> {
  return {
    organizerId: account.organizerId,
    revision: account.revision,
    researchStatus: account.researchStatus,
    assignedOwnerUid: account.assignedOwnerUid,
    summary: account.summary,
    nextAction: account.nextAction,
    suppressionStatus: account.suppressionStatus,
    suppressionReason: account.suppressionReason ?? null,
    suppressionAt: account.suppressionAt ?? null,
    duplicateReviewRequired: account.duplicateReviewRequired,
  };
}

function requiredAccount(
  snap: FirebaseFirestore.DocumentSnapshot,
): SalesAccount {
  if (!snap.exists) {
    throw new HttpsError("not-found", "Sales account not found.");
  }
  const account = readRecord(snap, validateOrganizerSalesAccountDocument);
  if (
    account.schemaVersion !== 1 ||
    account.classification !== "sales_private"
  ) {
    throw new HttpsError(
      "failed-precondition",
      "Sales account contract is invalid.",
    );
  }
  return account;
}

function expectRevision(actual: number, expected: number): void {
  if (actual !== expected) {
    throw salesError("aborted", "record_changed",
      `Record changed since review; current revision is ${actual}.`,
      "Read the record again, then retry with its current revision and a " +
      "new requestId.");
  }
}

function assertOpportunityTransition(
  previous: SalesOpportunityStage | null,
  next: SalesOpportunityStage,
  nextStep: string | null,
  nextStepAt: string | null,
  transitionReason?: string,
  hasFinanceProof = false,
): void {
  if (
    previous &&
    terminalOpportunityStages.has(previous) &&
    previous !== next &&
    !(previous === "closed_lost" && transitionReason?.trim())
  ) {
    throw new HttpsError(
      "failed-precondition",
      "A closed opportunity requires a separate reopen decision.",
    );
  }
  if (previous === "closed_lost" && previous !== next &&
    (!nextStep?.trim() || !nextStepAt)) {
    throw new HttpsError("failed-precondition",
      "Reopening requires a dated next step.");
  }
  if (
    [
      "contacted",
      "in_conversation",
      "demo_arranged",
      "pilot_agreed",
      "pilot_running",
      "commercial_discussion",
    ].includes(next) &&
    (!nextStep || !nextStepAt)
  ) {
    throw salesError("failed-precondition", "next_step_required",
      "Active opportunity stage requires a dated next step.",
      "Send nextStep and nextStepAt with the stage.");
  }
  if (next === "closed_won" && !hasFinanceProof) {
    throw new HttpsError(
      "failed-precondition",
      "Closed won requires current finance evidence.",
    );
  }
}

function assertFieldValue(field: SalesCustomField, value: unknown): void {
  if (value === null) return;
  const valid =
    field.type === "string" ?
      typeof value === "string" && value.length <= 500 :
      field.type === "number" ?
        typeof value === "number" && Number.isFinite(value) :
        field.type === "boolean" ?
          typeof value === "boolean" :
          field.type === "date" ?
            isCalendarDate(value) :
            typeof value === "string" && field.enumOptions.includes(value);
  if (!valid) {
    throw new HttpsError(
      "invalid-argument",
      "Custom field value does not match its private field definition.",
    );
  }
}

function isCalendarDate(value: unknown): boolean {
  if (typeof value !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(value)) {
    return false;
  }
  const date = new Date(`${value}T00:00:00.000Z`);
  return (
    !Number.isNaN(date.getTime()) && date.toISOString().slice(0, 10) === value
  );
}

function authorize(
  principal: SalesPrincipal,
  action: string,
  organizerId: string | null,
): void {
  const employee =
    principal.roles.some((role) =>
      ["admin", "adminOwner", "salesStaff"].includes(role));
  if (!employee || !principal.uid) {
    throw new HttpsError(
      "permission-denied",
      "Current employee authority is required for Sales.",
    );
  }
  if (isAssignedSalesStaff(principal)) {
    if (!(SALES_STAFF_ACTIONS as readonly string[]).includes(action) ||
        !Array.isArray(principal.organizerIds) ||
        principal.organizerIds.length > maxScopedOrganizers) {
      throw new HttpsError("permission-denied",
        "Action is outside assigned Sales staff authority.");
    }
  }
  if (principal.clientId &&
    (action.startsWith("commercial.") ||
      action.startsWith("imports.history.") ||
      ["evidence.add", "evidence.reviewProposal"].includes(action))) {
    throw new HttpsError("permission-denied",
      "Evidence review requires a current employee session.");
  }
  if (principal.allowedActions && !principal.allowedActions.includes(action)) {
    throw new HttpsError(
      "permission-denied",
      "Sales action is outside delegation.",
    );
  }
  if (principal.clientId) {
    if (
      !principal.delegationId ||
      !principal.allowedActions ||
      !Array.isArray(principal.organizerIds) ||
      principal.organizerIds.length > maxScopedOrganizers
    ) {
      throw new HttpsError(
        "permission-denied",
        "Sales delegation scope is incomplete.",
      );
    }
  }
  // A queue-wide client reaches only the outreach queue, whose messages an
  // employee has already approved one by one, and the replies to the ones it
  // sent (logActivity).
  if (principal.queueWide &&
      (!principal.clientId || !QUEUE_WIDE_ACTIONS.includes(action))) {
    throw new HttpsError("permission-denied",
      "A queue delegation covers only the outreach queue.");
  }
  if (principal.allHosts &&
      (!principal.clientId || principal.queueWide ||
        principal.organizerIds?.length)) {
    throw new HttpsError("permission-denied",
      "Sales delegation scope is incomplete.");
  }
  if (
    principal.organizerIds &&
    organizerId &&
    !principal.queueWide &&
    !principal.allHosts &&
    !principal.organizerIds.includes(organizerId)
  ) {
    throw new HttpsError(
      "permission-denied",
      "Organizer is outside Sales scope.",
    );
  }
}

function requireDelegationHooks(
  principal: SalesPrincipal,
  deps: SalesServiceDeps,
  mutation: boolean,
): void {
  if (
    principal.clientId &&
    (!deps.authorizeInTransaction || !deps.authorizeRead)
  ) {
    throw new HttpsError(
      "permission-denied",
      "Delegated Sales authority needs a trusted fresh check.",
    );
  }
  if (isAssignedSalesStaff(principal) &&
      !(mutation ? deps.authorizeInTransaction : deps.authorizeRead)) {
    throw new HttpsError("permission-denied",
      "Fresh Sales staff authentication is required.");
  }
}

function scopeIds(principal: SalesPrincipal): string[] | null {
  if (!principal.organizerIds && !principal.clientId) return null;
  if (principal.allHosts) return null;
  const scope = [...new Set(principal.organizerIds ?? [])];
  if (scope.length === 0 || scope.length > maxScopedOrganizers) {
    throw new HttpsError(
      "permission-denied",
      "No bounded organizer scope is available.",
    );
  }
  return scope;
}

function assertFieldScope(principal: SalesPrincipal, fieldId: string): void {
  if (principal.clientId && !principal.fieldIds?.includes(fieldId)) {
    throw new HttpsError("permission-denied", "Field is outside delegation.");
  }
}

/** What the action returned, its messages with their links again. */
async function fromReceipt(db: FirebaseFirestore.Firestore,
  receipt: SalesActionReceipt): Promise<Record<string, unknown>> {
  const result = receipt.result as Record<string, unknown>;
  return receipt.action === "outreach.next" && Array.isArray(result.items) ?
    {...result, items: await Promise.all(result.items.map((item) =>
      messageFromReceipt(db, item)))} : result;
}

function assertReceiptScope(
  principal: SalesPrincipal,
  receipt: SalesActionReceipt,
): void {
  if (
    receipt.actorUid !== principal.uid ||
    (receipt.clientId ?? null) !== (principal.clientId ?? null) ||
    (receipt.clientAuthUid ?? null) !== (principal.clientAuthUid ?? null) ||
    (receipt.delegationId ?? null) !== (principal.delegationId ?? null)
  ) {
    throw new HttpsError(
      "permission-denied",
      "Receipt belongs to another Sales scope.",
    );
  }
  if (
    receipt.action === "fields.create" ||
    receipt.action === "fields.setValue"
  ) {
    const result = receipt.result as {
      field?: { fieldId?: string };
      fieldId?: string;
    };
    const fieldId = result.field?.fieldId ?? result.fieldId;
    if (fieldId) assertFieldScope(principal, fieldId);
  }
}

function safeString(value: unknown, maxLength: number): string | null {
  return typeof value === "string" &&
    value.length > 0 &&
    value.length <= maxLength ?
    value :
    null;
}

function sha(value: string): string {
  return createHash("sha256").update(value).digest("hex");
}

function canonicalJson(value: unknown): string {
  if (Array.isArray(value)) return `[${value.map(canonicalJson).join(",")}]`;
  if (value && typeof value === "object") {
    return `{${Object.entries(value)
      .sort(([a], [b]) => a.localeCompare(b))
      .map(([key, child]) => `${JSON.stringify(key)}:${canonicalJson(child)}`)
      .join(",")}}`;
  }
  return JSON.stringify(value);
}

function revisionOfResult(result: Record<string, unknown>): number | null {
  for (const value of Object.values(result)) {
    if (
      value &&
      typeof value === "object" &&
      typeof (value as { revision?: unknown }).revision === "number"
    ) {
      return (value as { revision: number }).revision;
    }
  }
  return typeof result.revision === "number" ? result.revision : null;
}

function cursorHash(
  principal: SalesPrincipal,
  action: string,
  input: Record<string, unknown>,
): string {
  const filters = {...input};
  delete filters.cursor;
  return sha(
    canonicalJson({
      actorUid: principal.uid,
      clientId: principal.clientId ?? null,
      delegationId: principal.delegationId ?? null,
      organizerIds: principal.organizerIds ?? null,
      allHosts: principal.allHosts ?? false,
      action,
      filters,
    }),
  );
}

function encodeCursor(
  lastId: string,
  principal: SalesPrincipal,
  action: string,
  input: Record<string, unknown>,
): string {
  return Buffer.from(
    JSON.stringify({
      v: 1,
      lastId,
      scopeHash: cursorHash(principal, action, input),
    }),
  ).toString("base64url");
}

function decodeCursor(
  value: unknown,
  principal: SalesPrincipal,
  action: string,
  input: Record<string, unknown>,
): string | null {
  if (value === undefined) return null;
  try {
    const decoded = JSON.parse(
      Buffer.from(value as string, "base64url").toString("utf8"),
    );
    if (
      decoded.v !== 1 ||
      typeof decoded.lastId !== "string" ||
      decoded.scopeHash !== cursorHash(principal, action, input)
    ) {
      throw new Error();
    }
    return decoded.lastId;
  } catch {
    throw new HttpsError(
      "invalid-argument",
      "Sales cursor does not match this query and scope.",
    );
  }
}
