import {onCall} from "firebase-functions/v2/https";
import {prepareClaimSalesTransition} from
  "../../domain/sales/claimTransition";
import {listingSuppressionHmacKey} from "../../listingSuppressions/registry";
import {
  appCheckCallableOptions,
  appCheckCallableOptionsWithSecrets,
} from "../../shared/callableOptions";
import {
  adminDecideOrganizerClaimHandler,
  claimPlatformDeps,
  type OrganizerClaimDeps,
  requestOrganizerClaimHandler,
} from "../organizerClaims";

export const claimDeps: OrganizerClaimDeps = {
  ...claimPlatformDeps,
  prepareSalesStep: prepareClaimSalesTransition,
};

export const requestOrganizerClaim = onCall(
  appCheckCallableOptionsWithSecrets([listingSuppressionHmacKey]),
  (request) => requestOrganizerClaimHandler(request, claimDeps)
);
export const adminDecideOrganizerClaim = onCall(
  appCheckCallableOptions,
  (request) => adminDecideOrganizerClaimHandler(request, claimDeps)
);
