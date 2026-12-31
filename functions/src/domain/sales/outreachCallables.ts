import {listingSuppressionHmacKey} from "../../platform/listingSuppressions/registry";
import {callable, callableWithLimits, callableWithSecrets} from
  "../../platform/callables/callable";
import {adminRoles} from "../../platform/callables/policies";
import {handleAction, handleRead} from "./callables";
import {salesActionValidator, salesReadValidator} from "./schemas";

// Sales employees; handleAction and handleRead then resolve the current
// principal, delegation and per-account scope, as every Sales callable does.
const salesEmployees = adminRoles(["admin", "adminOwner", "salesStaff"]);

/** Leases the next approved messages; checks the do-not-list, so binds it. */
export const adminNextSalesOutreach = callableWithSecrets(
  [listingSuppressionHmacKey],
  {concurrency: 20, maxInstances: 10, timeoutSeconds: 30}, {
    name: "adminNextSalesOutreach",
    policy: salesEmployees,
    input: salesActionValidator("outreach.next"),
    handle: ({request}) => handleAction("outreach.next", request),
  });

/** Records whether a leased message was sent. */
export const adminConfirmSalesOutreach = callableWithLimits(
  {concurrency: 20, maxInstances: 10, timeoutSeconds: 30}, {
    name: "adminConfirmSalesOutreach",
    policy: salesEmployees,
    input: salesActionValidator("outreach.confirm"),
    handle: ({request}) => handleAction("outreach.confirm", request),
  });

/** Saves the private qualification policy (Admin Owner, also checked in the
 * service), computing its hash. */
export const adminSaveSalesQualificationPolicy = callableWithLimits(
  {concurrency: 20, maxInstances: 10, timeoutSeconds: 30}, {
    name: "adminSaveSalesQualificationPolicy",
    policy: adminRoles(["adminOwner"]),
    input: salesActionValidator("qualification.policy.save"),
    handle: ({request}) => handleAction("qualification.policy.save", request),
  });

/** Saves the private outreach policy (Admin Owner, checked in the service). */
export const adminSaveSalesOutreachPolicy = callableWithLimits(
  {concurrency: 20, maxInstances: 10, timeoutSeconds: 30}, {
    name: "adminSaveSalesOutreachPolicy",
    policy: adminRoles(["adminOwner"]),
    input: salesActionValidator("outreach.policy.save"),
    handle: ({request}) => handleAction("outreach.policy.save", request),
  });

/** Saves the private template library (Admin Owner, checked in the
 * service). */
export const adminSaveSalesOutreachTemplates = callableWithLimits(
  {concurrency: 20, maxInstances: 10, timeoutSeconds: 30}, {
    name: "adminSaveSalesOutreachTemplates",
    policy: adminRoles(["adminOwner"]),
    input: salesActionValidator("outreach.templates.save"),
    handle: ({request}) => handleAction("outreach.templates.save", request),
  });

/** Today's cap, usage and waiting messages. */
export const adminGetSalesOutreachStatus = callable({
  name: "adminGetSalesOutreachStatus",
  policy: salesEmployees,
  input: salesReadValidator("outreach.status"),
  normalize: (data) => data ?? {},
  handle: ({request}) => handleRead("outreach.status", request),
});
