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

/** What the Owner may let an assistant do; the server maps each to actions. */
export type AssistantPermission = "send" | "draft" | "demo" | "records";

export type AssistantAccess = {permissions: AssistantPermission[]; organizerIds?: string[]};

export type AssistantOrganizer = {organizerId: string; name: string; city: string | null};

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
  requestId: string; decision: "approve" | "deny"; clientId?: string; access?: AssistantAccess;
}): Promise<{redirectUrl: string}> {
  if (dataMode() === "sample") throw new Error("Connections aren't available with sample data.");
  return call("adminDecideAssistantConnection", input);
}

/** Organizers with a Sales account whose name matches, to limit an assistant to. */
export async function searchAssistantOrganizers(query: string): Promise<AssistantOrganizer[]> {
  if (dataMode() === "sample") {
    return [{organizerId: "example-run-club", name: "Example Run Club", city: "Mumbai"},
      {organizerId: "example-supper-club", name: "Example Supper Club", city: "Mumbai"}]
      .filter((organizer) => organizer.name.toLocaleLowerCase().includes(query.toLocaleLowerCase()));
  }
  const page = await call<{query: string; limit: 25}, {rows: AssistantOrganizer[]}>(
    "adminListSalesAccounts", {query, limit: 25});
  return page.rows;
}
