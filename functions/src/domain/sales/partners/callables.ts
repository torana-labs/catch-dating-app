import {
  validateGetSalesPartnerDemoReviewsCallablePayload,
} from "../../../platform/generated/validators/getSalesPartnerDemoReviewsInput";
import {
  validateProposeSalesPartnerDemoWordingCallablePayload,
} from "../../../platform/generated/validators/proposeSalesPartnerDemoWordingInput";
import {
  listPartnerDemoReviews,
  proposePartnerDemoWording,
} from "../salesDemo/partnerReview";
import {
  validateGenerateSalesPartnerOutreachCallablePayload,
} from "../../../platform/generated/validators/generateSalesPartnerOutreachInput";
import {
  validateGetSalesPartnerOutreachJobCallablePayload,
} from "../../../platform/generated/validators/getSalesPartnerOutreachJobInput";
import {
  validateGetSalesPartnerOutreachDraftCallablePayload,
} from "../../../platform/generated/validators/getSalesPartnerOutreachDraftInput";
import {
  validateReviewSalesPartnerOutreachDraftCallablePayload,
} from "../../../platform/generated/validators/reviewSalesPartnerOutreachDraftInput";
import {
  validateCopySalesPartnerOutreachDraftCallablePayload,
} from "../../../platform/generated/validators/copySalesPartnerOutreachDraftInput";
import {generatePartnerOutreachDraft} from "../salesIntelligence/runtime";
import {getPartnerDraftJob} from "../salesIntelligence/job";
import {
  copyPartnerOutreachDraft,
  getPartnerOutreachDraft,
  getPartnerPreparation,
  recordPartnerManualSend,
  reviewPartnerOutreachDraft,
} from "../salesIntelligence/service";
import {
  validateGetSalesPartnerPreparationCallablePayload,
} from "../../../platform/generated/validators/getSalesPartnerPreparationInput";
import {
  validateRecordSalesPartnerManualSendCallablePayload,
} from "../../../platform/generated/validators/recordSalesPartnerManualSendInput";
import type {ValidateFunction} from "ajv";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import {
  validateRegisterSalesPartnerCallablePayload,
} from "../../../platform/generated/validators/registerSalesPartnerInput";
import {
  validateNominateSalesOrganizerCallablePayload,
} from "../../../platform/generated/validators/nominateSalesOrganizerInput";
import {
  validateUpdateSalesPartnerAssignmentCallablePayload,
} from "../../../platform/generated/validators/updateSalesPartnerAssignmentInput";
import {
  validateGetSalesPartnerWorkspaceCallablePayload,
} from "../../../platform/generated/validators/getSalesPartnerWorkspaceInput";
import {
  validateDecideSalesPartnerAssignmentCallablePayload,
} from "../../../platform/generated/validators/decideSalesPartnerAssignmentInput";
import {
  validateAdminAssignSalesPartnerCallablePayload,
} from "../../../platform/generated/validators/adminAssignSalesPartnerInput";
import {
  validateAdminRevokeSalesPartnerAccessCallablePayload,
} from "../../../platform/generated/validators/adminRevokeSalesPartnerAccessInput";
import {
  validateAdminGetSalesPartnerAccessCallablePayload,
} from "../../../platform/generated/validators/adminGetSalesPartnerAccessInput";
import {
  validateAdminPreviewSalesPartnerMarketingCallablePayload,
} from "../../../platform/generated/validators/adminPreviewSalesPartnerMarketingInput";
import {
  validateAdminApproveSalesPartnerMarketingCallablePayload,
} from "../../../platform/generated/validators/adminApproveSalesPartnerMarketingInput";
import {
  validateAdminRevokeSalesPartnerMarketingCallablePayload,
} from "../../../platform/generated/validators/adminRevokeSalesPartnerMarketingInput";
import {
  validateGetSalesPartnerMarketingAssetsCallablePayload,
} from "../../../platform/generated/validators/getSalesPartnerMarketingAssetsInput";
import * as admin from "firebase-admin";
import {
  CallableRequest,
  HttpsError,
} from "firebase-functions/v2/https";
import {requireAuth} from "../../../platform/access/auth";
import {callableWithLimits} from "../../../platform/callables/callable";
import {salesManagers, salesPartners, signedIn, type RequestPolicy} from
  "../../../platform/callables/policies";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {currentSalesEmployee} from "../callables";
import {adminRolesFromToken} from "../../../platform/access/adminAuth";
import type {PartnerActor, PartnerDeps} from "./model";
import {
  assignPartner,
  decideAssignment,
  getPartnerAccess,
  getPartnerMarketingAssets,
  getPartnerWorkspace,
  nominateOrganizer,
  previewPartnerMarketingGrant,
  registerPartner,
  reviewPartnerMarketingGrant,
  revokePartnerAccess,
  revokePartnerMarketingGrant,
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

/** Who may call, with the check that reads their account again. */
interface Caller {
  policy: RequestPolicy;
  currentActor: (request: CallableRequest<unknown>) => Promise<PartnerActor>;
}
const newPartner: Caller =
  {policy: signedIn, currentActor: currentPartnerActor};
const approvedPartner: Caller =
  {policy: salesPartners, currentActor: currentPartnerActor};
const staff: Caller =
  {policy: salesManagers, currentActor: currentSalesEmployee};

/** One partner callable; `action` names its rate limit. */
function partner(
  name: string,
  action: string,
  {policy, currentActor}: Caller,
  validator: ValidateFunction,
  service: (
    deps: PartnerDeps,
    actor: PartnerActor,
    payload: unknown,
  ) => Promise<unknown>,
  maxRequests = 20,
) {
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
      checkAuth: async (expected, asStaff) => {
        const current = await (asStaff ?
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
  "registerSalesPartner", "register", newPartner,
  validateRegisterSalesPartnerCallablePayload, registerPartner, 20));
export const nominateSalesOrganizer = callableWithLimits(limits, partner(
  "nominateSalesOrganizer", "nominate", approvedPartner,
  validateNominateSalesOrganizerCallablePayload, nominateOrganizer, 20));
export const getSalesPartnerWorkspace = callableWithLimits(limits, partner(
  "getSalesPartnerWorkspace", "workspace", approvedPartner,
  validateGetSalesPartnerWorkspaceCallablePayload, getPartnerWorkspace, 20));
export const decideSalesPartnerAssignment = callableWithLimits(limits, partner(
  "decideSalesPartnerAssignment", "assignment.decide", approvedPartner,
  validateDecideSalesPartnerAssignmentCallablePayload, decideAssignment, 20));
export const adminAssignSalesPartner = callableWithLimits(limits, partner(
  "adminAssignSalesPartner", "assign", staff,
  validateAdminAssignSalesPartnerCallablePayload, assignPartner, 20));
export const adminRevokeSalesPartnerAccess = callableWithLimits(limits, partner(
  "adminRevokeSalesPartnerAccess", "revoke", staff,
  validateAdminRevokeSalesPartnerAccessCallablePayload,
  revokePartnerAccess, 20));
export const adminGetSalesPartnerAccess = callableWithLimits(limits, partner(
  "adminGetSalesPartnerAccess", "access.get", staff,
  validateAdminGetSalesPartnerAccessCallablePayload, getPartnerAccess, 60));

export const updateSalesPartnerAssignment = callableWithLimits(limits, partner(
  "updateSalesPartnerAssignment", "assignment.update", approvedPartner,
  validateUpdateSalesPartnerAssignmentCallablePayload, updateAssignment, 20));

export const generateSalesPartnerOutreach = callableWithLimits(limits, partner(
  "generateSalesPartnerOutreach", "generateSalesPartnerOutreach",
  approvedPartner,
  validateGenerateSalesPartnerOutreachCallablePayload,
  generatePartnerOutreachDraft, 5));
export const getSalesPartnerOutreachJob = callableWithLimits(limits, partner(
  "getSalesPartnerOutreachJob", "getSalesPartnerOutreachJob",
  approvedPartner,
  validateGetSalesPartnerOutreachJobCallablePayload, getPartnerDraftJob, 20));
export const getSalesPartnerOutreachDraft = callableWithLimits(limits, partner(
  "getSalesPartnerOutreachDraft", "getSalesPartnerOutreachDraft",
  approvedPartner,
  validateGetSalesPartnerOutreachDraftCallablePayload,
  getPartnerOutreachDraft, 20));
export const reviewSalesPartnerOutreachDraft = callableWithLimits(
  limits, partner(
    "reviewSalesPartnerOutreachDraft",
    "reviewSalesPartnerOutreachDraft", approvedPartner,
    validateReviewSalesPartnerOutreachDraftCallablePayload,
    reviewPartnerOutreachDraft, 20));
export const copySalesPartnerOutreachDraft = callableWithLimits(limits, partner(
  "copySalesPartnerOutreachDraft",
  "copySalesPartnerOutreachDraft", approvedPartner,
  validateCopySalesPartnerOutreachDraftCallablePayload,
  copyPartnerOutreachDraft, 20));
export const recordSalesPartnerManualSend = callableWithLimits(limits, partner(
  "recordSalesPartnerManualSend", "recordSalesPartnerManualSend",
  approvedPartner,
  validateRecordSalesPartnerManualSendCallablePayload,
  recordPartnerManualSend, 20));
export const getSalesPartnerPreparation = callableWithLimits(limits, partner(
  "getSalesPartnerPreparation", "getSalesPartnerPreparation",
  approvedPartner,
  validateGetSalesPartnerPreparationCallablePayload,
  getPartnerPreparation, 20));

export const getSalesPartnerDemoReviews = callableWithLimits(limits, partner(
  "getSalesPartnerDemoReviews", "demo.reviews", approvedPartner,
  validateGetSalesPartnerDemoReviewsCallablePayload,
  listPartnerDemoReviews, 20));
export const proposeSalesPartnerDemoWording = callableWithLimits(
  limits, partner(
    "proposeSalesPartnerDemoWording", "demo.wording.propose", approvedPartner,
    validateProposeSalesPartnerDemoWordingCallablePayload,
    proposePartnerDemoWording, 20));

// Letting a partner use approved wording about one organizer. Staff approve the
// exact words; the partner reads and copies them.
export const adminPreviewSalesPartnerMarketing = callableWithLimits(
  limits, partner(
    "adminPreviewSalesPartnerMarketing", "marketing.preview", staff,
    validateAdminPreviewSalesPartnerMarketingCallablePayload,
    previewPartnerMarketingGrant, 60));
export const adminApproveSalesPartnerMarketing = callableWithLimits(
  limits, partner(
    "adminApproveSalesPartnerMarketing", "marketing.approve", staff,
    validateAdminApproveSalesPartnerMarketingCallablePayload,
    reviewPartnerMarketingGrant, 20));
export const adminRevokeSalesPartnerMarketing = callableWithLimits(
  limits, partner(
    "adminRevokeSalesPartnerMarketing", "marketing.revoke", staff,
    validateAdminRevokeSalesPartnerMarketingCallablePayload,
    revokePartnerMarketingGrant, 20));
export const getSalesPartnerMarketingAssets = callableWithLimits(
  limits, partner(
    "getSalesPartnerMarketingAssets", "marketing.assets", approvedPartner,
    validateGetSalesPartnerMarketingAssetsCallablePayload,
    getPartnerMarketingAssets, 60));
