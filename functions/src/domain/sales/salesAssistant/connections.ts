import {createAdminAuditLogInTransaction} from "../../../platform/access/adminAudit";
import {
  ACCESS_MS, accessPermissions, accessScope, adminPermissionsOf,
  changedDelegationId, hostsOf, latestDelegation, namedOrganizers,
  prepareDelegation, renewalDelegationId, unrevokedDelegations,
  type AccessPermission, type AccessRequest,
} from "./access";
import {
  accessChanged, assertAccessParties, CLIENT_LIMIT, isOwner,
  OAUTH_COLLECTIONS, OAuthError, prepareAccess, type ConnectionDecisionDeps,
  type StaffCaller,
} from "./oauth";

// The assistants that hold access to Admin (Settings → Assistants): whom each
// acts for, what it may do and whether an app is connected. The Owner renews,
// changes and revokes; anyone may end what their own assistant can do.

/** An app refreshes hourly, so unused tokens stay far below this. */
const TOKEN_LIMIT = 400;

export interface AssistantConnectionRow {
  clientId: string;
  /** The staff member it acts for; null once nobody's access is left. */
  person: {uid: string; name: string} | null;
  /** What the connected app calls itself; null when no app is connected. */
  appName: string | null;
  connected: boolean;
  /** When the app last fetched a token: within an hour of its last call. */
  lastActiveAt: string | null;
  permissions: AccessPermission[];
  adminPermissions: string[];
  /** Actions outside those permissions, issued through the HTTP API. */
  otherActions: string[];
  /** Newer actions of those permissions, until the Owner approves them. */
  missingActions: string[];
  organizers: "all" | "queue" | "assigned" |
    Array<{organizerId: string; name: string | null}>;
  delegationId: string | null;
  expiresAt: string | null;
  /** True once the 90 days are over. */
  ended: boolean;
}

type Doc = FirebaseFirestore.QueryDocumentSnapshot;

/** The client's tokens that could still be used, or have only expired. */
const openTokens = (db: FirebaseFirestore.Firestore, clientId: string) =>
  db.collection(OAUTH_COLLECTIONS.grants).where("clientId", "==", clientId)
    .where("revoked", "==", false).where("used", "==", false)
    .limit(TOKEN_LIMIT);

const millis = (value: unknown): number =>
  (value as {toMillis?: () => number} | undefined)?.toMillis?.() ?? 0;

const newest = (docs: Doc[]): Doc | undefined => [...docs].sort((a, b) =>
  millis(b.data().createdAt) - millis(a.data().createdAt))[0];

/** The app that is signed in as this assistant, if any. */
export async function connectedApp(db: FirebaseFirestore.Firestore,
  clientId: string, now: Date):
  Promise<{name: string | null; lastActiveAt: string} | null> {
  const token = newest((await openTokens(db, clientId).get()).docs
    .filter((doc) => doc.data().kind !== "code" &&
      millis(doc.data().expiresAt) > now.getTime()))?.data();
  if (!token) return null;
  const app = (await db.collection(OAUTH_COLLECTIONS.clients)
    .doc(String(token.oauthClientId)).get()).data();
  return {name: typeof app?.clientName === "string" ? app.clientName : null,
    lastActiveAt: new Date(millis(token.createdAt)).toISOString()};
}

/**
 * Active assistant accounts, soonest to end first: every one for the Owner,
 * and for other staff the ones that act for them.
 */
export async function listAssistantConnections(deps: ConnectionDecisionDeps,
  caller: StaffCaller): Promise<{assistants: AssistantConnectionRow[]}> {
  const {db} = deps;
  const now = deps.now();
  const clients = (await db.collection("assistantClients")
    .where("active", "==", true).limit(CLIENT_LIMIT).get()).docs;
  const rows = await Promise.all(clients.map(async (client) => {
    // Access that has run out stays on the list until renewed or revoked.
    const last = await latestDelegation(db, client.id);
    const actorUid = last ? String(last.data.actorUid) : null;
    if (!isOwner(caller) && actorUid !== caller.uid) return [];
    const [app, named, person] = await Promise.all([
      connectedApp(db, client.id, now), namedOrganizers(db, last?.data),
      actorUid ? deps.getUser(actorUid).catch(() => null) : null]);
    const hosts = last ? hostsOf(last.data) : "named";
    return [{
      clientId: client.id,
      person: actorUid ? {uid: actorUid, name: person?.displayName ||
        person?.email || actorUid} : null,
      appName: app?.name ?? null,
      connected: app !== null,
      lastActiveAt: app?.lastActiveAt ?? null,
      ...accessPermissions((last?.data.allowedActions as
        string[] | undefined) ?? [], hosts === "queue" ? "named" : hosts),
      adminPermissions: adminPermissionsOf(last?.data),
      organizers: hosts === "named" ? named : hosts,
      delegationId: last?.id ?? null,
      expiresAt: last ? String(last.data.expiresAt) : null,
      ended: !last ||
        !(Date.parse(String(last.data.expiresAt)) > now.getTime()),
    }];
  }));
  return {assistants: rows.flat().sort((a, b) =>
    (a.expiresAt ?? "").localeCompare(b.expiresAt ?? "") ||
    a.clientId.localeCompare(b.clientId))};
}

/**
 * Gives an assistant the access it has for another 90 days from now. Names
 * the delegation the Owner saw, so a renewal never revives access that was
 * revoked or replaced since. Repeating a renewal returns the first one.
 */
export async function renewAssistantConnection(deps: ConnectionDecisionDeps,
  ownerUid: string, input: {clientId: string; delegationId: string}):
  Promise<{expiresAt: string | null}> {
  const {db} = deps;
  const clientRef = db.collection("assistantClients").doc(input.clientId);
  const delegations = db.collection("assistantDelegations");
  const delegationId = renewalDelegationId(input.delegationId);
  return db.runTransaction(async (tx) => {
    const [clientDoc, seenDoc, renewedDoc] = await Promise.all([
      tx.get(clientRef), tx.get(delegations.doc(input.delegationId)),
      tx.get(delegations.doc(delegationId))]);
    const client = clientDoc.data();
    const seen = seenDoc.data();
    const renewed = renewedDoc.data();
    if (client?.active !== true || seen?.clientId !== input.clientId) {
      throw accessChanged();
    }
    if (renewed && renewed.revoked !== true) {
      return {expiresAt: String(renewed.expiresAt)};
    }
    if (renewed || seen.revoked === true) throw accessChanged();
    // Renewed for the person it acts for, whoever renews it.
    const actorUid = String(seen.actorUid);
    await assertAccessParties(deps, {ownerUid, actorUid,
      authUid: String(client.authUid)});
    const adminPermissions = adminPermissionsOf(seen);
    const now = deps.now();
    const at = now.toISOString();
    const expiresAt = new Date(now.getTime() + ACCESS_MS).toISOString();
    const issue = await prepareDelegation(tx, db, ownerUid, at, {
      delegationId, actorUid, clientId: input.clientId,
      allowedActions: seen.allowedActions, organizerIds: seen.organizerIds,
      ...(adminPermissions.length ? {adminPermissions} : {}),
      ...(seen.hostScope ? {hostScope: seen.hostScope} : {}),
      fieldIds: seen.fieldIds,
      maxRequestsPerMinute: seen.maxRequestsPerMinute,
      maxRequestsPerDay: seen.maxRequestsPerDay, expiresAt});
    // Reads end here.
    issue();
    createAdminAuditLogInTransaction(tx, db,
      {uid: ownerUid, roles: ["adminOwner"]}, {
        action: "assistant.connections.renew", targetPath: clientRef.path,
        requestId: delegationId,
        before: {delegationId: input.delegationId, expiresAt: seen.expiresAt},
        after: {delegationId, expiresAt, source: "salesAssistant"},
      }, {docId: `assistant_${delegationId}`});
    return {expiresAt};
  });
}

/**
 * Replaces what the Owner's own assistant may do with their new ticks, for
 * 90 days, while its app stays connected. Names the access they saw, so a
 * stale page never overwrites a newer decision. Repeating a change returns
 * it.
 */
export async function changeAssistantAccess(deps: ConnectionDecisionDeps,
  owner: StaffCaller, input: {clientId: string; delegationId: string | null;
    access: AccessRequest}): Promise<{expiresAt: string | null}> {
  const scope = accessScope(input.access, owner.roles);
  if ("problem" in scope) {
    throw new OAuthError(400, "invalid_request", scope.problem);
  }
  const {clientId, access} = input;
  const delegationId = changedDelegationId(
    input.delegationId ?? clientId, scope);
  return deps.db.runTransaction(async (tx) => {
    const [client, done] = await Promise.all([
      tx.get(deps.db.collection("assistantClients").doc(clientId)),
      tx.get(deps.db.collection("assistantDelegations").doc(delegationId))]);
    if (client.data()?.active !== true) throw accessChanged();
    if (done.exists) {
      if (done.data()?.revoked === true) throw accessChanged();
      return {expiresAt: String(done.data()?.expiresAt)};
    }
    const issue = await prepareAccess(tx, deps, {ownerUid: owner.uid,
      actorUid: owner.uid, clientId, isNew: false, access,
      replaces: input.delegationId, delegationId, requestId: delegationId,
      auditAction: "assistant.connections.changeAccess"});
    // Reads end here.
    return issue();
  });
}

/**
 * Ends an assistant's access at once: its account, its delegations and its
 * tokens. Connecting the app again creates a new account. Repeating a
 * revocation changes nothing.
 */
export async function revokeAssistantConnection(deps: ConnectionDecisionDeps,
  caller: StaffCaller, input: {clientId: string}):
  Promise<{expiresAt: string | null}> {
  const {db} = deps;
  const clientRef = db.collection("assistantClients").doc(input.clientId);
  return db.runTransaction(async (tx) => {
    const client = (await tx.get(clientRef)).data();
    if (!client) {
      throw new OAuthError(404, "not_found", "Assistant not found.");
    }
    if (client.active !== true) return {expiresAt: null};
    const [delegations, tokens] = await Promise.all([
      tx.get(unrevokedDelegations(db, input.clientId)),
      tx.get(openTokens(db, input.clientId))]);
    if (!isOwner(caller) && (delegations.empty || delegations.docs.some(
      (doc) => doc.data().actorUid !== caller.uid))) {
      throw new OAuthError(404, "not_found", "Assistant not found.");
    }
    const at = deps.now().toISOString();
    const revision = Number(client.revision ?? 1) + 1;
    // An inactive account refuses every call, whatever token it comes with.
    tx.update(clientRef, {active: false, revision, updatedAt: at,
      updatedByUid: caller.uid});
    for (const doc of delegations.docs) {
      tx.update(doc.ref, {revoked: true, revokedAt: at,
        revokedByUid: caller.uid,
        revision: Number(doc.data().revision ?? 1) + 1});
    }
    for (const doc of tokens.docs) tx.update(doc.ref, {revoked: true});
    createAdminAuditLogInTransaction(tx, db,
      {uid: caller.uid, roles: [...caller.roles]}, {
        action: "assistant.connections.revoke", targetPath: clientRef.path,
        requestId: `${input.clientId}_${revision}`,
        before: {active: true, delegations: delegations.docs.length},
        after: {active: false, tokensRevoked: tokens.docs.length,
          source: "salesAssistant"},
      }, {docId: `assistant_revoke_${input.clientId}_${revision}`});
    return {expiresAt: null};
  });
}
