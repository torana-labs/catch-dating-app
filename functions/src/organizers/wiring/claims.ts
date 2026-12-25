import {prepareClaimSalesTransition} from
  "../../domain/sales/claimTransition";
import {listingSuppressionHmacKey} from "../../listingSuppressions/registry";
import {
  adminDecideOrganizerClaimHandler,
  claimPlatformDeps,
  type OrganizerClaimDeps,
  requestOrganizerClaimHandler,
} from "../organizerClaims";
import {adminRoles, signedIn} from "../../platform/callables/policies";
import {validateRequestOrganizerClaimCallablePayload} from
  "../../shared/generated/validators/requestOrganizerClaimInput";
import {callable, callableWithSecrets} from "../../platform/callables/callable";
import {claimDecisionRoles} from "../organizerClaims";
import {validateAdminDecideOrganizerClaimCallablePayload} from
  "../../shared/generated/validators/adminDecideOrganizerClaimInput";

export const claimDeps: OrganizerClaimDeps = {
  ...claimPlatformDeps,
  prepareSalesStep: prepareClaimSalesTransition,
};

export const requestOrganizerClaim = callableWithSecrets(
  [listingSuppressionHmacKey],
  {},
  {
    name: "requestOrganizerClaim",
    policy: signedIn,
    input: validateRequestOrganizerClaimCallablePayload,
    handler: (request) => requestOrganizerClaimHandler(request, claimDeps),
  },
);
export const adminDecideOrganizerClaim = callable({
  name: "adminDecideOrganizerClaim",
  policy: adminRoles(claimDecisionRoles),
  input: validateAdminDecideOrganizerClaimCallablePayload,
  handler: (request) => adminDecideOrganizerClaimHandler(request, claimDeps),
});
