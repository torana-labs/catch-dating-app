import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {SeatAuthorityError} from "../../events/eventSeatPolicy";
import {SeatIdentityAuthorityError} from "../../bookings/seatIdentityAuthority";
import {OfferDomainError} from "../organizerEventOffers/eventOfferDomain";
import {requireAuth} from "../../../platform/access/auth";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import {validateCommitOrganizerFormAdmissionCallablePayload} from
  "../../../platform/generated/validators/commitOrganizerFormAdmissionInput";
import {validateCommitOrganizerFormAdmissionCallableResponse} from
  "../../../platform/generated/validators/commitOrganizerFormAdmissionOutput";
import {AdmissionPolicyError} from "./admissionPolicy";
import {commitOrganizerFormAdmission as commit} from "./admissionService";
import {organizerManagers} from "../../../platform/callables/policies";
import {callable} from "../../../platform/callables/callable";

export interface FormAdmissionCallableDependencies {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
  commit: typeof commit;
}

const defaultDeps: FormAdmissionCallableDependencies = {
  firestore: () => admin.firestore(), checkRateLimit, commit,
};

/** Resolves authority inside the service transaction, never in the client. */
export async function commitOrganizerFormAdmissionHandler(
  request: CallableRequest<unknown>, deps = defaultDeps
) {
  const actorUid = requireAuth(request);
  const payload = validateCallableWithAjv(request,
    validateCommitOrganizerFormAdmissionCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "commitOrganizerFormAdmission", {
    maxRequests: 20, windowMs: 60 * 1000,
  });
  try {
    const result = await deps.commit({db, actorUid, payload});
    if (!validateCommitOrganizerFormAdmissionCallableResponse(result)) {
      throw new HttpsError("internal", "Invalid admission result.");
    }
    return result;
  } catch (error) {
    if (error instanceof AdmissionPolicyError ||
        error instanceof SeatAuthorityError ||
        error instanceof SeatIdentityAuthorityError ||
        error instanceof OfferDomainError) {
      const codes = {invalid: "invalid-argument", denied: "permission-denied",
        stale: "failed-precondition", conflict: "failed-precondition",
        unavailable: "failed-precondition"} as const;
      const kind = "refusal" in error ? error.refusal : error.code;
      throw new HttpsError(codes[kind], error.message,
        {reason: "admission_review_required"});
    }
    throw error;
  }
}

export const commitOrganizerFormAdmission = callable({
  name: "commitOrganizerFormAdmission",
  policy: organizerManagers,
  input: validateCommitOrganizerFormAdmissionCallablePayload,
  handler: (request) => commitOrganizerFormAdmissionHandler(request),
});
