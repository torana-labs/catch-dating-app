import {ADMIN_ROLE_CLAIMS, type AdminContext} from
  "../../../platform/access/adminAuth";
import {rethrow} from "../../../platform/agentAccess/callableErrors";
import {callable, type CallableSpec} from
  "../../../platform/callables/callable";
import {adminRoles} from "../../../platform/callables/policies";
import type {AdminDecideAssistantRequestCallablePayload} from
  "../../../platform/generated/adminDecideAssistantRequestCallablePayload";
import type {AdminListAssistantActivityCallablePayload} from
  "../../../platform/generated/adminListAssistantActivityCallablePayload";
import type {AdminListAssistantRequestsCallablePayload} from
  "../../../platform/generated/adminListAssistantRequestsCallablePayload";
import {validateAdminDecideAssistantRequestCallablePayload} from
  "../../../platform/generated/validators/adminDecideAssistantRequestInput";
import {validateAdminListAssistantActivityCallablePayload} from
  "../../../platform/generated/validators/adminListAssistantActivityInput";
import {validateAdminListAssistantRequestsCallablePayload} from
  "../../../platform/generated/validators/adminListAssistantRequestsInput";
import type {ActivityPage} from "../../../platform/agentAccess/activity";
import {
  decideAdminApproval, listAdminApprovals, type AdminApprovalView,
  type AdminDecision,
} from "./approvals";
import {assistantActivity} from "./activity";
import type {AdminCallables} from "./callables";
import {staffDoorDeps} from "./deps";
import {
  decideConnectRequest, isConnectRequest, listConnectRequests,
} from "./connect";

// What waits for a staff member's answer: what their own assistants ask for
// (approvals.ts) and, for the Owner, staff asking to connect an assistant
// (connect.ts). Approving an action runs it as them, so the two that can run
// one are deployed from ../wiring/assistantRequests.ts, with every callable.

const withCallables = (callables: AdminCallables) =>
  ({...staffDoorDeps(), callables});
const isOwner = ({roles}: AdminContext) => roles.includes("adminOwner");

/** What the caller's own assistants asked them, and who asks the Owner. */
export const adminListAssistantRequestsSpec = (callables: AdminCallables):
  CallableSpec<AdminListAssistantRequestsCallablePayload, AdminContext,
    {approvals: AdminApprovalView[]}> => ({
  name: "adminListAssistantRequests",
  policy: adminRoles(ADMIN_ROLE_CLAIMS),
  input: validateAdminListAssistantRequestsCallablePayload,
  handle: async ({actor}) => {
    const deps = withCallables(callables);
    try {
      const [asked, connections] = await Promise.all([
        listAdminApprovals(deps, actor.uid),
        isOwner(actor) ? listConnectRequests(deps) : []]);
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
      assistantActivity(staffDoorDeps(), actor, data).catch(rethrow),
  });

/** Approves one request, which runs it as the caller, or declines it. */
export const adminDecideAssistantRequestSpec = (callables: AdminCallables):
  CallableSpec<AdminDecideAssistantRequestCallablePayload, AdminContext,
    AdminDecision> => ({
  name: "adminDecideAssistantRequest",
  policy: adminRoles(ADMIN_ROLE_CLAIMS),
  input: validateAdminDecideAssistantRequestCallablePayload,
  handle: async ({data, actor, request}) => {
    const deps = withCallables(callables);
    try {
      // The Owner is checked again as the access is given.
      return isOwner(actor) && await isConnectRequest(deps, data.approvalId) ?
        await decideConnectRequest(deps, actor.uid, data) :
        await decideAdminApproval(deps, request, actor.uid, data);
    } catch (error) {
      return rethrow(error);
    }
  },
});
