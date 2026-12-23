import * as admin from "firebase-admin";
import {onCall} from "firebase-functions/v2/https";
import {prepareClaimSalesTransition} from
  "../../domain/sales/claimTransition";
import {pageFetchEnabled, withPageSource} from "../../domain/supply/pageRead";
import {appCheckCallableOptions} from "../../shared/callableOptions";
import {lumaClaimPageReader} from "../lumaClaimPage";
import {
  type ClaimVerificationDeps,
  claimVerificationPlatformDeps,
  confirmOrganizerClaimVerificationHandler,
  getOrganizerClaimVerificationOptionsHandler,
  startOrganizerClaimVerificationHandler,
} from "../organizerClaimVerification";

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

export const getOrganizerClaimVerificationOptions = onCall(
  appCheckCallableOptions,
  (request) => getOrganizerClaimVerificationOptionsHandler(request,
    claimVerificationDeps)
);
export const startOrganizerClaimVerification = onCall(
  appCheckCallableOptions,
  (request) => startOrganizerClaimVerificationHandler(request,
    claimVerificationDeps)
);
export const confirmOrganizerClaimVerification = onCall(
  appCheckCallableOptions,
  (request) => confirmOrganizerClaimVerificationHandler(request,
    claimVerificationDeps)
);
