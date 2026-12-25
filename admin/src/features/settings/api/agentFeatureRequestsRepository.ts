import {httpsCallable} from "../../../shared/api/httpsCallable";
import {loadAdminCallableValidators} from
  "../../../generated/validators/adminCallableValidators";
import type {AdminListAgentFeatureRequestsCallablePayload} from
  "../../../generated/contracts/adminListAgentFeatureRequestsCallablePayload";
import type {AdminListAgentFeatureRequestsCallableResponse} from
  "../../../generated/contracts/adminListAgentFeatureRequestsCallableResponse";
import {dataMode} from "../../../shared/api/dataMode";
import {functions} from "../../../shared/api/firebaseFunctions";

export type AgentFeatureRequestPage = AdminListAgentFeatureRequestsCallableResponse;
/** Something an organizer asked their agent for that its tools can't do. */
export type AgentFeatureRequest = AgentFeatureRequestPage["requests"][number];

const name = "adminListAgentFeatureRequests";

export async function listAgentFeatureRequests(cursor: string | null): Promise<AgentFeatureRequestPage> {
  if (dataMode() === "sample") {
    const days = (count: number) => new Date(Date.now() + count * 86_400_000).toISOString();
    return {nextCursor: null, requests: [
      {featureRequestId: "a".repeat(64), organizerId: "sample-one", organizerName: "Harbor Lane Runners", agentName: "Example Agent",
        request: "Run a chess ladder where players move up when they win.", eventKind: "chess ladder", fit: "partly",
        offered: "A game night with scores.", at: days(-1)},
      {featureRequestId: "b".repeat(64), organizerId: "sample-two", organizerName: null, agentName: "Sample Notes",
        request: "Print name badges for everyone who booked.", eventKind: null, fit: "nothing", offered: null, at: days(-3)},
    ]};
  }
  const payload: AdminListAgentFeatureRequestsCallablePayload = cursor ? {cursor} : {};
  const {validateAdminCallableRequest, validateAdminCallableResponse} = await loadAdminCallableValidators(name);
  validateAdminCallableRequest(name, payload);
  const result = await httpsCallable<typeof payload, AgentFeatureRequestPage>(functions, name)(payload);
  validateAdminCallableResponse(name, result.data);
  return result.data;
}
