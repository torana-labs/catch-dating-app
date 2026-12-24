import {httpsCallable} from "../../../shared/api/httpsCallable";
import {loadAdminCallableValidators} from
  "../../../generated/validators/adminCallableValidators";
import type {AdminListAgentAppsCallableResponse} from
  "../../../generated/contracts/adminListAgentAppsCallableResponse";
import type {AdminSetAgentAppBlockCallablePayload} from
  "../../../generated/contracts/adminSetAgentAppBlockCallablePayload";
import type {AdminSetAgentAppBlockCallableResponse} from
  "../../../generated/contracts/adminSetAgentAppBlockCallableResponse";
import {dataMode} from "../../../shared/api/dataMode";
import {functions} from "../../../shared/api/firebaseFunctions";

export type AgentAppList = AdminListAgentAppsCallableResponse;
/** One app organizers connected their agents with, or one staff blocked. */
export type AgentApp = AgentAppList["apps"][number];

async function call<Request extends object, Response>(name: string, payload: Request): Promise<Response> {
  const {validateAdminCallableRequest, validateAdminCallableResponse} = await loadAdminCallableValidators(name);
  validateAdminCallableRequest(name, payload);
  const result = await httpsCallable<Request, Response>(functions, name)(payload);
  validateAdminCallableResponse(name, result.data);
  return result.data;
}

export async function listAgentApps(): Promise<AgentAppList> {
  if (dataMode() === "sample") {
    const days = (count: number) => new Date(Date.now() + count * 86_400_000).toISOString();
    return {truncated: false, apps: [
      {appKey: "https://notes.example.com", names: ["Sample Notes"], connections: 3, organizers: 2, lastActiveAt: days(-2),
        block: {reason: "It kept guests' answers after organizers disconnected it.", blockedAt: days(-1)}},
      {appKey: "https://agent.example.com", names: ["Example Agent"], connections: 14, organizers: 9, lastActiveAt: days(0), block: null},
      {appKey: "localhost sample helper", names: ["Sample Helper"], connections: 1, organizers: 1, lastActiveAt: days(-4), block: null},
    ]};
  }
  return call("adminListAgentApps", {});
}

export async function setAgentAppBlock(input: AdminSetAgentAppBlockCallablePayload):
  Promise<AdminSetAgentAppBlockCallableResponse> {
  if (dataMode() === "sample") throw new Error("Agent apps can't be changed with sample data.");
  return call("adminSetAgentAppBlock", input);
}
