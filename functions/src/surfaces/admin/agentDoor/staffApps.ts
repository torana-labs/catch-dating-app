import {Timestamp} from "firebase-admin/firestore";
import {createAdminAuditLogInTransaction} from "../../../platform/access/adminAudit";
import {OAuthError, type OAuthDeps} from "../../../platform/agentAccess/oauth";
import type {AdminListAgentAppsCallableResponse} from
  "../../../platform/generated/adminListAgentAppsCallableResponse";
import type {AdminSetAgentAppBlockCallableResponse} from
  "../../../platform/generated/adminSetAgentAppBlockCallableResponse";
import {
  AGENT_APP_BLOCKS, AGENT_DOOR_COLLECTIONS, agentAppKeys, appName, blockRef,
} from "../../../platform/agentAccess/appBlocks";

// The Admin Owner's view of the apps organizers connected (Settings →
// Assistants): how many use each one, and stopping one for everybody. It
// shows counts only, never which organizers or what an agent did.

const CONNECTION_LIMIT = 2000;
const NAMES_SHOWN = 3;

type AgentAppList = AdminListAgentAppsCallableResponse;
type AgentAppRow = AgentAppList["apps"][number];
type AgentAppBlock = NonNullable<AgentAppRow["block"]>;

const isoAt = (value: unknown) => (value as Timestamp).toDate().toISOString();
const blockOf = (data: FirebaseFirestore.DocumentData | undefined):
  AgentAppBlock | null => data ? {reason: String(data.reason),
  blockedAt: isoAt(data.blockedAt)} : null;

/** Every connected app, blocked ones first, then the most used. */
export async function listAgentApps(deps: OAuthDeps):
  Promise<AgentAppList> {
  const {db} = deps;
  const collections = AGENT_DOOR_COLLECTIONS;
  // One refresh token that still works is one connection (connections.ts).
  const [tokens, blocks] = await Promise.all([
    db.collection(collections.grants).where("kind", "==", "refresh")
      .where("revoked", "==", false).where("used", "==", false)
      .limit(CONNECTION_LIMIT).get(),
    db.collection(AGENT_APP_BLOCKS).limit(CONNECTION_LIMIT).get(),
  ]);
  const live = tokens.docs.map((doc) => doc.data()).filter((grant) =>
    (grant.expiresAt as Timestamp).toMillis() > deps.now().getTime());
  const clientIds = [...new Set(live.map((grant) =>
    String(grant.oauthClientId)))];
  const clients = new Map((clientIds.length ? await db.getAll(...clientIds
    .map((id) => db.collection(collections.clients).doc(id))) : [])
    .map((doc) => [doc.id, doc.data()]));
  const blocked = new Map(blocks.docs.map((doc) =>
    [String(doc.data().appKey), blockOf(doc.data())]));
  const apps = new Map<string, {names: Set<string>; organizers: Set<string>;
    connections: number; lastActiveAt: string | null}>();
  const row = (appKey: string) => {
    const found = apps.get(appKey) ?? {names: new Set<string>(),
      organizers: new Set<string>(), connections: 0, lastActiveAt: null};
    apps.set(appKey, found);
    return found;
  };
  for (const grant of live) {
    const client = clients.get(String(grant.oauthClientId));
    if (!client) continue;
    const keys = agentAppKeys(client);
    // Under the address that is blocked, if one is.
    const app = row(keys.find((key) => blocked.has(key)) ?? keys[0]);
    const activeAt = isoAt(grant.createdAt);
    app.names.add(appName(client));
    app.organizers.add(String(grant.organizerId));
    app.connections++;
    if (!app.lastActiveAt || activeAt > app.lastActiveAt) {
      app.lastActiveAt = activeAt;
    }
  }
  for (const appKey of blocked.keys()) row(appKey);
  return {truncated: tokens.docs.length === CONNECTION_LIMIT,
    apps: [...apps].map(([appKey, app]) => ({appKey,
      names: [...app.names].sort().slice(0, NAMES_SHOWN),
      connections: app.connections, organizers: app.organizers.size,
      lastActiveAt: app.lastActiveAt, block: blocked.get(appKey) ?? null}))
      .sort((a, b) => Number(b.block !== null) - Number(a.block !== null) ||
        b.connections - a.connections || a.appKey.localeCompare(b.appKey))};
}

/**
 * Stops one app for every organizer from its next call, or lets it work
 * again. Connections aren't revoked, so unblocking a block made by mistake
 * restores the ones that haven't expired. Repeating either changes nothing.
 */
export async function setAgentAppBlock(deps: OAuthDeps, ownerUid: string,
  input: {appKey: string; blocked: boolean; reason?: string}):
  Promise<AdminSetAgentAppBlockCallableResponse> {
  const reason = input.reason?.trim() ?? "";
  if (input.blocked && !reason) {
    throw new OAuthError(400, "invalid_request", "Say why you're blocking it.");
  }
  const ref = blockRef(deps.db, input.appKey);
  return deps.db.runTransaction(async (tx) => {
    const before = (await tx.get(ref)).data();
    if (input.blocked === (before !== undefined)) {
      return {block: blockOf(before)};
    }
    const at = Timestamp.fromDate(deps.now());
    const after = input.blocked ? {schemaVersion: 1,
      classification: "organizer_private", blockId: ref.id,
      appKey: input.appKey, reason, blockedBy: ownerUid, blockedAt: at} : null;
    if (after) tx.create(ref, after);
    else tx.delete(ref);
    createAdminAuditLogInTransaction(tx, deps.db,
      {uid: ownerUid, roles: ["adminOwner"]}, {
        action: after ? "agentApps.block" : "agentApps.unblock",
        targetPath: ref.path,
        before: before ? {appKey: input.appKey, reason: before.reason} : {},
        after: after ? {appKey: input.appKey, reason} : {},
        ...(reason ? {note: reason} : {})});
    return {block: blockOf(after ?? undefined)};
  });
}
