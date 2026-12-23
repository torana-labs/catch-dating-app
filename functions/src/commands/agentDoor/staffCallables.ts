import * as admin from "firebase-admin";
import type {AdminContext} from "../../platform/adminAuth";
import {callable} from "../../platform/callables/callable";
import {adminRoles} from "../../platform/callables/policies";
import type {AdminListAgentAppsCallablePayload} from
  "../../shared/generated/adminListAgentAppsCallablePayload";
import type {AdminSetAgentAppBlockCallablePayload} from
  "../../shared/generated/adminSetAgentAppBlockCallablePayload";
import {validateAdminListAgentAppsCallablePayload} from
  "../../shared/generated/validators/adminListAgentAppsInput";
import {validateAdminSetAgentAppBlockCallablePayload} from
  "../../shared/generated/validators/adminSetAgentAppBlockInput";
import {rethrow} from "./callables";
import {
  listAgentApps, setAgentAppBlock, type AgentAppBlock,
} from "./staffApps";

// The Admin Owner's side of organizers' agents (staffApps.ts).

const deps = () => ({db: admin.firestore(), now: () => new Date()});

/** The agent apps organizers connected, with how many use each. */
export const adminListAgentApps = callable<AdminListAgentAppsCallablePayload,
  AdminContext, Awaited<ReturnType<typeof listAgentApps>>>({
    name: "adminListAgentApps",
    policy: adminRoles(["adminOwner"]),
    input: validateAdminListAgentAppsCallablePayload,
    handle: () => listAgentApps(deps()).catch(rethrow),
  });

/** Stops one agent app for every organizer, or lets it work again. */
export const adminSetAgentAppBlock = callable<
  AdminSetAgentAppBlockCallablePayload, AdminContext,
  {block: AgentAppBlock | null}>({
    name: "adminSetAgentAppBlock",
    policy: adminRoles(["adminOwner"]),
    input: validateAdminSetAgentAppBlockCallablePayload,
    handle: ({data, actor}) => setAgentAppBlock(deps(), actor.uid, data)
      .catch(rethrow),
  });
