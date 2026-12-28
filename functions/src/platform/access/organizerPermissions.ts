import type {OrganizerDocument} from "../generated/firestoreAdminTypes";
import {
  AGENT_SCOPE_NEEDS, BEFORE_PERMISSIONS, ORGANIZER_PERMISSIONS,
  PERMISSION_BRINGS, type OrganizerPermission,
} from "../generated/organizerPermissionMap";
import {asAgentOf, isAgentOf} from "./agentActor";
import {organizerManagerUserIds, organizerOwnerUserId} from "./organizerHosts";

/**
 * What an organizer's owner can let each host do. The owner holds every one;
 * a host holds the ones named for them in the organizer's hostPermissions,
 * and none by default. contracts/shared/organizer_permissions.schema.json is
 * where the permissions and what agents may do with them are written down.
 */
export const organizerPermissions = ORGANIZER_PERMISSIONS;
export type {OrganizerPermission};

/**
 * What one action needs: a permission, any one of several, a place on the team
 * ("member") or owning the organizer ("owner"). Every check names one, so no
 * action is open to every host by accident.
 */
export type OrganizerNeed =
  OrganizerPermission | readonly OrganizerPermission[] |
  "member" | "owner";

/** Host uid to what that host can do. */
export type OrganizerHostPermissions =
  Record<string, readonly OrganizerPermission[]>;

type PermissionedOrganizer = OrganizerDocument & {
  hostPermissions?: Record<string, readonly string[]> | null;
  /** The most a host's agents may do; a host without an entry has no limit. */
  hostAgentPermissions?: Record<string, readonly string[]> | null;
};

const known = new Set<string>(organizerPermissions);

/**
 * A stored or requested list in the canonical order, without repeats or
 * unknown names. Contact details and messages mean nothing without the guest
 * they belong to, so either one brings "guests".
 */
export function normalizeOrganizerPermissions(
  permissions: readonly string[]
): OrganizerPermission[] {
  const held = new Set(permissions.filter((item) => known.has(item)));
  for (const [item, brought] of Object.entries(PERMISSION_BRINGS)) {
    if (held.has(item)) brought.forEach((name) => held.add(name));
  }
  return organizerPermissions.filter((item) => held.has(item));
}

/** Everything one account can do for an organizer; empty off the team. */
export function organizerPermissionsOf(
  organizer: OrganizerDocument,
  uid: string
): OrganizerPermission[] {
  if (!uid) return [];
  if (organizerOwnerUserId(organizer) === uid) return [...organizerPermissions];
  if (!organizerManagerUserIds(organizer).includes(uid)) return [];
  const stored = (organizer as PermissionedOrganizer).hostPermissions;
  if (!stored) return [...BEFORE_PERMISSIONS];
  return normalizeOrganizerPermissions(
    Object.hasOwn(stored, uid) ? stored[uid] : []);
}

/**
 * Everything an account's agents can do: what the account can, and for a
 * host whose agents the owner has limited, only what is also on that list.
 * The limit belongs to the host, so connecting an agent again never lifts it.
 */
export function agentPermissionsOf(
  organizer: OrganizerDocument,
  uid: string
): OrganizerPermission[] {
  const held = organizerPermissionsOf(organizer, uid);
  const limits = (organizer as PermissionedOrganizer).hostAgentPermissions;
  if (!limits || !Object.hasOwn(limits, uid) ||
      organizerOwnerUserId(organizer) === uid) return held;
  const most = normalizeOrganizerPermissions(limits[uid]);
  return held.filter((item) => most.includes(item));
}

/**
 * Whether an account on the team can do what an action needs. Inside an
 * agent's call (asAgentOf) it answers for the member's agent.
 */
export function organizerCan(
  organizer: OrganizerDocument,
  uid: string,
  need: OrganizerNeed
): boolean {
  if (need === "member") {
    return !!uid && organizerManagerUserIds(organizer).includes(uid);
  }
  if (need === "owner") {
    return !!uid && organizerOwnerUserId(organizer) === uid;
  }
  const held = isAgentOf(uid) ? agentPermissionsOf(organizer, uid) :
    organizerPermissionsOf(organizer, uid);
  return typeof need === "string" ?
    held.includes(need as OrganizerPermission) :
    need.some((item) => held.includes(item));
}

/**
 * The whole map after a team change: one entry for each host still on the
 * team, never the owner, who needs none. Hosts from before permissions keep
 * what they had.
 */
export function nextHostPermissions(
  before: OrganizerDocument,
  after: OrganizerDocument,
  changes: Record<string, readonly string[]> = {}
): OrganizerHostPermissions {
  const owner = organizerOwnerUserId(after);
  return Object.fromEntries(organizerManagerUserIds(after)
    .filter((uid) => uid !== owner)
    .map((uid) => [uid, normalizeOrganizerPermissions(
      Object.hasOwn(changes, uid) ? changes[uid] :
        organizerPermissionsOf(before, uid))]));
}

/**
 * The agent limits after a team change: a host off the team, and the owner,
 * have none. A change of null lifts a host's limit.
 */
export function nextHostAgentPermissions(
  before: OrganizerDocument,
  after: OrganizerDocument,
  changes: Record<string, readonly string[] | null> = {}
): OrganizerHostPermissions {
  const owner = organizerOwnerUserId(after);
  const limits: Record<string, readonly string[] | null> = {
    ...(before as PermissionedOrganizer).hostAgentPermissions, ...changes};
  return Object.fromEntries(organizerManagerUserIds(after)
    .filter((uid) => uid !== owner && Object.hasOwn(limits, uid))
    .flatMap((uid) => {
      const limit = limits[uid];
      return limit ? [[uid, normalizeOrganizerPermissions(limit)]] : [];
    }));
}

/**
 * Whether a member may let an agent use a scope. An agent never does more
 * than the member it works for can do now, or than the owner lets that
 * member's agents do, so this decides both what the consent page offers and
 * every call the agent makes.
 */
export function agentScopeAllowed(organizer: OrganizerDocument, uid: string,
  scope: string): boolean {
  return Object.hasOwn(AGENT_SCOPE_NEEDS, scope) &&
    asAgentOf(uid, () =>
      organizerCan(organizer, uid, AGENT_SCOPE_NEEDS[scope]));
}
