import * as admin from "firebase-admin";
import {HttpsError} from "firebase-functions/v2/https";
import {callable} from "../platform/callables/callable";
import {adminRoles} from "../platform/callables/policies";
import type {AdminContext} from "../platform/adminAuth";
import type {AdminDecideAssistantConnectionCallablePayload} from
  "../shared/generated/adminDecideAssistantConnectionCallablePayload";
import type {AdminGetAssistantConnectionCallablePayload} from
  "../shared/generated/adminGetAssistantConnectionCallablePayload";
import {
  validateAdminDecideAssistantConnectionCallablePayload,
} from "../shared/generated/validators/adminDecideAssistantConnectionInput";
import {
  validateAdminGetAssistantConnectionCallablePayload,
} from "../shared/generated/validators/adminGetAssistantConnectionInput";
import {
  decideConnectionRequest, OAuthError, readConnectionRequest,
  type ConnectionRequestView,
} from "./oauth";

// The Admin Owner's side of connecting an MCP client (oauth.ts): read the
// pending request, then approve it for one assistant client or deny it.

function rethrow(error: unknown): never {
  if (error instanceof OAuthError) {
    throw new HttpsError(error.status === 404 ? "not-found" :
      "failed-precondition", error.message);
  }
  throw error;
}

const deps = () => ({db: admin.firestore(), now: () => new Date()});

/** A pending MCP connection request and the assistants it could act as. */
export const adminGetAssistantConnection = callable<
  AdminGetAssistantConnectionCallablePayload, AdminContext,
  ConnectionRequestView>({
    name: "adminGetAssistantConnection",
    policy: adminRoles(["adminOwner"]),
    input: validateAdminGetAssistantConnectionCallablePayload,
    handle: ({data}) => readConnectionRequest(deps(), data.requestId)
      .catch(rethrow),
  });

/** Approves a pending MCP connection for one assistant client, or denies it. */
export const adminDecideAssistantConnection = callable<
  AdminDecideAssistantConnectionCallablePayload, AdminContext,
  {redirectUrl: string}>({
    name: "adminDecideAssistantConnection",
    policy: adminRoles(["adminOwner"]),
    input: validateAdminDecideAssistantConnectionCallablePayload,
    handle: ({data, actor}) => {
      if (data.decision === "approve" && !data.clientId) {
        throw new HttpsError("invalid-argument",
          "Choose the assistant this connection acts as.");
      }
      return decideConnectionRequest(deps(), actor.uid, {
        requestId: data.requestId, decision: data.decision,
        ...(data.clientId ? {clientId: data.clientId} : {}),
      }).catch(rethrow);
    },
  });
