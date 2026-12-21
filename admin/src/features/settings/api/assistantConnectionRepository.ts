import {httpsCallable} from "firebase/functions";
import {loadAdminCallableValidators} from
  "../../../generated/validators/adminCallableValidators";
import {functions} from "../../../shared/api/firebaseFunctions";
import {dataMode} from "../../../shared/api/dataMode";

/** A pending MCP connection request, as the Owner sees it before answering. */
export type AssistantConnectionRequest = {
  requestId: string;
  /** What the connecting app calls itself; it chose this name. */
  clientName: string;
  /** Where the approval is sent back to. */
  redirectHost: string;
  expiresAt: string;
  assistants: Array<{
    clientId: string;
    displayName: string;
    delegation: {allowedActions: string[]; organizers: number | "queue"; expiresAt: string} | null;
  }>;
};

async function call<Request extends object, Response>(name: string, payload: Request): Promise<Response> {
  const {validateAdminCallableRequest, validateAdminCallableResponse} = await loadAdminCallableValidators(name);
  validateAdminCallableRequest(name, payload);
  const result = await httpsCallable<Request, Response>(functions, name)(payload);
  validateAdminCallableResponse(name, result.data);
  return result.data;
}

export async function getAssistantConnection(requestId: string): Promise<AssistantConnectionRequest> {
  if (dataMode() === "sample") {
    return {requestId, clientName: "Example assistant", redirectHost: "assistant.example.com",
      expiresAt: new Date(Date.now() + 10 * 60_000).toISOString(),
      assistants: [{clientId: "example-agent", displayName: "example-agent",
        delegation: {allowedActions: ["outreach.status", "outreach.next", "outreach.confirm"],
          organizers: "queue", expiresAt: new Date(Date.now() + 6 * 86_400_000).toISOString()}}]};
  }
  return call("adminGetAssistantConnection", {requestId});
}

export async function decideAssistantConnection(input: {
  requestId: string; decision: "approve" | "deny"; clientId?: string;
}): Promise<{redirectUrl: string}> {
  if (dataMode() === "sample") throw new Error("Connections aren't available with sample data.");
  return call("adminDecideAssistantConnection", input);
}
