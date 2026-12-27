import * as admin from "firebase-admin";
import {prepareClaimSalesTransition} from
  "../../../domain/sales/claimTransition";
import {pageFetchEnabled, withPageSource} from "../../../domain/supply/pageRead";
import {lumaClaimPageReader} from "../../../domain/organizers/lumaClaimPage";
import {
  type ClaimVerificationDeps,
  claimVerificationPlatformDeps,
  confirmOrganizerClaimVerificationHandler,
  getOrganizerClaimVerificationOptionsHandler,
  startOrganizerClaimVerificationHandler,
} from "../../../domain/organizers/organizerClaimVerification";
import {recordOwner, signedIn} from "../../../platform/callables/policies";
import {validateGetOrganizerClaimVerificationOptionsCallablePayload} from
  "../../../platform/generated/validators/getOrganizerClaimVerificationOptionsInput";
import {listingSuppressionHmacKey} from
  "../../../platform/listingSuppressions/registry";
import {callable, callableWithSecrets} from
  "../../../platform/callables/callable";
import {validateStartOrganizerClaimVerificationCallablePayload} from
  "../../../platform/generated/validators/startOrganizerClaimVerificationInput";
import {validateConfirmOrganizerClaimVerificationCallablePayload} from
  "../../../platform/generated/validators/confirmOrganizerClaimVerificationInput";

export const claimVerificationDeps: ClaimVerificationDeps = {
  ...claimVerificationPlatformDeps,
  prepareSalesStep: prepareClaimSalesTransition,
  // The shared allowance: a claim check is staff-facing verification, not
  // the website's instant-draft tool.
  lumaPages: () => lumaClaimPageReader({
    enabled: pageFetchEnabled,
    withPages: (read) => withPageSource({db: () => admin.firestore(),
      now: () => new Date()}, "shared", read),
  }),
};

export const getOrganizerClaimVerificationOptions = callable({
  name: "getOrganizerClaimVerificationOptions",
  policy: signedIn,
  input: validateGetOrganizerClaimVerificationOptionsCallablePayload,
  handler: (request) => getOrganizerClaimVerificationOptionsHandler(request,
    claimVerificationDeps),
});
export const startOrganizerClaimVerification = callable({
  name: "startOrganizerClaimVerification",
  policy: signedIn,
  input: validateStartOrganizerClaimVerificationCallablePayload,
  handler: (request) => startOrganizerClaimVerificationHandler(request,
    claimVerificationDeps),
});
export const confirmOrganizerClaimVerification = callableWithSecrets(
  [listingSuppressionHmacKey], {}, {
    name: "confirmOrganizerClaimVerification",
    policy: recordOwner,
    input: validateConfirmOrganizerClaimVerificationCallablePayload,
    handler: (request) => confirmOrganizerClaimVerificationHandler(request,
      claimVerificationDeps),
  });
