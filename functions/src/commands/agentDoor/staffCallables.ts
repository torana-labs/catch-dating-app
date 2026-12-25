import * as admin from "firebase-admin";
import {listFeatureRequests} from "../../admin/agentFeatureRequests";
import type {AdminContext} from "../../platform/adminAuth";
import {callable} from "../../platform/callables/callable";
import {adminRoles} from "../../platform/callables/policies";
import type {AdminListAgentAppsCallablePayload} from
  "../../shared/generated/adminListAgentAppsCallablePayload";
import type {AdminListAgentAppsCallableResponse} from
  "../../shared/generated/adminListAgentAppsCallableResponse";
import type {AdminListAgentFeatureRequestsCallablePayload} from
  "../../shared/generated/adminListAgentFeatureRequestsCallablePayload";
import type {AdminListAgentFeatureRequestsCallableResponse} from
  "../../shared/generated/adminListAgentFeatureRequestsCallableResponse";
import type {AdminSetAgentAppBlockCallablePayload} from
  "../../shared/generated/adminSetAgentAppBlockCallablePayload";
import type {AdminSetAgentAppBlockCallableResponse} from
  "../../shared/generated/adminSetAgentAppBlockCallableResponse";
import {validateAdminListAgentAppsCallablePayload} from
  "../../shared/generated/validators/adminListAgentAppsInput";
import {validateAdminListAgentFeatureRequestsCallablePayload} from
  "../../shared/generated/validators/adminListAgentFeatureRequestsInput";
import {validateAdminSetAgentAppBlockCallablePayload} from
  "../../shared/generated/validators/adminSetAgentAppBlockInput";
import {rethrow} from "../../platform/agentAccess/callableErrors";
import {listAgentApps, setAgentAppBlock} from "./staffApps";

// The Admin Owner's side of organizers' agents (staffApps.ts,
// src/admin/agentFeatureRequests.ts).

const deps = () => ({db: admin.firestore(), now: () => new Date()});

/** The agent apps organizers connected, with how many use each. */
export const adminListAgentApps = callable<AdminListAgentAppsCallablePayload,
  AdminContext, AdminListAgentAppsCallableResponse>({
    name: "adminListAgentApps",
    policy: adminRoles(["adminOwner"]),
    input: validateAdminListAgentAppsCallablePayload,
    handle: () => listAgentApps(deps()).catch(rethrow),
  });

/** What organizers asked their agents for that no tool does. */
export const adminListAgentFeatureRequests = callable<
  AdminListAgentFeatureRequestsCallablePayload, AdminContext,
  AdminListAgentFeatureRequestsCallableResponse>({
    name: "adminListAgentFeatureRequests",
    policy: adminRoles(["adminOwner"]),
    input: validateAdminListAgentFeatureRequestsCallablePayload,
    handle: ({data}) => listFeatureRequests(deps(), data).catch(rethrow),
  });

/** Stops one agent app for every organizer, or lets it work again. */
export const adminSetAgentAppBlock = callable<
  AdminSetAgentAppBlockCallablePayload, AdminContext,
  AdminSetAgentAppBlockCallableResponse>({
    name: "adminSetAgentAppBlock",
    policy: adminRoles(["adminOwner"]),
    input: validateAdminSetAgentAppBlockCallablePayload,
    handle: ({data, actor}) => setAgentAppBlock(deps(), actor.uid, data)
      .catch(rethrow),
  });
