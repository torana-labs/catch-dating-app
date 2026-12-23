import {adminRolesFromToken, type AdminRoleClaim} from
  "../../platform/adminAuth";
import {liveDelegation} from "../../salesAssistant/access";
import {ADMIN_AGENT_TOOLS, type AdminAgentTool} from
  "../../shared/generated/adminActionCatalog";

// Whose authority an agent has. It acts as one staff member, and holds less
// than they do: a tool needs a permission the Owner approved for this agent
// and a role the person has at that moment (README.md, Who an agent acts as).

export interface StaffAccount {
  disabled: boolean;
  customClaims?: Record<string, unknown>;
  tokensValidAfterTime?: string;
}

export type GetStaffAccount = (uid: string) => Promise<StaffAccount>;

/** A person as an Admin callable sees them. */
export interface StaffPerson {
  uid: string;
  roles: AdminRoleClaim[];
  /** When they last proved who they are, in seconds. */
  authTime: number;
}

export interface StaffAgent {
  clientId: string;
  person: StaffPerson;
  permissions: ReadonlySet<string>;
}

/**
 * The staff member an assistant account acts as now, with the Admin
 * permissions it holds. Null once the access ended, the person's account is
 * disabled or their sign-ins were revoked after the access was given.
 */
export async function staffAgent(deps: {db: FirebaseFirestore.Firestore;
  now(): Date; getUser: GetStaffAccount}, clientId: string):
  Promise<StaffAgent | null> {
  const [client, live] = await Promise.all([
    deps.db.collection("assistantClients").doc(clientId).get(),
    liveDelegation(deps.db, clientId, deps.now())]);
  if (client.data()?.active !== true || !live) return null;
  const uid = String(live.data.actorUid);
  const account = await deps.getUser(uid);
  const issuedAt = Date.parse(String(live.data.issuedAt));
  const validAfter = account.tokensValidAfterTime ?
    Date.parse(account.tokensValidAfterTime) : 0;
  if (account.disabled || !(issuedAt >= validAfter)) return null;
  const held = live.data.adminPermissions;
  return {clientId, person: {uid,
    roles: adminRolesFromToken(account.customClaims),
    authTime: Math.floor(issuedAt / 1000)},
  permissions: new Set(Array.isArray(held) ? held as string[] : [])};
}

export const TOOLS_BY_ID: ReadonlyMap<string, AdminAgentTool> =
  new Map(ADMIN_AGENT_TOOLS.map((tool) => [tool.id, tool]));

const mayUse = (roles: readonly string[], tool: AdminAgentTool) =>
  tool.roles.some((role) => roles.includes(role));

/** The Admin tools this agent has right now. */
export function toolsOf(agent: StaffAgent): AdminAgentTool[] {
  return ADMIN_AGENT_TOOLS.filter((tool) =>
    agent.permissions.has(tool.permission) &&
    mayUse(agent.person.roles, tool));
}

/** The permissions someone with these roles could give an agent. */
export function permissionsFor(roles: readonly string[]): Set<string> {
  return new Set(ADMIN_AGENT_TOOLS.filter((tool) => mayUse(roles, tool))
    .map((tool) => tool.permission));
}
