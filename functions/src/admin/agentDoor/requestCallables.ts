import * as admin from "firebase-admin";
import {ADMIN_ROLE_CLAIMS, type AdminContext} from
  "../../platform/adminAuth";
import {rethrow} from "../../commands/agentDoor/callables";
import {listingSuppressionHmacKey} from
  "../../listingSuppressions/registry";
import {razorpayKeySecret} from "../../payments/razorpay";
import {stripeSecretKey} from "../../payments/stripe";
import {callable, callableWithSecrets} from
  "../../platform/callables/callable";
import {adminRoles} from "../../platform/callables/policies";
import type {AdminDecideAssistantRequestCallablePayload} from
  "../../shared/generated/adminDecideAssistantRequestCallablePayload";
import type {AdminListAssistantRequestsCallablePayload} from
  "../../shared/generated/adminListAssistantRequestsCallablePayload";
import {validateAdminDecideAssistantRequestCallablePayload} from
  "../../shared/generated/validators/adminDecideAssistantRequestInput";
import {validateAdminListAssistantRequestsCallablePayload} from
  "../../shared/generated/validators/adminListAssistantRequestsInput";
import {demoGrantKey} from "../../salesDemo/callables";
import {
  decideAdminApproval, listAdminApprovals, type AdminApprovalView,
  type AdminDecision,
} from "./approvals";
import {ADMIN_AGENT_CALLABLES} from "./callables";

// A staff member's side of what their assistants ask for (approvals.ts):
// read what waits, then approve or decline it. Approving runs the action as
// them, so it needs what every action they could approve needs.

const deps = () => ({db: admin.firestore(), now: () => new Date(),
  getUser: (uid: string) => admin.auth().getUser(uid),
  callables: ADMIN_AGENT_CALLABLES});

/** What the caller's own assistants asked them to approve. */
export const adminListAssistantRequests = callable<
  AdminListAssistantRequestsCallablePayload, AdminContext,
  {approvals: AdminApprovalView[]}>({
    name: "adminListAssistantRequests",
    policy: adminRoles(ADMIN_ROLE_CLAIMS),
    input: validateAdminListAssistantRequestsCallablePayload,
    handle: ({actor}) => listAdminApprovals(deps(), actor.uid).catch(rethrow),
  });

/** Approves one request, which runs it as the caller, or declines it. */
export const adminDecideAssistantRequest = callableWithSecrets<
  AdminDecideAssistantRequestCallablePayload, AdminContext, AdminDecision>(
    [razorpayKeySecret, stripeSecretKey, listingSuppressionHmacKey,
      demoGrantKey], {timeoutSeconds: 300}, {
      name: "adminDecideAssistantRequest",
      policy: adminRoles(ADMIN_ROLE_CLAIMS),
      input: validateAdminDecideAssistantRequestCallablePayload,
      handle: ({data, actor, request}) =>
        decideAdminApproval(deps(), request, actor.uid, data).catch(rethrow),
    });
