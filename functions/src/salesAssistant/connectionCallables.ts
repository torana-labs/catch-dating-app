import {callable} from "../platform/callables/callable";
import {adminRoles} from "../platform/callables/policies";
import {ADMIN_ROLE_CLAIMS, type AdminContext} from "../platform/adminAuth";
import {rethrow} from "../platform/agentAccess/callableErrors";
import type {AdminDecideAssistantConnectionCallablePayload} from
  "../shared/generated/adminDecideAssistantConnectionCallablePayload";
import type {AdminGetAssistantConnectionCallablePayload} from
  "../shared/generated/adminGetAssistantConnectionCallablePayload";
import type {AdminListAssistantConnectionsCallablePayload} from
  "../shared/generated/adminListAssistantConnectionsCallablePayload";
import type {AdminUpdateAssistantConnectionCallablePayload} from
  "../shared/generated/adminUpdateAssistantConnectionCallablePayload";
import {
  validateAdminDecideAssistantConnectionCallablePayload,
} from "../shared/generated/validators/adminDecideAssistantConnectionInput";
import {
  validateAdminGetAssistantConnectionCallablePayload,
} from "../shared/generated/validators/adminGetAssistantConnectionInput";
import {
  validateAdminListAssistantConnectionsCallablePayload,
} from "../shared/generated/validators/adminListAssistantConnectionsInput";
import {
  validateAdminUpdateAssistantConnectionCallablePayload,
} from "../shared/generated/validators/adminUpdateAssistantConnectionInput";
import {
  listAssistantConnections, type AssistantConnectionRow,
} from "./connections";
import {
  readConnectionRequest, type ConnectionRequestView,
} from "./oauth";
import {
  answerConnection, updateAssistant, waitingConnections,
} from "../admin/agentDoor/connect";
import {staffDoorDeps} from "../admin/agentDoor/deps";

// A staff member's side of connecting an MCP client (oauth.ts): read the
// pending request, then answer it for an assistant that acts for them, new
// or existing, with the access they tick. Then see what their assistants may
// do, and end it. The Owner's word gives access; everyone else's asks the
// Owner (admin/agentDoor/connect.ts).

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
