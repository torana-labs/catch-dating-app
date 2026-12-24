import {adminRolesFromToken, type AdminRoleClaim} from
  "../platform/adminAuth";
import {createAdminAuditLogInTransaction} from "../platform/adminAudit";
import {BRAND} from "../shared/generated/brand";
import {
  decideConnection, handleOAuth as handleDoorOAuth, issuerFor as doorIssuerFor,
  OAuthError, readPendingConnection, type DoorRequest, type DoorResponse,
  type OAuthDeps, type OAuthDoor,
} from "../platform/agentAccess/oauth";
import {
  accessPermissions, accessScope, adminPermissionsOf, approvalDelegation,
  assistantAuthUid, assistantClientId, hostsOf, latestDelegation,
  namedOrganizers, prepareDelegation, requestDelegationId,
  unrevokedDelegations, type AccessPermission, type AccessRequest,
} from "./access";

// The Admin door's OAuth settings (see mcp.ts and README.md). The OAuth 2.1
// server itself is shared by every agent door (platform/agentAccess). Here
// an approval binds the connection to one assistant client account, which
// acts for the staff member who connected it: a new one, with the access
// they tick at Settings → Assistants, or one of theirs that already exists.
// Only the Admin Owner's approval gives access; anyone else asks for it
// first (admin/agentDoor/connect.ts). The tokens never carry admin
// authority: each MCP call still resolves the client's live delegation and
// runs the same checks as the HTTP API.

export {OAuthError, allowedRedirectUri}
  from "../platform/agentAccess/oauth";
export type {OAuthDeps} from "../platform/agentAccess/oauth";

export const MCP_SCOPE = "sales.assistant";
/** The most assistant accounts a page reads. */
export const CLIENT_LIMIT = 50;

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
  resourceName: `${BRAND.name} Admin`,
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
      adminPermissions: string[];
      organizers: number | "queue" | "all" | "assigned";
      namedOrganizers: Array<{organizerId: string; name: string | null}>;
      expiresAt: string} | null}>;
}

/** A staff member, as the Admin callable saw them. */
export interface StaffCaller {
  uid: string;
  roles: readonly AdminRoleClaim[];
}

export const isOwner = ({roles}: StaffCaller): boolean =>
  roles.includes("adminOwner");

/**
 * What a staff member sees before answering: the client, and the assistants
 * they could use it as. Those act for them; the Owner may also give access
 * again to one whose access was taken away.
 */
export async function readConnectionRequest(deps: OAuthDeps,
  caller: StaffCaller, requestId: string): Promise<ConnectionRequestView> {
  const pending = await readPendingConnection(deps, SALES_OAUTH_DOOR,
    requestId);
  const clients = (await deps.db.collection("assistantClients")
    .where("active", "==", true).limit(CLIENT_LIMIT).get()).docs;
  const assistants = await Promise.all(clients.map(async (doc) => {
    const last = (await latestDelegation(deps.db, doc.id))?.data;
    if (last ? last.actorUid !== caller.uid : !isOwner(caller)) return [];
    const live = last && Date.parse(String(last.expiresAt)) >
      deps.now().getTime() ? last : undefined;
    const named = await namedOrganizers(deps.db, live);
    const hosts = hostsOf(live);
    return [{clientId: doc.id, displayName: doc.id,
      delegation: live ? {
        allowedActions: (live.allowedActions as string[]) ?? [],
        permissions: accessPermissions((live.allowedActions as string[]) ??
          []).permissions,
        adminPermissions: adminPermissionsOf(live),
        organizers: hosts === "named" ? named.length : hosts,
        namedOrganizers: named,
        expiresAt: String(live.expiresAt)} : null}];
  }));
  return {requestId, clientName: pending.clientName,
    redirectHost: pending.redirectHost, expiresAt: pending.expiresAt,
    assistants: assistants.flat()};
}

export interface ConnectionDecisionDeps extends OAuthDeps {
  getUser(uid: string): Promise<{
    disabled: boolean; customClaims?: Record<string, unknown>;
    displayName?: string; email?: string;
  }>;
  /** Creates the account if it is missing: no password, email or phone. */
  ensureAccount(uid: string, displayName: string): Promise<void>;
}

/**
 * Access comes from a current Owner, to an account with no Admin role, and
 * acts for someone who works in Admin now. Returns that person's roles.
 */
export async function assertAccessParties(
  deps: Pick<ConnectionDecisionDeps, "getUser">, parties: {ownerUid: string;
    actorUid: string; authUid: string}): Promise<AdminRoleClaim[]> {
  const [owner, actor, account] = await Promise.all([
    deps.getUser(parties.ownerUid), deps.getUser(parties.actorUid),
    deps.getUser(parties.authUid)]);
  if (owner.disabled || owner.customClaims?.adminOwner !== true) {
    throw new OAuthError(403, "access_denied",
      "Current admin owner required.");
  }
  if (account.disabled || parties.authUid === parties.actorUid ||
      adminRolesFromToken(account.customClaims).length > 0) {
    throw new OAuthError(409, "invalid_request",
      "An assistant must be a separate account with no Admin role.");
  }
  const roles = adminRolesFromToken(actor.customClaims);
  if (actor.disabled || !roles.length) {
    throw new OAuthError(409, "invalid_request",
      "The person this assistant acts for no longer works in Admin.");
  }
  return roles;
}

export const accessChanged = () => new OAuthError(409, "invalid_request",
  "This assistant's access has changed. Reload and try again.");

export interface AccessGrant {
  ownerUid: string;
  /** The staff member it acts for. */
  actorUid: string;
  clientId: string;
  /** Whether the account is created with its access. */
  isNew: boolean;
  access: AccessRequest;
  /** The access the person saw: null for none, undefined not to check. */
  replaces?: string | null;
  delegationId: string;
  auditAction: string;
  requestId: string;
}

/**
 * Reads what giving an assistant its access depends on, and returns the
 * writes: the account if it is new, its delegation in place of any earlier
 * one, and the audit entry. Call the returned function after every read.
 */
export async function prepareAccess(tx: FirebaseFirestore.Transaction,
  deps: ConnectionDecisionDeps, grant: AccessGrant):
  Promise<() => {expiresAt: string}> {
  const {ownerUid, actorUid, clientId, isNew, delegationId} = grant;
  const ref = deps.db.collection("assistantClients").doc(clientId);
  const [clientDoc, open] = await Promise.all([tx.get(ref),
    tx.get(unrevokedDelegations(deps.db, clientId))]);
  const client = clientDoc.data();
  if (isNew ? client !== undefined : client?.active !== true) {
    throw new OAuthError(409, "invalid_request",
      "Choose an active assistant account.");
  }
  // An assistant acts for one person: connect another one for another.
  if (open.docs.some((doc) => doc.data().actorUid !== actorUid)) {
    throw new OAuthError(409, "invalid_request",
      "This assistant acts for someone else.");
  }
  const seen = open.docs.find((doc) => doc.id === grant.replaces)?.data();
  if (grant.replaces === null ? open.docs.length > 0 :
    grant.replaces !== undefined && !seen) throw accessChanged();
  const authUid = client ? String(client.authUid) :
    assistantAuthUid(clientId);
  const roles = await assertAccessParties(deps,
    {ownerUid, actorUid, authUid});
  const scope = accessScope(grant.access, roles);
  if ("problem" in scope) {
    throw new OAuthError(400, "invalid_request", scope.problem);
  }
  const now = deps.now();
  const at = now.toISOString();
  const delegation = approvalDelegation({...scope, delegationId, actorUid,
    clientId, now});
  const issue = await prepareDelegation(tx, deps.db, ownerUid, at,
    delegation);
  return () => {
    if (!client) {
      tx.create(ref, {schemaVersion: 1, classification: "sales_private",
        clientId, authUid, active: true, revision: 1,
        createdAt: at, updatedAt: at, updatedByUid: ownerUid});
    }
    issue();
    createAdminAuditLogInTransaction(tx, deps.db,
      {uid: ownerUid, roles: ["adminOwner"]}, {
        action: grant.auditAction, targetPath: ref.path,
        requestId: grant.requestId,
        before: {accountExisted: client !== undefined, ...(seen ? {
          delegationId: grant.replaces, allowedActions: seen.allowedActions,
          adminPermissions: adminPermissionsOf(seen),
          hostScope: seen.hostScope ?? "named",
          organizers: (seen.organizerIds as string[]).length} : {})},
        after: {delegationId, actorUid,
          allowedActions: scope.allowedActions,
          adminPermissions: scope.adminPermissions,
          hostScope: scope.hostScope, organizers: scope.organizerIds.length,
          expiresAt: delegation.expiresAt, source: "salesAssistant"},
      }, {docId: `assistant_${delegationId}`});
    return {expiresAt: delegation.expiresAt};
  };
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
 * The staff member's answer. Approval binds the connection to one assistant
 * that acts for them. Without a clientId it creates the account; with access
 * it issues the account's delegation, replacing any earlier one, which only
 * the Owner may. The account, its access, the audit entry and the approval
 * commit together. A denial returns access_denied. Either way the request
 * closes.
 */
export async function decideConnectionRequest(deps: ConnectionDecisionDeps,
  caller: StaffCaller, input: ConnectionDecision):
  Promise<{redirectUrl: string}> {
  const {requestId, decision, access} = input;
  const {uid} = caller;
  if (decision === "deny") {
    return decideConnection(deps, SALES_OAUTH_DOOR, uid,
      {requestId, decision});
  }
  if (!input.clientId && !access) {
    throw new OAuthError(400, "invalid_request",
      "Choose what this assistant may do.");
  }
  if (access) {
    // Refused before an account is made for it.
    const scope = accessScope(access, caller.roles);
    if ("problem" in scope) {
      throw new OAuthError(400, "invalid_request", scope.problem);
    }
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
  return decideConnection(deps, SALES_OAUTH_DOOR, uid, {requestId,
    decision, subject: async (tx) => {
      if (access) {
        const issue = await prepareAccess(tx, deps, {ownerUid: uid,
          actorUid: uid, clientId: boundId, isNew: !input.clientId, access,
          delegationId: requestDelegationId(requestId), requestId,
          auditAction: "assistant.connections.approve"});
        // Reads end here.
        issue();
        return {clientId: boundId};
      }
      const [client, open] = await Promise.all([
        tx.get(deps.db.collection("assistantClients").doc(boundId)),
        tx.get(unrevokedDelegations(deps.db, boundId))]);
      const others = open.docs.some((doc) => doc.data().actorUid !== uid);
      if (client.data()?.active !== true || others ||
          (open.empty && !isOwner(caller))) {
        throw new OAuthError(409, "invalid_request",
          "Choose an active assistant account.");
      }
      return {clientId: boundId};
    }});
}

/** Serves the door's metadata and OAuth endpoints. */
export function handleOAuth(req: DoorRequest, res: DoorResponse,
  deps: OAuthDeps): Promise<boolean> {
  return handleDoorOAuth(req, res, deps, SALES_OAUTH_DOOR);
}
