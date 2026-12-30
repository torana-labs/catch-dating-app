import type {DecideAgentApprovalCallablePayload} from "../../../../functions/src/platform/generated/decideAgentApprovalCallablePayload";
import type {DecideAgentApprovalCallableResponse} from "../../../../functions/src/platform/generated/decideAgentApprovalCallableResponse";
import type {DecideAgentConnectionCallablePayload} from "../../../../functions/src/platform/generated/decideAgentConnectionCallablePayload";
import type {DecideAgentConnectionCallableResponse} from "../../../../functions/src/platform/generated/decideAgentConnectionCallableResponse";
import type {DisconnectAgentCallablePayload} from "../../../../functions/src/platform/generated/disconnectAgentCallablePayload";
import type {DisconnectAgentCallableResponse} from "../../../../functions/src/platform/generated/disconnectAgentCallableResponse";
import type {GetAgentConnectionCallablePayload} from "../../../../functions/src/platform/generated/getAgentConnectionCallablePayload";
import type {GetAgentConnectionCallableResponse} from "../../../../functions/src/platform/generated/getAgentConnectionCallableResponse";
import type {ListAgentActivityCallablePayload} from "../../../../functions/src/platform/generated/listAgentActivityCallablePayload";
import type {ListAgentActivityCallableResponse} from "../../../../functions/src/platform/generated/listAgentActivityCallableResponse";
import type {ListAgentApprovalsCallableResponse} from "../../../../functions/src/platform/generated/listAgentApprovalsCallableResponse";
import type {ListAgentConnectionsCallablePayload} from "../../../../functions/src/platform/generated/listAgentConnectionsCallablePayload";
import type {ListAgentConnectionsCallableResponse} from "../../../../functions/src/platform/generated/listAgentConnectionsCallableResponse";
import type {UpdateAgentConnectionCallablePayload} from "../../../../functions/src/platform/generated/updateAgentConnectionCallablePayload";
import type {UpdateAgentConnectionCallableResponse} from "../../../../functions/src/platform/generated/updateAgentConnectionCallableResponse";
import {claimFirebaseConfigured} from "./firebaseConfig";
import {invokeWebsiteCallable} from "./runtime";

/**
 * An organizer team member's side of outside AI agents
 * (functions/src/surfaces/website/commands/agentDoor): the consent page's request and answer,
 * the connected agents an organizer has, what each did, and what they ask the
 * member to approve. Every call needs a signed-in
 * account with a code-verified phone. The answer's redirectUrl carries a
 * one-time code, so it is never logged or stored.
 */
export type {
  DecideAgentConnectionCallablePayload,
  GetAgentConnectionCallableResponse,
  ListAgentConnectionsCallableResponse,
  ListAgentActivityCallableResponse,
  ListAgentApprovalsCallableResponse,
  DecideAgentApprovalCallableResponse,
  UpdateAgentConnectionCallableResponse,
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

export function updateAgentConnection(payload: UpdateAgentConnectionCallablePayload): Promise<UpdateAgentConnectionCallableResponse> {
  return invokeWebsiteCallable("updateAgentConnection", payload, claimFirebaseConfigured, capability);
}

export function disconnectAgent(payload: DisconnectAgentCallablePayload): Promise<DisconnectAgentCallableResponse> {
  return invokeWebsiteCallable("disconnectAgent", payload, claimFirebaseConfigured, capability);
}

export function listAgentActivity(payload: ListAgentActivityCallablePayload): Promise<ListAgentActivityCallableResponse> {
  return invokeWebsiteCallable("listAgentActivity", payload, claimFirebaseConfigured, capability);
}

export function listAgentApprovals(): Promise<ListAgentApprovalsCallableResponse> {
  return invokeWebsiteCallable("listAgentApprovals", {}, claimFirebaseConfigured, capability);
}

export function decideAgentApproval(payload: Omit<DecideAgentApprovalCallablePayload, "surface">):
  Promise<DecideAgentApprovalCallableResponse> {
  return invokeWebsiteCallable("decideAgentApproval", {...payload, surface: "website"}, claimFirebaseConfigured, capability);
}
