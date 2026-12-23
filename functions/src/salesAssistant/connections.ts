import {createAdminAuditLogInTransaction} from "../platform/adminAudit";
import {
  ACCESS_MS, accessPermissions, accessScope, approvalDelegation,
  changedDelegationId, liveDelegation, namedOrganizers, prepareDelegation,
  renewalDelegationId, unrevokedDelegations, type AccessPermission,
  type AccessRequest,
} from "./access";
import {
  assertAccessParties, OAUTH_COLLECTIONS, OAuthError,
  type ConnectionDecisionDeps, type OAuthDeps,
} from "./oauth";

// The assistants that hold access to Sales (Settings → Assistants): what each
// may do, whether an app is connected, and the Owner's renew and revoke.

const CLIENT_LIMIT = 50;
/** An app refreshes hourly, so unused tokens stay far below this. */
const TOKEN_LIMIT = 400;

export interface AssistantConnectionRow {
  clientId: string;
  /** What the connected app calls itself; null when no app is connected. */
  appName: string | null;
  connected: boolean;
  /** When the app last fetched a token: within an hour of its last call. */
  lastActiveAt: string | null;
  permissions: AccessPermission[];
  /** Actions outside those permissions, issued through the HTTP API. */
  otherActions: string[];
  /** Newer actions of those permissions, until the Owner approves them. */
  missingActions: string[];
  organizers: "all" | "queue" |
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

/** Every active assistant account, soonest to end first. */
export async function listAssistantConnections(deps: OAuthDeps):
  Promise<{assistants: AssistantConnectionRow[]}> {
  const {db} = deps;
  const now = deps.now();
  const clients = (await db.collection("assistantClients")
    .where("active", "==", true).limit(CLIENT_LIMIT).get()).docs;
  const rows = await Promise.all(clients.map(async (client) => {
    const [live, delegations, tokens] = await Promise.all([
      liveDelegation(db, client.id, now),
      unrevokedDelegations(db, client.id).get(),
      openTokens(db, client.id).get(),
    ]);
    // Access that has run out stays on the list until renewed or revoked.
    const last = live ?? delegations.docs
      .map((doc) => ({id: doc.id, data: doc.data()}))
      .sort((a, b) => Date.parse(String(b.data.expiresAt)) -
        Date.parse(String(a.data.expiresAt)))[0] ?? null;
    const usable = tokens.docs.filter((doc) =>
      doc.data().kind !== "code" &&
      millis(doc.data().expiresAt) > now.getTime());
    const token = newest(usable)?.data();
    const app = token ? (await db.collection(OAUTH_COLLECTIONS.clients)
      .doc(String(token.oauthClientId)).get()).data() : undefined;
    const organizers = await namedOrganizers(db, last?.data);
    return {
      clientId: client.id,
      appName: typeof app?.clientName === "string" ? app.clientName : null,
      connected: token !== undefined,
      lastActiveAt: token ?
        new Date(millis(token.createdAt)).toISOString() : null,
      ...accessPermissions((last?.data.allowedActions as
        string[] | undefined) ?? [],
      last?.data.hostScope === "all" ? "all" : "named"),
      organizers: last?.data.hostScope === "all" ? "all" as const :
        last && !organizers.length ? "queue" as const : organizers,
      delegationId: last?.id ?? null,
      expiresAt: last ? String(last.data.expiresAt) : null,
      ended: !live,
    };
  }));
  return {assistants: rows.sort((a, b) =>
    (a.expiresAt ?? "").localeCompare(b.expiresAt ?? "") ||
    a.clientId.localeCompare(b.clientId))};
}

const changed = () => new OAuthError(409, "invalid_request",
  "This assistant's access has changed. Reload and try again.");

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
      throw changed();
    }
    if (renewed && renewed.revoked !== true) {
      return {expiresAt: String(renewed.expiresAt)};
    }
    if (renewed || seen.revoked === true) throw changed();
    await assertAccessParties(deps, ownerUid, String(client.authUid));
    const now = deps.now();
    const at = now.toISOString();
    const expiresAt = new Date(now.getTime() + ACCESS_MS).toISOString();
    const issue = await prepareDelegation(tx, db, ownerUid, at, {
      delegationId, actorUid: ownerUid, clientId: input.clientId,
      allowedActions: seen.allowedActions, organizerIds: seen.organizerIds,
      ...(seen.hostScope === "all" ? {hostScope: "all" as const} : {}),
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
 * Replaces what an assistant may do with the Owner's new ticks, for 90 days,
 * while its app stays connected. Names the access the Owner saw, so a stale
 * page never overwrites a newer decision. Repeating a change returns it.
 */
export async function changeAssistantAccess(deps: ConnectionDecisionDeps,
  ownerUid: string, input: {clientId: string; delegationId: string | null;
    access: AccessRequest}): Promise<{expiresAt: string | null}> {
  const scope = accessScope(input.access);
  if ("problem" in scope) {
    throw new OAuthError(400, "invalid_request", scope.problem);
  }
  const {db} = deps;
  const clientRef = db.collection("assistantClients").doc(input.clientId);
  const delegations = db.collection("assistantDelegations");
  const delegationId = changedDelegationId(
    input.delegationId ?? input.clientId, scope);
  return db.runTransaction(async (tx) => {
    const [clientDoc, open, changedDoc] = await Promise.all([
      tx.get(clientRef),
      tx.get(unrevokedDelegations(db, input.clientId)),
      tx.get(delegations.doc(delegationId))]);
    const client = clientDoc.data();
    const done = changedDoc.data();
    if (client?.active !== true) throw changed();
    if (done && done.revoked !== true) {
      return {expiresAt: String(done.expiresAt)};
    }
    const seen = input.delegationId === null ? null :
      open.docs.find((doc) => doc.id === input.delegationId);
    if (done || (input.delegationId === null ? open.docs.length > 0 : !seen)) {
      throw changed();
    }
    await assertAccessParties(deps, ownerUid, String(client.authUid));
    const now = deps.now();
    const delegation = {...approvalDelegation({requestId: delegationId,
      ownerUid, clientId: input.clientId, ...scope, now}), delegationId};
    const issue = await prepareDelegation(tx, db, ownerUid,
      now.toISOString(), delegation);
    // Reads end here.
    issue();
    const before = seen?.data();
    createAdminAuditLogInTransaction(tx, db,
      {uid: ownerUid, roles: ["adminOwner"]}, {
        action: "assistant.connections.changeAccess",
        targetPath: clientRef.path, requestId: delegationId,
        before: before ? {delegationId: input.delegationId,
          allowedActions: before.allowedActions,
          hostScope: before.hostScope ?? "named",
          organizers: (before.organizerIds as string[]).length} : {},
        after: {delegationId, allowedActions: scope.allowedActions,
          hostScope: scope.hostScope, organizers: scope.organizerIds.length,
          expiresAt: delegation.expiresAt, source: "salesAssistant"},
      }, {docId: `assistant_${delegationId}`});
    return {expiresAt: delegation.expiresAt};
  });
}

/**
 * Ends an assistant's access at once: its account, its delegations and its
 * tokens. Connecting the app again creates a new account. Repeating a
 * revocation changes nothing.
 */
export async function revokeAssistantConnection(deps: ConnectionDecisionDeps,
  ownerUid: string, input: {clientId: string}):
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
    const at = deps.now().toISOString();
    const revision = Number(client.revision ?? 1) + 1;
    // An inactive account refuses every call, whatever token it comes with.
    tx.update(clientRef, {active: false, revision, updatedAt: at,
      updatedByUid: ownerUid});
    for (const doc of delegations.docs) {
      tx.update(doc.ref, {revoked: true, revokedAt: at, revokedByUid: ownerUid,
        revision: Number(doc.data().revision ?? 1) + 1});
    }
    for (const doc of tokens.docs) tx.update(doc.ref, {revoked: true});
    createAdminAuditLogInTransaction(tx, db,
      {uid: ownerUid, roles: ["adminOwner"]}, {
        action: "assistant.connections.revoke", targetPath: clientRef.path,
        requestId: `${input.clientId}_${revision}`,
        before: {active: true, delegations: delegations.docs.length},
        after: {active: false, tokensRevoked: tokens.docs.length,
          source: "salesAssistant"},
      }, {docId: `assistant_revoke_${input.clientId}_${revision}`});
    return {expiresAt: null};
  });
}
