import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {adminRolesFromToken, requireAdminRole} from "../../platform/access/adminAuth";
import {listingSuppressionHmacKey} from "../../platform/listingSuppressions/registry";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {
  assertSalesFinanceAuthority,
  executeSalesAction,
  executeSalesRead,
  type SalesServiceDeps,
} from "./service";
import type {
  SalesMutationAction,
  SalesPrincipal,
  SalesReadAction,
} from "./types";
import {assignedSalesAccountIds, assertSalesStaffAccount,
  assertSalesStaffScope, isAssignedSalesStaff,
  salesActionPolicy, SALES_OWNER_READS, SALES_STAFF_ACTIONS} from
  "./staffAccess";
import {salesActionValidator, salesReadValidator} from "./schemas";
import {callableWithLimits, callableWithSecrets} from
  "../../platform/callables/callable";

const allowedRoles = ["admin", "adminOwner", "salesStaff"] as const;
const callableLimits = {
  concurrency: 20,
  maxInstances: 10,
  memory: "256MiB" as const,
  timeoutSeconds: 30,
};

/** Current Auth state is authoritative after the initial token gate. */
export async function currentSalesEmployee(
  request: CallableRequest<unknown>,
  getUser: (uid: string) => Promise<{
    disabled: boolean;
    customClaims?: Record<string, unknown>;
    tokensValidAfterTime?: string;
  }> = (uid) => admin.auth().getUser(uid),
  assignedIds: (uid: string) => Promise<string[]> =
  (uid) => assignedSalesAccountIds(admin.firestore(), uid),
): Promise<SalesPrincipal> {
  const initial = requireAdminRole(request, allowedRoles);
  const user = await getUser(initial.uid);
  if (user.disabled) {
    throw new HttpsError(
      "permission-denied",
      "Sales employee account is disabled.",
    );
  }
  const roles = adminRolesFromToken(user.customClaims);
  if (!roles.some((role) =>
    (allowedRoles as readonly string[]).includes(role))) {
    throw new HttpsError(
      "permission-denied",
      "Current Sales role is required.",
    );
  }
  const authTime = request.auth?.token.auth_time;
  const validAfter = user.tokensValidAfterTime ?
    Date.parse(user.tokensValidAfterTime) :
    0;
  if (
    typeof authTime !== "number" ||
    !Number.isFinite(authTime) ||
    !Number.isFinite(validAfter) ||
    authTime * 1000 < validAfter
  ) {
    throw new HttpsError(
      "permission-denied",
      "Sales session has been revoked.",
    );
  }
  const principal: SalesPrincipal = {uid: initial.uid, roles};
  if (isAssignedSalesStaff(principal)) {
    principal.organizerIds = await assignedIds(initial.uid);
    principal.allowedActions = SALES_STAFF_ACTIONS;
  }
  return principal;
}

/** Resolves the current Sales principal and runs a read. */
export async function handleRead(
  action: SalesReadAction,
  request: CallableRequest<unknown>,
): Promise<Record<string, unknown>> {
  const principal = await currentSalesEmployee(request);
  if ((SALES_OWNER_READS as readonly string[]).includes(action) &&
      !principal.roles.includes("adminOwner")) {
    throw new HttpsError("permission-denied",
      "Current Admin Owner authority is required for compensation.");
  }
  const db = admin.firestore();
  await checkRateLimit(db, principal.uid, `sales:${action}`, {
    maxRequests: 60,
    windowMs: 60_000,
  });
  const deps: SalesServiceDeps = {
    firestore: () => db,
    now: () => new Date(),
    authorizeRead: async (_db, _principal, readAction, organizerId) => {
      const current = await currentSalesEmployee(request);
      if (isAssignedSalesStaff(principal) !== isAssignedSalesStaff(current)) {
        throw new HttpsError("permission-denied",
          "Sales role changed; sign in again.");
      }
      if (organizerId) await assertSalesStaffAccount(db, current, organizerId);
      else await assertSalesStaffScope(db, principal);
      if ((SALES_OWNER_READS as readonly string[]).includes(readAction) &&
          !current.roles.includes("adminOwner")) {
        throw new HttpsError("permission-denied",
          "Current Admin Owner authority is required for compensation.");
      }
      if (readAction === "imports.compensation.apply" ||
          readAction === "imports.history.apply" ||
          readAction === "commercial.finance.attest") {
        assertSalesFinanceAuthority(current, readAction, null);
      }
    },
  };
  return executeSalesRead(principal, action, request.data, deps);
}

/** Resolves the current Sales principal and runs an action. */
export async function handleAction(
  action: SalesMutationAction,
  request: CallableRequest<unknown>,
): Promise<Record<string, unknown>> {
  const principal = await currentSalesEmployee(request);
  const db = admin.firestore();
  await checkRateLimit(db, principal.uid, `sales:${action}`, {
    maxRequests: 20,
    windowMs: 60_000,
  });
  const deps: SalesServiceDeps = {
    firestore: () => db,
    now: () => new Date(),
    authorizeInTransaction: async (
      tx, _db, _principal, _action, organizerId,
    ) => {
      const current = await currentSalesEmployee(request);
      if (isAssignedSalesStaff(principal) !== isAssignedSalesStaff(current)) {
        throw new HttpsError("permission-denied",
          "Sales role changed; sign in again.");
      }
      if (organizerId) {
        await assertSalesStaffAccount(db, current, organizerId, tx);
      }
      assertSalesFinanceAuthority(current, action, request.data);
    },
  };
  return executeSalesAction(principal, action, request.data, deps);
}

const read = (name: string, action: SalesReadAction) => ({
  name,
  policy: salesActionPolicy(action),
  input: salesReadValidator(action),
  handler: (request: CallableRequest<unknown>) => handleRead(action, request),
});
const write = (name: string, action: SalesMutationAction) => ({
  name,
  policy: salesActionPolicy(action),
  input: salesActionValidator(action),
  handler: (request: CallableRequest<unknown>) => handleAction(action, request),
});
// Import preview and apply hash identity keys to read the identity-lead index,
// so they alone bind the do-not-list key (docs/shadow_profiles.md). Memory is
// the 256 MiB default the other Sales callables name.

export const adminListSalesAccounts = callableWithLimits(
  callableLimits, read("adminListSalesAccounts", "hosts.search"));
export const adminGetSalesAccount = callableWithLimits(
  callableLimits, read("adminGetSalesAccount", "hosts.get"));
export const adminListSalesTasks = callableWithLimits(
  callableLimits, read("adminListSalesTasks", "tasks.list"));
export const adminListSalesOpportunities = callableWithLimits(
  callableLimits, read("adminListSalesOpportunities", "opportunities.list"));
export const adminListSalesCustomFields = callableWithLimits(
  callableLimits, read("adminListSalesCustomFields", "fields.list"));
export const adminGetSalesReceipt = callableWithLimits(
  callableLimits, read("adminGetSalesReceipt", "receipts.get"));
export const adminListSalesInboundIntents = callableWithLimits(
  callableLimits, read("adminListSalesInboundIntents", "intents.list"));
export const adminListSalesImports = callableWithLimits(
  callableLimits, read("adminListSalesImports", "imports.list"));
export const adminListSalesImportHosts = callableWithLimits(
  callableLimits, read("adminListSalesImportHosts", "imports.hosts"));
export const adminPreviewSalesImport = callableWithSecrets(
  [listingSuppressionHmacKey],
  {concurrency: 20, maxInstances: 10, timeoutSeconds: 120},
  read("adminPreviewSalesImport", "imports.preview"),
);
export const adminPreviewSalesImportCompensation = callableWithLimits(
  callableLimits,
  read("adminPreviewSalesImportCompensation", "imports.compensation.preview"));
export const adminListSalesContacts = callableWithLimits(
  callableLimits, read("adminListSalesContacts", "contacts.list"));
export const adminListSalesEvidence = callableWithLimits(
  callableLimits, read("adminListSalesEvidence", "evidence.list"));

export const adminCreateSalesAccount = callableWithLimits(
  callableLimits, write("adminCreateSalesAccount", "hosts.create"));
export const adminUpdateSalesAccount = callableWithLimits(
  callableLimits, write("adminUpdateSalesAccount", "hosts.update"));
export const adminUpsertSalesTask = callableWithLimits(
  callableLimits, write("adminUpsertSalesTask", "tasks.upsert"));
export const adminUpsertSalesOpportunity = callableWithLimits(
  callableLimits, write("adminUpsertSalesOpportunity", "opportunities.upsert"));
export const adminRecordSalesActivity = callableWithLimits(
  callableLimits, write("adminRecordSalesActivity", "activities.log"));
export const adminCreateSalesCustomField = callableWithLimits(
  callableLimits, write("adminCreateSalesCustomField", "fields.create"));
export const adminSetSalesCustomFieldValue = callableWithLimits(
  callableLimits, write("adminSetSalesCustomFieldValue", "fields.setValue"));
export const adminLinkSalesInboundIntent = callableWithLimits(
  callableLimits, write("adminLinkSalesInboundIntent", "intents.link"));
export const adminApplySalesImport = callableWithSecrets(
  [listingSuppressionHmacKey],
  {concurrency: 20, maxInstances: 10, timeoutSeconds: 30},
  write("adminApplySalesImport", "imports.apply"),
);
export const adminApplySalesImportCompensation = callableWithLimits(
  callableLimits,
  write("adminApplySalesImportCompensation", "imports.compensation.apply"));
export const adminUpsertSalesContact = callableWithLimits(
  callableLimits, write("adminUpsertSalesContact", "contacts.upsert"));
export const adminAddSalesEvidence = callableWithLimits(
  callableLimits, write("adminAddSalesEvidence", "evidence.add"));
export const adminSetSalesAccountSuppression = callableWithLimits(
  callableLimits,
  write("adminSetSalesAccountSuppression", "accounts.setSuppression"));
export const adminSettleSalesDuplicate = callableWithLimits(
  callableLimits, write("adminSettleSalesDuplicate", "hosts.settleDuplicate"));
export const adminSetSalesContactability = callableWithLimits(
  callableLimits,
  write("adminSetSalesContactability", "contacts.setContactability"));

export const adminProposeSalesEvidence = callableWithLimits(
  callableLimits, write("adminProposeSalesEvidence", "evidence.propose"));
export const adminReviewSalesEvidenceProposal = callableWithLimits(
  callableLimits,
  write("adminReviewSalesEvidenceProposal", "evidence.reviewProposal"));
export const adminListSalesEvidenceProposals = callableWithLimits(
  callableLimits,
  read("adminListSalesEvidenceProposals", "evidenceProposals.list"));

export const adminGetSalesCommercialDetail = callableWithLimits(
  callableLimits, read("adminGetSalesCommercialDetail", "commercial.detail"));
export const adminListSalesCommercialReport = callableWithLimits(
  callableLimits, read("adminListSalesCommercialReport", "commercial.report"));
export const adminUpsertSalesPilotPlan = callableWithLimits(
  callableLimits,
  write("adminUpsertSalesPilotPlan", "commercial.pilots.upsert"));
export const adminReviseSalesQuote = callableWithLimits(
  callableLimits, write("adminReviseSalesQuote", "commercial.quotes.revise"));
export const adminApproveSalesQuote = callableWithLimits(
  callableLimits, write("adminApproveSalesQuote", "commercial.quotes.approve"));
export const adminAcceptSalesQuote = callableWithLimits(
  callableLimits, write("adminAcceptSalesQuote", "commercial.quotes.accept"));

export const adminAttestSalesHostSettlement = callableWithLimits(
  callableLimits,
  write("adminAttestSalesHostSettlement", "commercial.finance.attest"));

export const adminPreviewSalesImportHistory = callableWithLimits(
  callableLimits,
  read("adminPreviewSalesImportHistory", "imports.history.preview"));
export const adminApplySalesImportHistory = callableWithLimits(
  callableLimits,
  write("adminApplySalesImportHistory", "imports.history.apply"));
export const adminListSalesImportHistory = callableWithLimits(
  callableLimits, read("adminListSalesImportHistory", "imports.history.list"));
export const adminListSalesImportHistoryRows = callableWithLimits(
  callableLimits,
  read("adminListSalesImportHistoryRows", "imports.history.rows.list"));
