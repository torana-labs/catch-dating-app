import * as admin from "firebase-admin";
import {HttpsError} from "firebase-functions/v2/https";
import {OAuthError} from "../../platform/agentAccess/oauth";
import {callable, callableWithLimits} from "../../platform/callables/callable";
import {signedIn, type SignedInActor} from "../../platform/callables/policies";
import type {DecideAgentApprovalCallablePayload} from
  "../../shared/generated/decideAgentApprovalCallablePayload";
import type {DecideAgentConnectionCallablePayload} from
  "../../shared/generated/decideAgentConnectionCallablePayload";
import type {DisconnectAgentCallablePayload} from
  "../../shared/generated/disconnectAgentCallablePayload";
import type {GetAgentConnectionCallablePayload} from
  "../../shared/generated/getAgentConnectionCallablePayload";
import type {ListAgentActivityCallablePayload} from
  "../../shared/generated/listAgentActivityCallablePayload";
import type {ListAgentApprovalsCallablePayload} from
  "../../shared/generated/listAgentApprovalsCallablePayload";
import type {ListAgentConnectionsCallablePayload} from
  "../../shared/generated/listAgentConnectionsCallablePayload";
import type {UpdateAgentConnectionCallablePayload} from
  "../../shared/generated/updateAgentConnectionCallablePayload";
import {validateDecideAgentApprovalCallablePayload} from
  "../../shared/generated/validators/decideAgentApprovalInput";
import {validateDecideAgentConnectionCallablePayload} from
  "../../shared/generated/validators/decideAgentConnectionInput";
import {validateDisconnectAgentCallablePayload} from
  "../../shared/generated/validators/disconnectAgentInput";
import {validateGetAgentConnectionCallablePayload} from
  "../../shared/generated/validators/getAgentConnectionInput";
import {validateListAgentActivityCallablePayload} from
  "../../shared/generated/validators/listAgentActivityInput";
import {validateListAgentApprovalsCallablePayload} from
  "../../shared/generated/validators/listAgentApprovalsInput";
import {validateListAgentConnectionsCallablePayload} from
  "../../shared/generated/validators/listAgentConnectionsInput";
import {validateUpdateAgentConnectionCallablePayload} from
  "../../shared/generated/validators/updateAgentConnectionInput";
import {requirePhoneVerifiedCaller} from "../envelope";
import {accountOf} from "./access";
import {
  listAgentActivity as activity, type AgentActivityPage,
} from "./activity";
import {
  decideAgentApproval as answer, listAgentApprovals as waiting,
  type ApprovalView, type DecisionResult,
} from "./approvals";
import {
  disconnectAgent as disconnect, listAgentConnections as list,
  managedOrganizers, updateAgentConnection as update, type ManagedOrganizer,
} from "./connections";
import {
  decideAgentConnection as decide, readAgentConnection,
  type AgentConnectionView,
} from "./door";
import {AGENT_COMMAND_HANDLERS} from "./handlers";

// A team member's side of connecting an agent (door.ts), on the website's
// consent screen: read the pending request, then approve it for one
// organizer they manage with the scopes they tick, or deny it. The member
// signs in with a phone code, as in Catch Host, because the agent's commands
// run as them. Later they see what their agents did (activity.ts), answer
// what they ask for (approvals.ts), and change what they may do or disconnect
// them (connections.ts).

export function rethrow(error: unknown): never {
  if (error instanceof OAuthError) {
    if (error.status === 409) {
      throw new HttpsError("failed-precondition", error.message,
        {reason: "connection_closed"});
    }
    throw new HttpsError(error.status === 404 ? "not-found" :
      error.status === 400 ? "invalid-argument" :
        error.status === 403 ? "permission-denied" : "failed-precondition",
    error.message);
  }
  throw error;
}

const deps = () => ({db: admin.firestore(), now: () => new Date()});

/**
 * A pending agent connection request, the scopes it asks for and the
 * organizers the member may connect it to.
 */
export const getAgentConnection = callable<GetAgentConnectionCallablePayload,
  SignedInActor, AgentConnectionView & {organizers: ManagedOrganizer[]}>({
    name: "getAgentConnection",
    policy: signedIn,
    input: validateGetAgentConnectionCallablePayload,
    handle: async ({request, data, actor}) => {
      requirePhoneVerifiedCaller(request);
      const door = deps();
      const [view, organizers] = await Promise.all([
        readAgentConnection(door, data.requestId).catch(rethrow),
        managedOrganizers(door.db, actor.uid)]);
      return {...view, organizers};
    },
  });

/** Approves a pending agent connection for one organizer, or denies it. */
export const decideAgentConnection = callable<
  DecideAgentConnectionCallablePayload, SignedInActor, {redirectUrl: string}>({
    name: "decideAgentConnection",
    policy: signedIn,
    input: validateDecideAgentConnectionCallablePayload,
    handle: ({request, data, actor}) => {
      requirePhoneVerifiedCaller(request);
      return decide(deps(), actor.uid, {
        requestId: data.requestId, decision: data.decision,
        ...(data.organizerId ? {organizerId: data.organizerId} : {}),
        ...(data.scopes ? {scopes: data.scopes} : {}),
      }).catch(rethrow);
    },
  });

/** The agents connected to the organizers the member manages. */
export const listAgentConnections = callable<
  ListAgentConnectionsCallablePayload, SignedInActor,
  Awaited<ReturnType<typeof list>>>({
    name: "listAgentConnections",
    policy: signedIn,
    input: validateListAgentConnectionsCallablePayload,
    handle: ({data, actor}) =>
      list(deps(), actor.uid, data.organizerId).catch(rethrow),
  });

/** Replaces what an agent may do, by the member who connected it. */
export const updateAgentConnection = callable<
  UpdateAgentConnectionCallablePayload, SignedInActor,
  Awaited<ReturnType<typeof update>>>({
    name: "updateAgentConnection",
    policy: signedIn,
    input: validateUpdateAgentConnectionCallablePayload,
    handle: ({request, data, actor}) => {
      requirePhoneVerifiedCaller(request);
      return update(deps(), actor.uid, data).catch(rethrow);
    },
  });

/** Ends one agent's connection, by its member or the organizer's owner. */
export const disconnectAgent = callable<DisconnectAgentCallablePayload,
  SignedInActor, {disconnected: true}>({
    name: "disconnectAgent",
    policy: signedIn,
    input: validateDisconnectAgentCallablePayload,
    handle: ({data, actor}) =>
      disconnect(deps(), actor.uid, data).catch(rethrow),
  });

/** What one agent did in the last 30 days, for its member or the owner. */
export const listAgentActivity = callable<ListAgentActivityCallablePayload,
  SignedInActor, AgentActivityPage>({
    name: "listAgentActivity",
    policy: signedIn,
    input: validateListAgentActivityCallablePayload,
    handle: ({data, actor}) =>
      activity(deps(), actor.uid, data).catch(rethrow),
  });

/** What the caller's own agents asked them to approve. */
export const listAgentApprovals = callable<ListAgentApprovalsCallablePayload,
  SignedInActor, {approvals: ApprovalView[]}>({
    name: "listAgentApprovals",
    policy: signedIn,
    input: validateListAgentApprovalsCallablePayload,
    handle: ({actor}) => waiting(deps(), actor.uid).catch(rethrow),
  });

/**
 * The caller's answer to one request. Approving runs the command in this
 * Function, so it has the limits of the longest one, prepareEventUpdate.
 */
export const decideAgentApproval = callableWithLimits<
  DecideAgentApprovalCallablePayload, SignedInActor, DecisionResult>(
    {concurrency: 2, maxInstances: 5, timeoutSeconds: 120}, {
      name: "decideAgentApproval",
      policy: signedIn,
      input: validateDecideAgentApprovalCallablePayload,
      handle: ({request, data, actor}) => {
        requirePhoneVerifiedCaller(request);
        return answer({...deps(), accountOf, handlers: AGENT_COMMAND_HANDLERS},
          request, actor.uid, data).catch(rethrow);
      },
    });
