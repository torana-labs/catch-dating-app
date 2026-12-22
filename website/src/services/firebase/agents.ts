import type {DecideAgentConnectionCallablePayload} from "../../../../functions/src/shared/generated/decideAgentConnectionCallablePayload";
import type {DecideAgentConnectionCallableResponse} from "../../../../functions/src/shared/generated/decideAgentConnectionCallableResponse";
import type {DisconnectAgentCallablePayload} from "../../../../functions/src/shared/generated/disconnectAgentCallablePayload";
import type {DisconnectAgentCallableResponse} from "../../../../functions/src/shared/generated/disconnectAgentCallableResponse";
import type {GetAgentConnectionCallablePayload} from "../../../../functions/src/shared/generated/getAgentConnectionCallablePayload";
import type {GetAgentConnectionCallableResponse} from "../../../../functions/src/shared/generated/getAgentConnectionCallableResponse";
import type {ListAgentConnectionsCallablePayload} from "../../../../functions/src/shared/generated/listAgentConnectionsCallablePayload";
import type {ListAgentConnectionsCallableResponse} from "../../../../functions/src/shared/generated/listAgentConnectionsCallableResponse";
import {claimFirebaseConfigured} from "../../firebaseConfig";
import {invokeWebsiteCallable} from "./runtime";

/**
 * An organizer team member's side of outside AI agents
 * (functions/src/commands/agentDoor): the consent page's request and answer,
 * and the connected agents an organizer has. Every call needs a signed-in
 * account with a code-verified phone. The answer's redirectUrl carries a
 * one-time code, so it is never logged or stored.
 */
export type {
  DecideAgentConnectionCallablePayload,
  GetAgentConnectionCallableResponse,
  ListAgentConnectionsCallableResponse,
};

const capability = "Agent connections";

export function getAgentConnection(payload: GetAgentConnectionCallablePayload): Promise<GetAgentConnectionCallableResponse> {
  return invokeWebsiteCallable("getAgentConnection", payload, claimFirebaseConfigured, capability);
}

export function decideAgentConnection(payload: DecideAgentConnectionCallablePayload): Promise<DecideAgentConnectionCallableResponse> {
  return invokeWebsiteCallable("decideAgentConnection", payload, claimFirebaseConfigured, capability);
}

export function listAgentConnections(payload: ListAgentConnectionsCallablePayload = {}): Promise<ListAgentConnectionsCallableResponse> {
  return invokeWebsiteCallable("listAgentConnections", payload, claimFirebaseConfigured, capability);
}

export function disconnectAgent(payload: DisconnectAgentCallablePayload): Promise<DisconnectAgentCallableResponse> {
  return invokeWebsiteCallable("disconnectAgent", payload, claimFirebaseConfigured, capability);
}
