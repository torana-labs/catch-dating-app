import {
  clientBlocked, OAuthError, revokeFamily, updateFamily, type OAuthDeps,
} from "../../../../platform/agentAccess/oauth";
import {AGENT_SCOPES, type AgentScope} from
  "../../../../platform/generated/agentCommandTools";
import type {OrganizerDocument} from
  "../../../../platform/generated/firestoreAdminTypes";
import {
  isOrganizerManager, isOrganizerOwner, organizerHostProfiles,
} from "../../../../platform/access/organizerHosts";
import {agentScopeAllowed} from
  "../../../../platform/access/organizerPermissions";
import {AGENT_OAUTH_DOOR, agentSubject, grantableScope} from "./door";
import {readRecordIfAny, readRecords} from
  "../../../../platform/records/checkedReads";
import {validateOrganizerDocument} from
  "../../../../platform/generated/validators/organizerDocument";

// A team member's side of the agents already connected (Connected agents in
// the Host app and on the website). Everyone sees the ones they connected;
// the organizer's owner sees and may disconnect the whole team's. Only the
// member who connected one may change what it can do: it acts as them.

const ORGANIZER_LIMIT = 50;
const AGENT_LIMIT = 200;

export interface ManagedOrganizer {
  organizerId: string;
  name: string;
  role: "owner" | "host";
  /** The scopes this member can let an agent use here. */
  allowed: string[];
}

export interface ConnectedAgent {
  connectionId: string;
  agentName: string;
  memberName: string | null;
  /** Who connected it, for the owner's limit on that host's agents. */
  memberUid: string;
  mine: boolean;
  scopes: AgentScope[];
  /** Staff blocked its app for every organizer (agentAppBlocks). */
  blocked: boolean;
  connectedAt: string;
  lastActiveAt: string;
}

const millis = (value: unknown): number =>
  (value as {toMillis?: () => number} | undefined)?.toMillis?.() ?? 0;
const isoAt = (value: unknown): string =>
  new Date(millis(value)).toISOString();

const roleOf = (organizer: OrganizerDocument, uid: string) =>
  isOrganizerOwner(organizer, uid) ? "owner" as const : "host" as const;

const allowedFor = (organizer: OrganizerDocument, uid: string) =>
  AGENT_SCOPES.map((scope) => scope.id).filter((scope) =>
    agentScopeAllowed(organizer, uid, scope));

/**
 * The organizers a member manages, by name, from the same three fields that
 * give them authority (organizerManagerUserIds). Archived ones are left out.
 */
async function managed(db: FirebaseFirestore.Firestore, uid: string) {
  const organizers = db.collection("organizers");
  const found = await Promise.all([
    organizers.where("hostUserIds", "array-contains", uid),
    organizers.where("ownerUserId", "==", uid),
    organizers.where("hostUserId", "==", uid),
  ].map((query) => query.limit(ORGANIZER_LIMIT).get()));
  const byId = new Map(readRecords(found.flatMap((page) => page.docs),
    validateOrganizerDocument)
    .map(({snap: doc, data: record}) => [doc.id, record]));
  return [...byId].filter(([, organizer]) =>
    isOrganizerManager(organizer, uid) && organizer.archived !== true &&
    organizer.status !== "archived")
    .map(([organizerId, organizer]) => ({organizerId, organizer,
      name: String(organizer.name ?? "").slice(0, 200)}))
    .sort((a, b) => a.name.localeCompare(b.name) ||
      a.organizerId.localeCompare(b.organizerId))
    .slice(0, ORGANIZER_LIMIT);
}

/** The organizers a member may connect an agent to. */
export async function managedOrganizers(db: FirebaseFirestore.Firestore,
  uid: string): Promise<ManagedOrganizer[]> {
  return (await managed(db, uid)).map(({organizerId, name, organizer}) =>
    ({organizerId, name, role: roleOf(organizer, uid),
      allowed: allowedFor(organizer, uid)}));
}

function scopesIn(scope: string): AgentScope[] {
  const held = new Set(scope.split(" "));
  return AGENT_SCOPES.filter((item) => held.has(item.id))
    .map((item) => ({...item}));
}

async function agentsOf(deps: OAuthDeps, uid: string, organizerId: string,
  organizer: OrganizerDocument): Promise<ConnectedAgent[]> {
  const {collections} = AGENT_OAUTH_DOOR;
  // A connection holds exactly one refresh token that still works, so one
  // row is one connection. It was issued when the agent last asked for a
  // token, which is within an hour before its last call.
  let tokens = deps.db.collection(collections.grants)
    .where("organizerId", "==", organizerId).where("kind", "==", "refresh")
    .where("revoked", "==", false).where("used", "==", false);
  if (!isOrganizerOwner(organizer, uid)) {
    tokens = tokens.where("memberUid", "==", uid);
  }
  const live = (await tokens.limit(AGENT_LIMIT).get()).docs
    .map((doc) => doc.data())
    .filter((grant) => millis(grant.expiresAt) > deps.now().getTime());
  const clientIds = [...new Set(live.map((grant) =>
    String(grant.oauthClientId)))];
  const clients = new Map(await Promise.all(clientIds.map(async (id) => {
    const [client, blocked] = await Promise.all([
      deps.db.collection(collections.clients).doc(id).get(),
      clientBlocked(deps, AGENT_OAUTH_DOOR, id)]);
    return [id, {name: String(client.data()?.clientName ?? "") ||
      "Unnamed agent", blocked}] as const;
  })));
  const members = new Map(organizerHostProfiles(organizer)
    .map((profile) => [profile.uid, profile.displayName]));
  return live.map((grant) => {
    const client = clients.get(String(grant.oauthClientId));
    return {
      connectionId: String(grant.familyId),
      agentName: client?.name ?? "Unnamed agent",
      memberName: members.get(grant.memberUid) || null,
      memberUid: String(grant.memberUid),
      mine: grant.memberUid === uid,
      // What it can do now, without what its member or the owner turned off.
      scopes: scopesIn(agentSubject(grant)?.scope ?? "").filter((scope) =>
        agentScopeAllowed(organizer, String(grant.memberUid), scope.id)),
      blocked: client?.blocked ?? true,
      connectedAt: isoAt(grant.connectedAt),
      lastActiveAt: isoAt(grant.createdAt),
    };
  }).sort((a, b) => b.connectedAt.localeCompare(a.connectedAt) ||
    a.connectionId.localeCompare(b.connectionId));
}

/** The connected agents of every organizer a member manages, or of one. */
export async function listAgentConnections(deps: OAuthDeps, uid: string,
  organizerId?: string): Promise<{scopes: AgentScope[]; organizers:
    Array<ManagedOrganizer & {agents: ConnectedAgent[]}>}> {
  const mine = (await managed(deps.db, uid)).filter((item) =>
    organizerId === undefined || item.organizerId === organizerId);
  if (organizerId !== undefined && !mine.length) {
    throw new OAuthError(403, "access_denied",
      "Only organizer owners and managers can see its agents.");
  }
  return {scopes: AGENT_SCOPES.map((scope) => ({...scope})),
    organizers: await Promise.all(mine.map(async (item) => ({
      organizerId: item.organizerId, name: item.name,
      role: roleOf(item.organizer, uid),
      allowed: allowedFor(item.organizer, uid),
      agents: await agentsOf(deps, uid, item.organizerId, item.organizer),
    })))};
}

const unreachable = () => new OAuthError(404, "not_found",
  "This agent isn't connected, or you can't manage it.");

/**
 * A connection this person may look into or end: the member who connected it
 * or the organizer's owner may. Anyone else gets the same answer as for one
 * that doesn't exist, so nobody can probe for them.
 */
export async function reachableConnection(deps: OAuthDeps, uid: string,
  input: {organizerId: string; connectionId: string}): Promise<void> {
  const [organizerDoc, tokens] = await Promise.all([
    deps.db.collection("organizers").doc(input.organizerId).get(),
    deps.db.collection(AGENT_OAUTH_DOOR.collections.grants)
      .where("familyId", "==", input.connectionId).limit(1).get(),
  ]);
  const organizer = readRecordIfAny(organizerDoc,
    validateOrganizerDocument);
  const grant = tokens.docs[0]?.data();
  if (!organizer || !isOrganizerManager(organizer, uid) || !grant ||
      grant.organizerId !== input.organizerId ||
      (grant.memberUid !== uid && !isOrganizerOwner(organizer, uid))) {
    throw unreachable();
  }
}

/**
 * Replaces what one agent may do, from its next call. Only the member who
 * connected it may, since it acts as them. It keeps its connection, so the
 * agent doesn't sign in again; its app may list its tools again only when it
 * next starts.
 */
export async function updateAgentConnection(deps: OAuthDeps, uid: string,
  input: {organizerId: string; connectionId: string; scopes: string[]}):
  Promise<{scopes: AgentScope[]}> {
  const ticked = new Set(input.scopes);
  if (!ticked.size || [...ticked].some((scope) =>
    !AGENT_OAUTH_DOOR.scopes.includes(scope))) {
    throw new OAuthError(400, "invalid_scope",
      "Tick at least one thing this agent may do.");
  }
  let scope = "";
  const changed = await updateFamily(deps, AGENT_OAUTH_DOOR,
    input.connectionId, async (tx, fields) => {
      const subject = agentSubject(fields);
      const organizer = readRecordIfAny((await tx.get(deps.db.collection("organizers")
        .doc(input.organizerId))),
      validateOrganizerDocument);
      if (!organizer || !isOrganizerManager(organizer, uid) ||
          subject?.organizerId !== input.organizerId ||
          subject.memberUid !== uid) throw unreachable();
      scope = grantableScope(ticked, organizer, uid);
      return {scope};
    });
  if (!changed) throw unreachable();
  return {scopes: scopesIn(scope)};
}

/**
 * Ends one connection: its tokens stop working on the agent's next call, and
 * nothing it asked for can be approved any more. Repeating it is harmless.
 */
export async function disconnectAgent(deps: OAuthDeps, uid: string,
  input: {organizerId: string; connectionId: string}):
  Promise<{disconnected: true}> {
  await reachableConnection(deps, uid, input);
  await revokeFamily(deps, AGENT_OAUTH_DOOR, input.connectionId);
  return {disconnected: true};
}
