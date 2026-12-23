import {adminRolesFromToken} from "../platform/adminAuth";
import {createAdminAuditLogInTransaction} from "../platform/adminAudit";
import {BRAND} from "../shared/generated/brand";
import {
  decideConnection, handleOAuth as handleDoorOAuth, issuerFor as doorIssuerFor,
  OAuthError, readPendingConnection, type DoorRequest, type DoorResponse,
  type OAuthDeps, type OAuthDoor,
} from "../platform/agentAccess/oauth";
import {
  accessPermissions, accessScope, approvalDelegation, assistantAuthUid,
  assistantClientId, liveDelegation, namedOrganizers, prepareDelegation,
  type AccessPermission, type AccessRequest,
} from "./access";

// The Sales door's OAuth settings (see mcp.ts and README.md). The OAuth 2.1
// server itself is shared by every agent door (platform/agentAccess). Here
// an approval binds the connection to one assistant client account: a new
// one it creates with the access the Admin Owner ticks at Settings →
// Assistants, or one that already exists. The tokens never carry admin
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
    delegation: {allowedActions: string[]; permissions: AccessPermission[];
      organizers: number | "queue" | "all";
      namedOrganizers: Array<{organizerId: string; name: string | null}>;
      expiresAt: string} | null}>;
}

/** What the Owner sees before approving: the client and the assistants. */
export async function readConnectionRequest(deps: OAuthDeps,
  requestId: string): Promise<ConnectionRequestView> {
  const pending = await readPendingConnection(deps, SALES_OAUTH_DOOR,
    requestId);
  const clients = (await deps.db.collection("assistantClients")
    .where("active", "==", true).limit(20).get()).docs;
  const assistants = await Promise.all(clients.map(async (doc) => {
    const live = (await liveDelegation(deps.db, doc.id, deps.now()))?.data;
    const named = await namedOrganizers(deps.db, live);
    return {clientId: doc.id, displayName: doc.id,
      delegation: live ? {
        allowedActions: (live.allowedActions as string[]) ?? [],
        permissions: accessPermissions((live.allowedActions as string[]) ??
          []).permissions,
        organizers: live.hostScope === "all" ? "all" as const :
          named.length ? named.length : "queue" as const,
        namedOrganizers: named,
        expiresAt: String(live.expiresAt)} : null};
  }));
  return {requestId, clientName: pending.clientName,
    redirectHost: pending.redirectHost, expiresAt: pending.expiresAt,
    assistants};
}

export interface ConnectionDecisionDeps extends OAuthDeps {
  getUser(uid: string): Promise<{
    disabled: boolean; customClaims?: Record<string, unknown>;
  }>;
  /** Creates the account if it is missing: no password, email or phone. */
  ensureAccount(uid: string, displayName: string): Promise<void>;
}

/** Access goes from a current Owner to an account with no Admin role. */
export async function assertAccessParties(
  deps: Pick<ConnectionDecisionDeps, "getUser">, ownerUid: string,
  authUid: string): Promise<void> {
  const [owner, account] = await Promise.all([deps.getUser(ownerUid),
    deps.getUser(authUid)]);
  if (owner.disabled || owner.customClaims?.adminOwner !== true) {
    throw new OAuthError(403, "access_denied",
      "Current admin owner required.");
  }
  if (account.disabled ||
      adminRolesFromToken(account.customClaims).length > 0) {
    throw new OAuthError(409, "invalid_request",
      "An assistant must be a separate account with no Admin role.");
  }
}

export interface ConnectionDecision {
  requestId: string;
  decision: "approve" | "deny";
  /** An existing assistant account; without it, approval creates one. */
  clientId?: string;
  /** What the assistant may do. An existing account may keep what it has. */
  access?: AccessRequest;
}

/**
 * The Owner's answer. Approval binds the connection to one assistant
 * account. Without a clientId it creates the account; with access it issues
 * the account's delegation, replacing any earlier one. The account, its
 * access, the audit entry and the approval commit together. A denial returns
 * access_denied. Either way the request closes.
 */
export async function decideConnectionRequest(deps: ConnectionDecisionDeps,
  ownerUid: string, input: ConnectionDecision):
  Promise<{redirectUrl: string}> {
  const {requestId, decision, access} = input;
  if (decision === "deny") {
    return decideConnection(deps, SALES_OAUTH_DOOR, ownerUid,
      {requestId, decision});
  }
  const scope = access ? accessScope(access) : null;
  if (!input.clientId && !scope) {
    throw new OAuthError(400, "invalid_request",
      "Choose what this assistant may do.");
  }
  if (scope && "problem" in scope) {
    throw new OAuthError(400, "invalid_request", scope.problem);
  }
  let clientId = input.clientId;
  if (!clientId) {
    // The request is checked before the account exists. If the approval then
    // fails, a retry of the same request finds the same powerless account.
    const pending = await readPendingConnection(deps, SALES_OAUTH_DOOR,
      requestId);
    clientId = assistantClientId(pending.clientName, requestId);
    await deps.ensureAccount(assistantAuthUid(clientId), pending.clientName);
  }
  const boundId = clientId;
  return decideConnection(deps, SALES_OAUTH_DOOR, ownerUid, {requestId,
    decision, subject: async (tx) => {
      const ref = deps.db.collection("assistantClients").doc(boundId);
      const client = (await tx.get(ref)).data();
      if (input.clientId ? client?.active !== true : client !== undefined) {
        throw new OAuthError(409, "invalid_request",
          "Choose an active assistant account.");
      }
      if (!scope) return {clientId: boundId};
      const authUid = client ? String(client.authUid) :
        assistantAuthUid(boundId);
      await assertAccessParties(deps, ownerUid, authUid);
      const now = deps.now();
      const at = now.toISOString();
      const delegation = approvalDelegation({requestId, ownerUid,
        clientId: boundId, ...scope, now});
      const issue = await prepareDelegation(tx, deps.db, ownerUid, at,
        delegation);
      // Reads end here.
      if (!client) {
        tx.create(ref, {schemaVersion: 1, classification: "sales_private",
          clientId: boundId, authUid, active: true, revision: 1,
          createdAt: at, updatedAt: at, updatedByUid: ownerUid});
      }
      issue();
      createAdminAuditLogInTransaction(tx, deps.db,
        {uid: ownerUid, roles: ["adminOwner"]}, {
          action: "assistant.connections.approve",
          targetPath: ref.path, requestId,
          before: {accountExisted: client !== undefined},
          after: {delegationId: delegation.delegationId,
            allowedActions: delegation.allowedActions,
            hostScope: scope.hostScope,
            organizers: delegation.organizerIds.length,
            expiresAt: delegation.expiresAt, source: "salesAssistant"},
        }, {docId: `assistant_${delegation.delegationId}`});
      return {clientId: boundId};
    }});
}

/** Serves the Sales door's metadata and OAuth endpoints. */
export function handleOAuth(req: DoorRequest, res: DoorResponse,
  deps: OAuthDeps): Promise<boolean> {
  return handleDoorOAuth(req, res, deps, SALES_OAUTH_DOOR);
}
