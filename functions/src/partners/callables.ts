import {
  validateGetSalesPartnerDemoReviewsCallablePayload,
} from "../shared/generated/validators/getSalesPartnerDemoReviewsInput";
import {
  validateProposeSalesPartnerDemoWordingCallablePayload,
} from "../shared/generated/validators/proposeSalesPartnerDemoWordingInput";
import {
  listPartnerDemoReviews,
  proposePartnerDemoWording,
} from "../salesDemo/partnerReview";
import {
  validateGenerateSalesPartnerOutreachCallablePayload,
} from "../shared/generated/validators/generateSalesPartnerOutreachInput";
import {
  validateGetSalesPartnerOutreachJobCallablePayload,
} from "../shared/generated/validators/getSalesPartnerOutreachJobInput";
import {
  validateGetSalesPartnerOutreachDraftCallablePayload,
} from "../shared/generated/validators/getSalesPartnerOutreachDraftInput";
import {
  validateReviewSalesPartnerOutreachDraftCallablePayload,
} from "../shared/generated/validators/reviewSalesPartnerOutreachDraftInput";
import {
  validateCopySalesPartnerOutreachDraftCallablePayload,
} from "../shared/generated/validators/copySalesPartnerOutreachDraftInput";
import {generatePartnerOutreachDraft} from "../admin/salesIntelligence/runtime";
import {getPartnerDraftJob} from "../admin/salesIntelligence/job";
import {
  copyPartnerOutreachDraft,
  getPartnerOutreachDraft,
  getPartnerPreparation,
  recordPartnerManualSend,
  reviewPartnerOutreachDraft,
} from "../admin/salesIntelligence/service";
import {
  validateGetSalesPartnerPreparationCallablePayload,
} from "../shared/generated/validators/getSalesPartnerPreparationInput";
import {
  validateRecordSalesPartnerManualSendCallablePayload,
} from "../shared/generated/validators/recordSalesPartnerManualSendInput";
import type {ValidateFunction} from "ajv";
import {validateCallableWithAjv} from "../shared/validation";
import {
  validateRegisterSalesPartnerCallablePayload,
} from "../shared/generated/validators/registerSalesPartnerInput";
import {
  validateNominateSalesOrganizerCallablePayload,
} from "../shared/generated/validators/nominateSalesOrganizerInput";
import {
  validateUpdateSalesPartnerAssignmentCallablePayload,
} from "../shared/generated/validators/updateSalesPartnerAssignmentInput";
import {
  validateGetSalesPartnerWorkspaceCallablePayload,
} from "../shared/generated/validators/getSalesPartnerWorkspaceInput";
import {
  validateDecideSalesPartnerAssignmentCallablePayload,
} from "../shared/generated/validators/decideSalesPartnerAssignmentInput";
import {
  validateAdminAssignSalesPartnerCallablePayload,
} from "../shared/generated/validators/adminAssignSalesPartnerInput";
import {
  validateAdminRevokeSalesPartnerAccessCallablePayload,
} from "../shared/generated/validators/adminRevokeSalesPartnerAccessInput";
import {
  validateAdminGetSalesPartnerAccessCallablePayload,
} from "../shared/generated/validators/adminGetSalesPartnerAccessInput";
import * as admin from "firebase-admin";
import {
  CallableRequest,
  HttpsError,
} from "firebase-functions/v2/https";
import {requireAuth} from "../shared/auth";
import {callableWithLimits} from "../platform/callables/callable";
import {salesManagers, salesPartners, signedIn, type RequestPolicy} from
  "../platform/callables/policies";
import {checkRateLimit} from "../shared/rateLimit";
import {currentSalesEmployee} from "../admin/sales/callables";
import {adminRolesFromToken} from "../platform/adminAuth";
import type {PartnerActor, PartnerDeps} from "./model";
import {
  assignPartner,
  decideAssignment,
  getPartnerAccess,
  getPartnerWorkspace,
  nominateOrganizer,
  registerPartner,
  revokePartnerAccess,
  updateAssignment,
} from "./service";

export async function currentPartnerActor(
  request: CallableRequest<unknown>,
  getUser = (uid: string) => admin.auth().getUser(uid),
): Promise<PartnerActor> {
  const uid = requireAuth(request);
  const user = await getUser(uid);
  const authTime = request.auth?.token.auth_time;
  const validAfter = user.tokensValidAfterTime ?
    Date.parse(user.tokensValidAfterTime) :
    0;
  if (
    user.disabled ||
    typeof authTime !== "number" ||
    !Number.isSafeInteger(authTime) ||
    !Number.isFinite(validAfter) ||
    authTime * 1000 < validAfter
  ) {
    throw new HttpsError(
      "permission-denied",
      "Partner session was revoked; sign in again.",
    );
  }
  return {uid, roles: adminRolesFromToken(user.customClaims)};
}
const limits = {
  concurrency: 10,
  maxInstances: 5,
  memory: "256MiB" as const,
  timeoutSeconds: 30,
};

/** One partner callable; `action` names its rate limit. */
function partner(
  name: string,
  action: string,
  policy: RequestPolicy,
  validator: ValidateFunction,
  service: (
    deps: PartnerDeps,
    actor: PartnerActor,
    payload: unknown,
  ) => Promise<unknown>,
  maxRequests = 20,
) {
  const currentActor = policy === salesManagers ?
    currentSalesEmployee : currentPartnerActor;
  return {name, policy, input: validator, handler: async (
    request: CallableRequest<unknown>,
  ) => {
    const payload = validateCallableWithAjv(request, validator);
    const actor = await currentActor(request);
    const db = admin.firestore();
    await checkRateLimit(db, actor.uid, `partner:${action}`, {
      maxRequests,
      windowMs: 60000,
    });
    return service({
      db,
      now: () => new Date(),
      checkAuth: async (expected, staff) => {
        const current = await (staff ?
          currentSalesEmployee(request) :
          currentPartnerActor(request));
        if (current.uid !== expected.uid) {
          throw new HttpsError(
            "permission-denied",
            "Partner identity changed.",
          );
        }
      },
    }, actor, payload);
  }};
}
export const registerSalesPartner = callableWithLimits(limits, partner(
  "registerSalesPartner", "register", signedIn,
  validateRegisterSalesPartnerCallablePayload, registerPartner, 20));
export const nominateSalesOrganizer = callableWithLimits(limits, partner(
  "nominateSalesOrganizer", "nominate", salesPartners,
  validateNominateSalesOrganizerCallablePayload, nominateOrganizer, 20));
export const getSalesPartnerWorkspace = callableWithLimits(limits, partner(
  "getSalesPartnerWorkspace", "workspace", salesPartners,
  validateGetSalesPartnerWorkspaceCallablePayload, getPartnerWorkspace, 20));
export const decideSalesPartnerAssignment = callableWithLimits(limits, partner(
  "decideSalesPartnerAssignment", "assignment.decide", salesPartners,
  validateDecideSalesPartnerAssignmentCallablePayload, decideAssignment, 20));
export const adminAssignSalesPartner = callableWithLimits(limits, partner(
  "adminAssignSalesPartner", "assign", salesManagers,
  validateAdminAssignSalesPartnerCallablePayload, assignPartner, 20));
export const adminRevokeSalesPartnerAccess = callableWithLimits(limits, partner(
  "adminRevokeSalesPartnerAccess", "revoke", salesManagers,
  validateAdminRevokeSalesPartnerAccessCallablePayload,
  revokePartnerAccess, 20));
export const adminGetSalesPartnerAccess = callableWithLimits(limits, partner(
  "adminGetSalesPartnerAccess", "access.get", salesManagers,
  validateAdminGetSalesPartnerAccessCallablePayload, getPartnerAccess, 60));

export const updateSalesPartnerAssignment = callableWithLimits(limits, partner(
  "updateSalesPartnerAssignment", "assignment.update", salesPartners,
  validateUpdateSalesPartnerAssignmentCallablePayload, updateAssignment, 20));

export const generateSalesPartnerOutreach = callableWithLimits(limits, partner(
  "generateSalesPartnerOutreach", "generateSalesPartnerOutreach", salesPartners,
  validateGenerateSalesPartnerOutreachCallablePayload,
  generatePartnerOutreachDraft, 5));
export const getSalesPartnerOutreachJob = callableWithLimits(limits, partner(
  "getSalesPartnerOutreachJob", "getSalesPartnerOutreachJob", salesPartners,
  validateGetSalesPartnerOutreachJobCallablePayload, getPartnerDraftJob, 20));
export const getSalesPartnerOutreachDraft = callableWithLimits(limits, partner(
  "getSalesPartnerOutreachDraft", "getSalesPartnerOutreachDraft", salesPartners,
  validateGetSalesPartnerOutreachDraftCallablePayload,
  getPartnerOutreachDraft, 20));
export const reviewSalesPartnerOutreachDraft = callableWithLimits(
  limits, partner(
    "reviewSalesPartnerOutreachDraft",
    "reviewSalesPartnerOutreachDraft", salesPartners,
    validateReviewSalesPartnerOutreachDraftCallablePayload,
    reviewPartnerOutreachDraft, 20));
export const copySalesPartnerOutreachDraft = callableWithLimits(limits, partner(
  "copySalesPartnerOutreachDraft",
  "copySalesPartnerOutreachDraft", salesPartners,
  validateCopySalesPartnerOutreachDraftCallablePayload,
  copyPartnerOutreachDraft, 20));
export const recordSalesPartnerManualSend = callableWithLimits(limits, partner(
  "recordSalesPartnerManualSend", "recordSalesPartnerManualSend", salesPartners,
  validateRecordSalesPartnerManualSendCallablePayload,
  recordPartnerManualSend, 20));
export const getSalesPartnerPreparation = callableWithLimits(limits, partner(
  "getSalesPartnerPreparation", "getSalesPartnerPreparation", salesPartners,
  validateGetSalesPartnerPreparationCallablePayload,
  getPartnerPreparation, 20));

export const getSalesPartnerDemoReviews = callableWithLimits(limits, partner(
  "getSalesPartnerDemoReviews", "demo.reviews", salesPartners,
  validateGetSalesPartnerDemoReviewsCallablePayload,
  listPartnerDemoReviews, 20));
export const proposeSalesPartnerDemoWording = callableWithLimits(
  limits, partner(
    "proposeSalesPartnerDemoWording", "demo.wording.propose", salesPartners,
    validateProposeSalesPartnerDemoWordingCallablePayload,
    proposePartnerDemoWording, 20));
