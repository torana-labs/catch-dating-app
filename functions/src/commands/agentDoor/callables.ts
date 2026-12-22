import * as admin from "firebase-admin";
import {HttpsError} from "firebase-functions/v2/https";
import {OAuthError} from "../../platform/agentAccess/oauth";
import {callable} from "../../platform/callables/callable";
import {signedIn, type SignedInActor} from "../../platform/callables/policies";
import type {DecideAgentConnectionCallablePayload} from
  "../../shared/generated/decideAgentConnectionCallablePayload";
import type {DisconnectAgentCallablePayload} from
  "../../shared/generated/disconnectAgentCallablePayload";
import type {GetAgentConnectionCallablePayload} from
  "../../shared/generated/getAgentConnectionCallablePayload";
import type {ListAgentConnectionsCallablePayload} from
  "../../shared/generated/listAgentConnectionsCallablePayload";
import {validateDecideAgentConnectionCallablePayload} from
  "../../shared/generated/validators/decideAgentConnectionInput";
import {validateDisconnectAgentCallablePayload} from
  "../../shared/generated/validators/disconnectAgentInput";
import {validateGetAgentConnectionCallablePayload} from
  "../../shared/generated/validators/getAgentConnectionInput";
import {validateListAgentConnectionsCallablePayload} from
  "../../shared/generated/validators/listAgentConnectionsInput";
import {requirePhoneVerifiedCaller} from "../envelope";
import {
  disconnectAgent as disconnect, listAgentConnections as list,
  managedOrganizers, type ManagedOrganizer,
} from "./connections";
import {
  decideAgentConnection as decide, readAgentConnection,
  type AgentConnectionView,
} from "./door";

// A team member's side of connecting an agent (door.ts), on the website's
// consent screen: read the pending request, then approve it for one
// organizer they manage with the scopes they tick, or deny it. The member
// signs in with a phone code, as in Catch Host, because the agent's commands
// run as them. Later they see and disconnect their agents (connections.ts)
// on the website or in Catch Host.

function rethrow(error: unknown): never {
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

/** Ends one agent's connection, by its member or the organizer's owner. */
export const disconnectAgent = callable<DisconnectAgentCallablePayload,
  SignedInActor, {disconnected: true}>({
    name: "disconnectAgent",
    policy: signedIn,
    input: validateDisconnectAgentCallablePayload,
    handle: ({data, actor}) =>
      disconnect(deps(), actor.uid, data).catch(rethrow),
  });
