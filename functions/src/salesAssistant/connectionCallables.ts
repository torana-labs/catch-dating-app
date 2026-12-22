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
// pending request, then approve it for an assistant account, new or existing,
// with the access they tick, or deny it.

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
    handle: ({data, actor}) => decideConnectionRequest({...deps(),
      ensureAccount, getUser: (uid) => admin.auth().getUser(uid)},
    actor.uid, data).catch(rethrow),
  });
