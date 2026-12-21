import {BRAND} from "../shared/generated/brand";
import {
  decideConnection, handleOAuth as handleDoorOAuth, issuerFor as doorIssuerFor,
  OAuthError, readPendingConnection, type DoorRequest, type DoorResponse,
  type OAuthDeps, type OAuthDoor,
} from "../platform/agentAccess/oauth";

// The Sales door's OAuth settings (see mcp.ts and README.md). The OAuth 2.1
// server itself is shared by every agent door (platform/agentAccess). Here
// an approval binds the connection to one assistant client account, chosen
// by the Admin Owner at Settings → Assistants. The tokens never carry admin
// authority: each MCP call still resolves the client's live delegation and
// runs the same checks as the HTTP API.

export {OAuthError, allowedRedirectUri}
  from "../platform/agentAccess/oauth";
export type {OAuthDeps} from "../platform/agentAccess/oauth";

export const MCP_SCOPE = "sales.assistant";

export const OAUTH_COLLECTIONS = {
  clients: "assistantOAuthClients",
  requests: "assistantOAuthRequests",
  grants: "assistantOAuthGrants",
} as const;

/** The hosts an issuer may be named for: the Admin console's origins. */
export function defaultAllowedHosts(project = process.env.GCLOUD_PROJECT ??
  ""): string[] {
  const admin = new URL(BRAND.web.adminOrigin).host;
  const hosts = [admin, "catchdates-admin.web.app",
    "catchdates-admin.firebaseapp.com"];
  if (project) hosts.push(`${project}.web.app`, `${project}.firebaseapp.com`);
  if (process.env.FUNCTIONS_EMULATOR === "true") {
    hosts.push("localhost:5000", "127.0.0.1:5000", "localhost:5173");
  }
  return hosts;
}

export const SALES_OAUTH_DOOR: OAuthDoor = {
  collections: {...OAUTH_COLLECTIONS, budgets: "assistantGatewayBudgets"},
  classification: "sales_private",
  scopes: [MCP_SCOPE],
  resourceName: "Sales assistant",
  defaultOrigin: BRAND.web.adminOrigin,
  allowedHosts: () => defaultAllowedHosts(),
  consentPath: "/settings/assistants",
  tokenPrefix: "sa",
  requestFields: {clientId: null},
};

/** The issuer: the Admin origin the request came through. */
export function issuerFor(req: Pick<DoorRequest, "headers">,
  allowedHosts: readonly string[] = defaultAllowedHosts()): string {
  return doorIssuerFor(req, allowedHosts, BRAND.web.adminOrigin);
}

export interface ConnectionRequestView {
  requestId: string;
  clientName: string;
  redirectHost: string;
  expiresAt: string;
  assistants: Array<{clientId: string; displayName: string;
    delegation: {allowedActions: string[]; organizers: number | "queue";
      expiresAt: string} | null}>;
}

/** What the Owner sees before approving: the client and the assistants. */
export async function readConnectionRequest(deps: OAuthDeps,
  requestId: string): Promise<ConnectionRequestView> {
  const pending = await readPendingConnection(deps, SALES_OAUTH_DOOR,
    requestId);
  const now = deps.now().getTime();
  const clients = (await deps.db.collection("assistantClients")
    .where("active", "==", true).limit(20).get()).docs;
  const assistants = await Promise.all(clients.map(async (doc) => {
    const delegations = (await deps.db.collection("assistantDelegations")
      .where("clientId", "==", doc.id).limit(20).get()).docs
      .map((entry) => entry.data())
      .filter((entry) => entry.revoked !== true &&
        Date.parse(String(entry.expiresAt)) > now)
      .sort((a, b) => Date.parse(String(b.expiresAt)) -
        Date.parse(String(a.expiresAt)));
    const live = delegations[0];
    const organizerIds = Array.isArray(live?.organizerIds) ?
      live.organizerIds as string[] : [];
    return {clientId: doc.id, displayName: doc.id,
      delegation: live ? {
        allowedActions: (live.allowedActions as string[]) ?? [],
        organizers: organizerIds.length ? organizerIds.length :
          "queue" as const,
        expiresAt: String(live.expiresAt)} : null};
  }));
  return {requestId, clientName: pending.clientName,
    redirectHost: pending.redirectHost, expiresAt: pending.expiresAt,
    assistants};
}

/**
 * The Owner's answer. Approval binds the connection to one active assistant
 * client; a denial returns access_denied. Either way the request closes.
 */
export function decideConnectionRequest(deps: OAuthDeps,
  ownerUid: string, input: {requestId: string; decision: "approve" | "deny";
    clientId?: string}): Promise<{redirectUrl: string}> {
  return decideConnection(deps, SALES_OAUTH_DOOR, ownerUid, {
    requestId: input.requestId, decision: input.decision,
    subject: async (tx) => {
      const client = input.clientId ? (await tx.get(deps.db
        .collection("assistantClients").doc(input.clientId))).data() : null;
      if (!client || client.active !== true) {
        throw new OAuthError(409, "invalid_request",
          "Choose an active assistant client.");
      }
      return {clientId: input.clientId};
    },
  });
}

/** Serves the Sales door's metadata and OAuth endpoints. */
export function handleOAuth(req: DoorRequest, res: DoorResponse,
  deps: OAuthDeps): Promise<boolean> {
  return handleDoorOAuth(req, res, deps, SALES_OAUTH_DOOR);
}
