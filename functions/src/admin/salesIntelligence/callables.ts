/* eslint-disable max-len */
import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {callableWithLimits, checkedByHandler} from "../../platform/callables/callable";
import {adminOwner, salesTeam, type RequestPolicy} from "../../platform/callables/policies";
import {checkRateLimit} from "../../shared/rateLimit";
import {currentSalesEmployee} from "../sales/callables";
import type {SalesPrincipal} from "../sales/types";
import {assertSalesStaffScope, isAssignedSalesStaff} from "../sales/staffAccess";
import {getDraftJob} from "./job";
import {generateSalesOutreachDraft} from "./runtime";
import {buildOutreachInput, copyOutreachDraft, getIntelligenceCatalog,
  getIntelligenceScore, getOutreachDraft, listOutreachDrafts,
  reviewIntelligenceClause, reviewOutreachDraft,
  saveFactorAssessment,
  saveIntelligenceClause, saveIntelligencePolicy,
  saveScoreSnapshot, type IntelligenceDeps} from "./service";

const limits = {concurrency: 10, maxInstances: 5,
  memory: "256MiB" as const, timeoutSeconds: 30};

export async function intelligenceContext(request: CallableRequest<unknown>, action: string,
  mutation: boolean): Promise<{principal: SalesPrincipal; deps: IntelligenceDeps}> {
  const principal = await currentSalesEmployee(request);
  const db = admin.firestore();
  await checkRateLimit(db, principal.uid, `sales-intelligence:${action}`,
    {maxRequests: action === "draft.generate" ? 5 : mutation ? 15 : 40,
      windowMs: 60_000});
  return {principal, deps: {db, now: () => new Date(),
    authorize: async (_principal, owner) => {
      const current = await currentSalesEmployee(request);
      if (isAssignedSalesStaff(_principal) !== isAssignedSalesStaff(current)) {
        throw new HttpsError("permission-denied", "Sales role changed; sign in again.");
      }
      await assertSalesStaffScope(db, _principal);
      if (owner && !current.roles.includes("adminOwner")) {
        throw new HttpsError("permission-denied", "Admin Owner review is required.");
      }
    }}};
}
type Service = (deps: IntelligenceDeps, principal: SalesPrincipal,
  payload: unknown) => Promise<unknown>;
// The assistant's connected clients reach these services too, so each service
// asks for the role again.
const serve = (mutation: boolean, policy: RequestPolicy) =>
  (name: string, action: string, service: Service) => ({
    name, policy, input: checkedByHandler,
    handler: async (request: CallableRequest<unknown>) => {
      const {principal, deps} = await intelligenceContext(request, action, mutation);
      return service(deps, principal, request.data);
    },
  });
const read = serve(false, salesTeam);
const write = serve(true, salesTeam);
const ownerWrite = serve(true, adminOwner);

export const adminSaveSalesIntelligencePolicy = callableWithLimits(limits,
  ownerWrite("adminSaveSalesIntelligencePolicy", "policy.save", saveIntelligencePolicy));
export const adminSaveSalesFactorAssessment = callableWithLimits(limits,
  write("adminSaveSalesFactorAssessment", "assessment.save", saveFactorAssessment));
export const adminSaveSalesIntelligenceClause = callableWithLimits(limits,
  write("adminSaveSalesIntelligenceClause", "clause.save", saveIntelligenceClause));
export const adminReviewSalesIntelligenceClause = callableWithLimits(limits,
  ownerWrite("adminReviewSalesIntelligenceClause", "clause.review", reviewIntelligenceClause));
export const adminSaveSalesScoreSnapshot = callableWithLimits(limits,
  write("adminSaveSalesScoreSnapshot", "score.snapshot", saveScoreSnapshot));
export const adminReviewSalesOutreachDraft = callableWithLimits(limits,
  write("adminReviewSalesOutreachDraft", "draft.review", reviewOutreachDraft));
export const adminCopySalesOutreachDraft = callableWithLimits(limits,
  write("adminCopySalesOutreachDraft", "draft.copy", copyOutreachDraft));
export const adminGenerateSalesOutreachDraft = callableWithLimits(limits,
  write("adminGenerateSalesOutreachDraft", "draft.generate", generateSalesOutreachDraft));
export const adminGetSalesIntelligenceScore = callableWithLimits(limits,
  read("adminGetSalesIntelligenceScore", "score.get", getIntelligenceScore));
export const adminGetSalesIntelligenceCatalog = callableWithLimits(limits,
  read("adminGetSalesIntelligenceCatalog", "catalog.get", getIntelligenceCatalog));
export const adminBuildSalesOutreachInput = callableWithLimits(limits,
  read("adminBuildSalesOutreachInput", "draft.input", buildOutreachInput));
export const adminGetSalesOutreachDraftJob = callableWithLimits(limits,
  read("adminGetSalesOutreachDraftJob", "draft.job", getDraftJob));
export const adminGetSalesOutreachDraft = callableWithLimits(limits,
  read("adminGetSalesOutreachDraft", "draft.get", getOutreachDraft));
export const adminListSalesOutreachDrafts = callableWithLimits(limits,
  read("adminListSalesOutreachDrafts", "draft.list", listOutreachDrafts));
