import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {SeatAuthorityError} from "../../events/eventSeatPolicy";
import {SeatIdentityAuthorityError} from "../../bookings/seatIdentityAuthority";
import {OfferDomainError} from "../organizerEventOffers/eventOfferDomain";
import {requireAuth} from "../../../platform/access/auth";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import type {PreviewOrganizerFormAdmissionCallableResponse} from
  "../../../platform/generated/previewOrganizerFormAdmissionCallableResponse";
import {validatePreviewOrganizerFormAdmissionCallablePayload} from
  "../../../platform/generated/validators/previewOrganizerFormAdmissionInput";
import {validatePreviewOrganizerFormAdmissionCallableResponse} from
  "../../../platform/generated/validators/previewOrganizerFormAdmissionOutput";
import {AdmissionPolicyError} from "./admissionPolicy";
import {previewOrganizerFormAdmission as preview} from "./admissionService";
import {organizerManagers} from "../../../platform/callables/policies";
import {callable} from "../../../platform/callables/callable";

export interface FormAdmissionPreviewDependencies {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
  preview: typeof preview;
}
const defaultDeps: FormAdmissionPreviewDependencies = {
  firestore: () => admin.firestore(), checkRateLimit, preview,
};

export async function previewOrganizerFormAdmissionHandler(
  request: CallableRequest<unknown>, deps = defaultDeps
) {
  const actorUid = requireAuth(request);
  const payload = validateCallableWithAjv(request,
    validatePreviewOrganizerFormAdmissionCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "previewOrganizerFormAdmission", {
    maxRequests: 30, windowMs: 60 * 1000,
  });
  let result: PreviewOrganizerFormAdmissionCallableResponse;
  try {
    result = await deps.preview({db, actorUid, payload});
  } catch (error) {
    let blocker: PreviewOrganizerFormAdmissionCallableResponse["blocker"];
    if (error instanceof AdmissionPolicyError ||
        error instanceof SeatAuthorityError ||
        error instanceof SeatIdentityAuthorityError ||
        error instanceof OfferDomainError) {
      const kind = "refusal" in error ? error.refusal : error.code;
      if (kind === "denied" || kind === "invalid") {
        throw new HttpsError(kind === "denied" ?
          "permission-denied" : "invalid-argument", error.message);
      }
      blocker = {code: kind, message: error.message};
    } else if (error instanceof HttpsError &&
        error.code === "failed-precondition") {
      blocker = {code: "unavailable", message: error.message};
    } else {
      throw error;
    }
    result = {...payload, canCommit: false, blocker,
      expectedOfferRevision: null, expectedOfferGeneration: null,
      expectedLedgerRevision: null, paymentAuthority: null,
      seatAlreadyOccupied: null};
  }
  if (!validatePreviewOrganizerFormAdmissionCallableResponse(result)) {
    throw new HttpsError("internal", "Invalid admission preview.");
  }
  return result;
}

export const previewOrganizerFormAdmission = callable({
  name: "previewOrganizerFormAdmission",
  policy: organizerManagers,
  input: validatePreviewOrganizerFormAdmissionCallablePayload,
  handler: (request) => previewOrganizerFormAdmissionHandler(request),
});
