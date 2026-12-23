import {
  OAuthError, revokeFamily, type OAuthDeps,
} from "../../platform/agentAccess/oauth";
import {AGENT_SCOPES, type AgentScope} from
  "../../shared/generated/agentCommandTools";
import type {OrganizerDocument} from
  "../../shared/generated/firestoreAdminTypes";
import {
  isOrganizerManager, isOrganizerOwner, organizerHostProfiles,
} from "../../shared/organizerHosts";
import {AGENT_OAUTH_DOOR, agentSubject} from "./door";

// A team member's side of the agents already connected (Connected agents in
// the Host app and on the website). Everyone sees the ones they connected;
// the organizer's owner sees and may disconnect the whole team's.

const ORGANIZER_LIMIT = 50;
const AGENT_LIMIT = 200;

export interface ManagedOrganizer {
  organizerId: string;
  name: string;
  role: "owner" | "host";
}

export interface ConnectedAgent {
  connectionId: string;
  agentName: string;
  memberName: string | null;
  mine: boolean;
  scopes: AgentScope[];
  connectedAt: string;
  lastActiveAt: string;
}

const millis = (value: unknown): number =>
  (value as {toMillis?: () => number} | undefined)?.toMillis?.() ?? 0;
const isoAt = (value: unknown): string =>
  new Date(millis(value)).toISOString();

const roleOf = (organizer: OrganizerDocument, uid: string) =>
  isOrganizerOwner(organizer, uid) ? "owner" as const : "host" as const;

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
  const byId = new Map(found.flatMap((page) => page.docs)
    .map((doc) => [doc.id, doc.data() as OrganizerDocument]));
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
    ({organizerId, name, role: roleOf(organizer, uid)}));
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
  const names = new Map(await Promise.all(clientIds.map(async (id) => {
    const client = (await deps.db.collection(collections.clients).doc(id)
      .get()).data();
    return [id, String(client?.clientName ?? "") || "Unnamed agent"] as const;
  })));
  const members = new Map(organizerHostProfiles(organizer)
    .map((profile) => [profile.uid, profile.displayName]));
  return live.map((grant) => {
    const held = new Set((agentSubject(grant)?.scope ?? "").split(" "));
    return {
      connectionId: String(grant.familyId),
      agentName: names.get(String(grant.oauthClientId)) as string,
      memberName: members.get(grant.memberUid) || null,
      mine: grant.memberUid === uid,
      scopes: AGENT_SCOPES.filter((scope) => held.has(scope.id))
        .map((scope) => ({...scope})),
      connectedAt: isoAt(grant.connectedAt),
      lastActiveAt: isoAt(grant.createdAt),
    };
  }).sort((a, b) => b.connectedAt.localeCompare(a.connectedAt) ||
    a.connectionId.localeCompare(b.connectionId));
}

/** The connected agents of every organizer a member manages, or of one. */
export async function listAgentConnections(deps: OAuthDeps, uid: string,
  organizerId?: string): Promise<{organizers:
    Array<ManagedOrganizer & {agents: ConnectedAgent[]}>}> {
  const mine = (await managed(deps.db, uid)).filter((item) =>
    organizerId === undefined || item.organizerId === organizerId);
  if (organizerId !== undefined && !mine.length) {
    throw new OAuthError(403, "access_denied",
      "Only organizer owners and managers can see its agents.");
  }
  return {organizers: await Promise.all(mine.map(async (item) => ({
    organizerId: item.organizerId, name: item.name,
    role: roleOf(item.organizer, uid),
    agents: await agentsOf(deps, uid, item.organizerId, item.organizer),
  })))};
}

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
  const organizer = organizerDoc.data() as OrganizerDocument | undefined;
  const grant = tokens.docs[0]?.data();
  if (!organizer || !isOrganizerManager(organizer, uid) || !grant ||
      grant.organizerId !== input.organizerId ||
      (grant.memberUid !== uid && !isOrganizerOwner(organizer, uid))) {
    throw new OAuthError(404, "not_found",
      "This agent isn't connected, or you can't manage it.");
  }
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
