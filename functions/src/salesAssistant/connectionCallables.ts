import * as admin from "firebase-admin";
import {HttpsError} from "firebase-functions/v2/https";
import {callable} from "../platform/callables/callable";
import {adminRoles} from "../platform/callables/policies";
import type {AdminContext} from "../platform/adminAuth";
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
  changeAssistantAccess, listAssistantConnections, renewAssistantConnection,
  revokeAssistantConnection, type AssistantConnectionRow,
} from "./connections";
import {
  decideConnectionRequest, OAuthError, readConnectionRequest,
  type ConnectionRequestView,
} from "./oauth";

// The Admin Owner's side of connecting an MCP client (oauth.ts): read the
// pending request, then approve it for an assistant account, new or existing,
// with the access they tick, or deny it. Then list the assistants that have
// access, and renew, change or revoke it (connections.ts).

function rethrow(error: unknown): never {
  if (error instanceof OAuthError) {
    throw new HttpsError(error.status === 404 ? "not-found" :
      error.status === 400 ? "invalid-argument" :
        error.status === 403 ? "permission-denied" :
          "failed-precondition", error.message);
  }
  throw error;
}

const deps = () => ({db: admin.firestore(), now: () => new Date()});

/** The assistant's Firebase account: nobody can sign in to it. */
async function ensureAccount(uid: string, displayName: string):
  Promise<void> {
  try {
    await admin.auth().createUser({uid, displayName});
  } catch (error) {
    if ((error as {code?: string}).code !== "auth/uid-already-exists") {
      throw error;
    }
  }
}

const accountDeps = () => ({...deps(), ensureAccount,
  getUser: (uid: string) => admin.auth().getUser(uid)});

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

/** Approves a pending MCP connection, creating its account, or denies it. */
export const adminDecideAssistantConnection = callable<
  AdminDecideAssistantConnectionCallablePayload, AdminContext,
  {redirectUrl: string}>({
    name: "adminDecideAssistantConnection",
    policy: adminRoles(["adminOwner"]),
    input: validateAdminDecideAssistantConnectionCallablePayload,
    handle: ({data, actor}) => decideConnectionRequest(accountDeps(),
      actor.uid, data).catch(rethrow),
  });

/** The assistants with access to Sales, and what each may do. */
export const adminListAssistantConnections = callable<
  AdminListAssistantConnectionsCallablePayload, AdminContext,
  {assistants: AssistantConnectionRow[]}>({
    name: "adminListAssistantConnections",
    policy: adminRoles(["adminOwner"]),
    input: validateAdminListAssistantConnectionsCallablePayload,
    handle: () => listAssistantConnections(deps()).catch(rethrow),
  });

/** Renews an assistant's access, changes what it may do, or ends it. */
export const adminUpdateAssistantConnection = callable<
  AdminUpdateAssistantConnectionCallablePayload, AdminContext,
  {expiresAt: string | null}>({
    name: "adminUpdateAssistantConnection",
    policy: adminRoles(["adminOwner"]),
    input: validateAdminUpdateAssistantConnectionCallablePayload,
    handle: ({data, actor}) => {
      const {clientId, decision, delegationId, access} = data;
      if (decision === "revoke") {
        return revokeAssistantConnection(accountDeps(), actor.uid, {clientId})
          .catch(rethrow);
      }
      if (decision === "change") {
        if (!access) {
          throw new HttpsError("invalid-argument",
            "Choose what this assistant may do.");
        }
        return changeAssistantAccess(accountDeps(), actor.uid,
          {clientId, delegationId: delegationId ?? null, access})
          .catch(rethrow);
      }
      if (!delegationId) {
        throw new HttpsError("invalid-argument",
          "Name the access to renew.");
      }
      return renewAssistantConnection(accountDeps(), actor.uid,
        {clientId, delegationId}).catch(rethrow);
    },
  });
