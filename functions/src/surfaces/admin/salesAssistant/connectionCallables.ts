import {callable} from "../../../platform/callables/callable";
import {adminRoles} from "../../../platform/callables/policies";
import {ADMIN_ROLE_CLAIMS, type AdminContext} from "../../../platform/access/adminAuth";
import {rethrow} from "../../../platform/agentAccess/callableErrors";
import type {AdminDecideAssistantConnectionCallablePayload} from
  "../../../platform/generated/adminDecideAssistantConnectionCallablePayload";
import type {AdminGetAssistantConnectionCallablePayload} from
  "../../../platform/generated/adminGetAssistantConnectionCallablePayload";
import type {AdminListAssistantConnectionsCallablePayload} from
  "../../../platform/generated/adminListAssistantConnectionsCallablePayload";
import type {AdminUpdateAssistantConnectionCallablePayload} from
  "../../../platform/generated/adminUpdateAssistantConnectionCallablePayload";
import {
  validateAdminDecideAssistantConnectionCallablePayload,
} from "../../../platform/generated/validators/adminDecideAssistantConnectionInput";
import {
  validateAdminGetAssistantConnectionCallablePayload,
} from "../../../platform/generated/validators/adminGetAssistantConnectionInput";
import {
  validateAdminListAssistantConnectionsCallablePayload,
} from "../../../platform/generated/validators/adminListAssistantConnectionsInput";
import {
  validateAdminUpdateAssistantConnectionCallablePayload,
} from "../../../platform/generated/validators/adminUpdateAssistantConnectionInput";
import {
  listAssistantConnections, type AssistantConnectionRow,
} from "../../../domain/sales/salesAssistant/connections";
import {
  readConnectionRequest, type ConnectionRequestView,
} from "../../../domain/sales/salesAssistant/oauth";
import {
  answerConnection, updateAssistant, waitingConnections,
} from "../agentDoor/connect";
import {staffDoorDeps} from "../agentDoor/deps";

// A staff member's side of connecting an MCP client (oauth.ts): read the
// pending request, then answer it for an assistant that acts for them, new
// or existing, with the access they tick. Then see what their assistants may
// do, and end it. The Owner's word gives access; everyone else's asks the
// Owner (surfaces/admin/agentDoor/connect.ts).

const staff = adminRoles(ADMIN_ROLE_CLAIMS);

/** A pending MCP connection request and the assistants it could act as. */
export const adminGetAssistantConnection = callable<
  AdminGetAssistantConnectionCallablePayload, AdminContext,
  ConnectionRequestView>({
    name: "adminGetAssistantConnection",
    policy: staff,
    input: validateAdminGetAssistantConnectionCallablePayload,
    handle: ({data, actor}) => readConnectionRequest(staffDoorDeps(), actor,
      data.requestId).catch(rethrow),
  });

/** Approves a pending MCP connection, asks the Owner first, or denies it. */
export const adminDecideAssistantConnection = callable<
  AdminDecideAssistantConnectionCallablePayload, AdminContext,
  {redirectUrl: string | null; askedOwner: boolean}>({
    name: "adminDecideAssistantConnection",
    policy: staff,
    input: validateAdminDecideAssistantConnectionCallablePayload,
    handle: ({data, actor}) => answerConnection(staffDoorDeps(), actor, data)
      .catch(rethrow),
  });

/** The assistants with access to Admin, and what each may do. */
export const adminListAssistantConnections = callable<
  AdminListAssistantConnectionsCallablePayload, AdminContext,
  {assistants: AssistantConnectionRow[];
    waiting: Awaited<ReturnType<typeof waitingConnections>>}>({
      name: "adminListAssistantConnections",
      policy: staff,
      input: validateAdminListAssistantConnectionsCallablePayload,
      handle: async ({actor}) => {
        const deps = staffDoorDeps();
        const [{assistants}, waiting] = await Promise.all([
          listAssistantConnections(deps, actor),
          waitingConnections(deps, actor.uid)]);
        return {assistants, waiting};
      },
    });

/** Renews an assistant's access, changes what it may do, or ends it. */
export const adminUpdateAssistantConnection = callable<
  AdminUpdateAssistantConnectionCallablePayload, AdminContext,
  {expiresAt: string | null; askedOwner: boolean}>({
    name: "adminUpdateAssistantConnection",
    policy: staff,
    input: validateAdminUpdateAssistantConnectionCallablePayload,
    handle: ({data, actor}) => updateAssistant(staffDoorDeps(), actor, data)
      .catch(rethrow),
  });
