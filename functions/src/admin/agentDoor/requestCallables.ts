import {ADMIN_ROLE_CLAIMS, type AdminContext} from
  "../../platform/adminAuth";
import {rethrow} from "../../platform/agentAccess/callableErrors";
import {listingSuppressionHmacKey} from
  "../../listingSuppressions/registry";
import {razorpayKeySecret} from "../../payments/razorpay";
import {stripeSecretKey} from "../../payments/stripe";
import {callable, callableWithSecrets} from
  "../../platform/callables/callable";
import {adminRoles} from "../../platform/callables/policies";
import type {AdminDecideAssistantRequestCallablePayload} from
  "../../shared/generated/adminDecideAssistantRequestCallablePayload";
import type {AdminListAssistantActivityCallablePayload} from
  "../../shared/generated/adminListAssistantActivityCallablePayload";
import type {AdminListAssistantRequestsCallablePayload} from
  "../../shared/generated/adminListAssistantRequestsCallablePayload";
import {validateAdminDecideAssistantRequestCallablePayload} from
  "../../shared/generated/validators/adminDecideAssistantRequestInput";
import {validateAdminListAssistantActivityCallablePayload} from
  "../../shared/generated/validators/adminListAssistantActivityInput";
import {validateAdminListAssistantRequestsCallablePayload} from
  "../../shared/generated/validators/adminListAssistantRequestsInput";
import type {ActivityPage} from "../../platform/agentAccess/activity";
import {demoGrantKey} from "../../salesDemo/callables";
import {
  decideAdminApproval, listAdminApprovals, type AdminApprovalView,
  type AdminDecision,
} from "./approvals";
import {assistantActivity} from "./activity";
import {ADMIN_AGENT_CALLABLES} from "./callables";
import {staffDoorDeps} from "./deps";
import {
  decideConnectRequest, isConnectRequest, listConnectRequests,
} from "./connect";

// What waits for a staff member's answer: what their own assistants ask for
// (approvals.ts) and, for the Owner, staff asking to connect an assistant
// (connect.ts). Approving an action runs it as them, so it needs what every
// action they could approve needs.

const deps = () => ({...staffDoorDeps(), callables: ADMIN_AGENT_CALLABLES});
const isOwner = ({roles}: AdminContext) => roles.includes("adminOwner");

/** What the caller's own assistants asked them, and who asks the Owner. */
export const adminListAssistantRequests = callable<
  AdminListAssistantRequestsCallablePayload, AdminContext,
  {approvals: AdminApprovalView[]}>({
    name: "adminListAssistantRequests",
    policy: adminRoles(ADMIN_ROLE_CLAIMS),
    input: validateAdminListAssistantRequestsCallablePayload,
    handle: async ({actor}) => {
      try {
        const [asked, connections] = await Promise.all([
          listAdminApprovals(deps(), actor.uid),
          isOwner(actor) ? listConnectRequests(deps()) : []]);
        return {approvals: [...connections, ...asked.approvals]};
      } catch (error) {
        return rethrow(error);
      }
    },
  });

/** What one assistant did, for whom it acts for or the Owner. */
export const adminListAssistantActivity = callable<
  AdminListAssistantActivityCallablePayload, AdminContext, ActivityPage>({
    name: "adminListAssistantActivity",
    policy: adminRoles(ADMIN_ROLE_CLAIMS),
    input: validateAdminListAssistantActivityCallablePayload,
    handle: ({actor, data}) =>
      assistantActivity(deps(), actor, data).catch(rethrow),
  });

/** Approves one request, which runs it as the caller, or declines it. */
export const adminDecideAssistantRequest = callableWithSecrets<
  AdminDecideAssistantRequestCallablePayload, AdminContext, AdminDecision>(
    [razorpayKeySecret, stripeSecretKey, listingSuppressionHmacKey,
      demoGrantKey], {timeoutSeconds: 300}, {
      name: "adminDecideAssistantRequest",
      policy: adminRoles(ADMIN_ROLE_CLAIMS),
      input: validateAdminDecideAssistantRequestCallablePayload,
      handle: async ({data, actor, request}) => {
        try {
          // The Owner is checked again as the access is given.
          return isOwner(actor) &&
              await isConnectRequest(deps(), data.approvalId) ?
            await decideConnectRequest(deps(), actor.uid, data) :
            await decideAdminApproval(deps(), request, actor.uid, data);
        } catch (error) {
          return rethrow(error);
        }
      },
    });
