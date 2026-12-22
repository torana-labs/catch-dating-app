import * as admin from "firebase-admin";
import {HttpsError} from "firebase-functions/v2/https";
import {OAuthError} from "../../platform/agentAccess/oauth";
import {callable} from "../../platform/callables/callable";
import {signedIn, type SignedInActor} from "../../platform/callables/policies";
import type {DecideAgentConnectionCallablePayload} from
  "../../shared/generated/decideAgentConnectionCallablePayload";
import type {GetAgentConnectionCallablePayload} from
  "../../shared/generated/getAgentConnectionCallablePayload";
import {validateDecideAgentConnectionCallablePayload} from
  "../../shared/generated/validators/decideAgentConnectionInput";
import {validateGetAgentConnectionCallablePayload} from
  "../../shared/generated/validators/getAgentConnectionInput";
import {requirePhoneVerifiedCaller} from "../envelope";
import {
  decideAgentConnection as decide, readAgentConnection,
  type AgentConnectionView,
} from "./door";

// A team member's side of connecting an agent (door.ts), on the website's
// consent screen: read the pending request, then approve it for one
// organizer they manage with the scopes they tick, or deny it. The member
// signs in with a phone code, as in Catch Host, because the agent's commands
// run as them.

function rethrow(error: unknown): never {
  if (error instanceof OAuthError) {
    throw new HttpsError(error.status === 404 ? "not-found" :
      error.status === 400 ? "invalid-argument" : "failed-precondition",
    error.message);
  }
  throw error;
}

const deps = () => ({db: admin.firestore(), now: () => new Date()});

/** A pending agent connection request and the scopes it asks for. */
export const getAgentConnection = callable<GetAgentConnectionCallablePayload,
  SignedInActor, AgentConnectionView>({
    name: "getAgentConnection",
    policy: signedIn,
    input: validateGetAgentConnectionCallablePayload,
    handle: ({request, data}) => {
      requirePhoneVerifiedCaller(request);
      return readAgentConnection(deps(), data.requestId).catch(rethrow);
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
