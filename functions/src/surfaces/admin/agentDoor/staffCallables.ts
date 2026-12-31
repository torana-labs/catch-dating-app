import * as admin from "firebase-admin";
import {listFeatureRequests} from "../agentFeatureRequests";
import type {AdminContext} from "../../../platform/access/adminAuth";
import {callable} from "../../../platform/callables/callable";
import {adminRoles} from "../../../platform/callables/policies";
import type {AdminListAgentAppsCallablePayload} from
  "../../../platform/generated/adminListAgentAppsCallablePayload";
import type {AdminListAgentAppsCallableResponse} from
  "../../../platform/generated/adminListAgentAppsCallableResponse";
import type {AdminListAgentFeatureRequestsCallablePayload} from
  "../../../platform/generated/adminListAgentFeatureRequestsCallablePayload";
import type {AdminListAgentFeatureRequestsCallableResponse} from
  "../../../platform/generated/adminListAgentFeatureRequestsCallableResponse";
import type {AdminSetAgentAppBlockCallablePayload} from
  "../../../platform/generated/adminSetAgentAppBlockCallablePayload";
import type {AdminSetAgentAppBlockCallableResponse} from
  "../../../platform/generated/adminSetAgentAppBlockCallableResponse";
import {validateAdminListAgentAppsCallablePayload} from
  "../../../platform/generated/validators/adminListAgentAppsInput";
import {validateAdminListAgentFeatureRequestsCallablePayload} from
  "../../../platform/generated/validators/adminListAgentFeatureRequestsInput";
import {validateAdminSetAgentAppBlockCallablePayload} from
  "../../../platform/generated/validators/adminSetAgentAppBlockInput";
import {rethrow} from "../../../platform/agentAccess/callableErrors";
import {listAgentApps, setAgentAppBlock} from "./staffApps";

// The Admin Owner's side of organizers' agents (staffApps.ts,
// src/surfaces/admin/agentFeatureRequests.ts).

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
