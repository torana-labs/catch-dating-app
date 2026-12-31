import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {callableWithLimits, checkedByHandler} from
  "../../../platform/callables/callable";
import {adminOwner} from "../../../platform/callables/policies";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {currentSalesEmployee} from "../callables";
import type {SalesPrincipal} from "../types";
import {applySalesPrivacyBatch, getSalesPrivacyCase,
  previewSalesPrivacyPlan, restrictSalesOrganizer,
  reviewSalesPrivacyPlan, reviewSalesPrivacyPolicy,
  type PrivacyDeps} from "./service";

const limits = {concurrency: 6, maxInstances: 3,
  memory: "512MiB" as const, timeoutSeconds: 120};

async function context(request: CallableRequest<unknown>, action: string):
Promise<{principal: SalesPrincipal; deps: PrivacyDeps}> {
  const principal = await currentSalesEmployee(request);
  if (!principal.roles.includes("adminOwner") || principal.clientId) {
    throw new HttpsError("permission-denied",
      "Current Admin Owner authority is required for Sales privacy.");
  }
  const db = admin.firestore();
  await checkRateLimit(db, principal.uid, `sales-privacy:${action}`,
    {maxRequests: 12, windowMs: 60_000});
  return {principal, deps: {db, now: () => new Date(),
    authorizeOwner: async () => {
      const current = await currentSalesEmployee(request);
      if (!current.roles.includes("adminOwner") || current.clientId) {
        throw new HttpsError("permission-denied",
          "Current Admin Owner authority is required for Sales privacy.");
      }
    }}};
}

const privacy = (name: string, action: string, run: (deps: PrivacyDeps,
  principal: SalesPrincipal, input: unknown) => Promise<unknown>) => ({
  name,
  policy: adminOwner,
  input: checkedByHandler,
  handler: async (request: CallableRequest<unknown>) => {
    const {deps, principal} = await context(request, action);
    return run(deps, principal, request.data);
  },
});

export const adminReviewSalesPrivacyPolicy = callableWithLimits(limits,
  privacy("adminReviewSalesPrivacyPolicy", "policy.review",
    reviewSalesPrivacyPolicy));
export const adminRestrictSalesOrganizer = callableWithLimits(limits,
  privacy("adminRestrictSalesOrganizer", "organizer.restrict",
    restrictSalesOrganizer));
export const adminPreviewSalesPrivacyPlan = callableWithLimits(limits,
  privacy("adminPreviewSalesPrivacyPlan", "plan.preview",
    previewSalesPrivacyPlan));
export const adminReviewSalesPrivacyPlan = callableWithLimits(limits,
  privacy("adminReviewSalesPrivacyPlan", "plan.review",
    reviewSalesPrivacyPlan));
export const adminApplySalesPrivacyBatch = callableWithLimits(limits,
  privacy("adminApplySalesPrivacyBatch", "batch.apply",
    applySalesPrivacyBatch));
export const adminGetSalesPrivacyCase = callableWithLimits(limits,
  privacy("adminGetSalesPrivacyCase", "case.get",
    getSalesPrivacyCase));
