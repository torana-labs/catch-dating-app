import {httpsCallable} from "../../../shared/api/httpsCallable";
import {loadAdminCallableValidators} from
  "../../../generated/validators/adminCallableValidators";
import {functions} from "../../../shared/api/firebaseFunctions";
import {dataMode} from "../../../shared/api/dataMode";

/** A pending MCP connection request, as the staff member sees it before answering. */
export type AssistantConnectionRequest = {
  requestId: string;
  /** What the connecting app calls itself; it chose this name. */
  clientName: string;
  /** Where the approval is sent back to. */
  redirectHost: string;
  expiresAt: string;
  /** The caller's own assistants, and for the Owner those whose access ended. */
  assistants: Array<{
    clientId: string;
    displayName: string;
    delegation: {allowedActions: string[]; permissions: AssistantPermission[]; adminPermissions: string[]; organizers: AssistantHosts | number;
      namedOrganizers: Array<{organizerId: string; name: string | null}>; expiresAt: string} | null;
  }>;
};

/** What an assistant may do in Sales; the server maps each to actions. */
export type AssistantPermission = "send" | "draft" | "demo" | "records";

/** Every Sales host, the outreach queue only, or the hosts assigned to the person it acts for. */
export type AssistantHosts = "all" | "queue" | "assigned";

/** Without organizerIds, the Sales permissions cover every host the person works on. */
export type AssistantAccess = {permissions: AssistantPermission[]; adminPermissions?: string[]; organizerIds?: string[]};

export type AssistantOrganizer = {organizerId: string; name: string; city: string | null};

/** An assistant with access to Admin, or whose access has run out. */
export type ConnectedAssistant = {
  clientId: string;
  /** Who it acts for. */
  person: {uid: string; name: string} | null;
  /** What the connected app calls itself; null when no app is signed in. */
  appName: string | null;
  connected: boolean;
  lastActiveAt: string | null;
  permissions: AssistantPermission[];
  adminPermissions: string[];
  /** Actions outside those permissions, given through the HTTP API. */
  otherActions: string[];
  /** Newer actions of those permissions, which the Owner hasn't approved yet. */
  missingActions: string[];
  organizers: AssistantHosts | Array<{organizerId: string; name: string | null}>;
  delegationId: string | null;
  expiresAt: string | null;
  ended: boolean;
};

/** Access the caller asked the Owner for. */
export type WaitingAssistant = {approvalId: string; agentName: string; requestedAt: string};
export type ConnectedAssistants = {assistants: ConnectedAssistant[]; waiting: WaitingAssistant[]};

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
          permissions: ["send"], adminPermissions: ["listings.review"], organizers: "queue", namedOrganizers: [], expiresAt: new Date(Date.now() + 6 * 86_400_000).toISOString()}}]};
  }
  return call("adminGetAssistantConnection", {requestId});
}

export async function decideAssistantConnection(input: {
  requestId: string; decision: "approve" | "deny"; clientId?: string; access?: AssistantAccess;
}): Promise<{redirectUrl: string | null; askedOwner: boolean}> {
  if (dataMode() === "sample") throw new Error("Connections aren't available with sample data.");
  return call("adminDecideAssistantConnection", input);
}

export async function listConnectedAssistants(): Promise<ConnectedAssistants> {
  if (dataMode() === "sample") {
    const days = (count: number) => new Date(Date.now() + count * 86_400_000).toISOString();
    const owner = {uid: "sample-owner", name: "Sample Owner"};
    return {waiting: [], assistants: [
      {clientId: "example-drafter", person: owner, adminPermissions: [], appName: null, connected: false, lastActiveAt: null, permissions: ["draft", "records"],
        otherActions: [], missingActions: [], organizers: [{organizerId: "example-run-club", name: "Example Run Club"},
          {organizerId: "example-supper-club", name: "Example Supper Club"}],
        delegationId: "access-example-drafter", expiresAt: days(-2), ended: true},
      {clientId: "example-agent", person: owner, adminPermissions: ["listings.review", "support.inbox"], appName: "Example assistant", connected: true, lastActiveAt: days(0), permissions: ["send"],
        otherActions: [], missingActions: ["activities.log"], organizers: "queue", delegationId: "access-example-agent",
        expiresAt: days(62), ended: false},
      {clientId: "example-researcher", person: owner, adminPermissions: [], appName: "Example researcher", connected: true, lastActiveAt: days(-1),
        permissions: ["send", "draft", "demo", "records"], otherActions: [], missingActions: [], organizers: "all",
        delegationId: "access-example-researcher", expiresAt: days(88), ended: false},
    ]};
  }
  return call<object, ConnectedAssistants>("adminListAssistantConnections", {});
}

export async function updateConnectedAssistant(input:
  {clientId: string; decision: "renew"; delegationId: string} | {clientId: string; decision: "revoke"} |
  {clientId: string; decision: "change"; delegationId?: string; access: AssistantAccess}):
  Promise<{expiresAt: string | null; askedOwner: boolean}> {
  if (dataMode() === "sample") throw new Error("Assistants can't be changed with sample data.");
  return call("adminUpdateAssistantConnection", input);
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

export type AssistantActivityEntry = {activityId: string; action: string; at: string;
  outcome: "done" | "previewed" | "saved" | "refused" | "failed" | "asked" | "approved" | "declined"};
export type AssistantActivityPage = {entries: AssistantActivityEntry[]; nextCursor: string | null};

/** What one assistant did in the last 30 days, newest first. */
export async function listAssistantActivity(clientId: string, cursor: string | null): Promise<AssistantActivityPage> {
  if (dataMode() === "sample") {
    return {nextCursor: null, entries: [
      {activityId: "one", action: "listings.list", outcome: "done", at: new Date().toISOString()},
      {activityId: "two", action: "tasks.upsert", outcome: "saved", at: new Date(Date.now() - 3_600_000).toISOString()}]};
  }
  return call("adminListAssistantActivity", {clientId, ...(cursor ? {cursor} : {})});
}
