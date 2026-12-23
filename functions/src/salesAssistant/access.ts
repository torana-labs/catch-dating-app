import {createHash} from "node:crypto";
import {OUTREACH_QUEUE_ACTIONS, QUEUE_WIDE_ACTIONS} from
  "../admin/sales/outreach";
import {ALL_HOSTS_ACTIONS} from "./actions";

// What an assistant account may do, and for how long. One account has one
// live delegation: issuing another revokes the ones before it.

const DAY_MS = 86_400_000;
/** How long an assistant keeps its access before the Owner renews it. */
export const ACCESS_DAYS = 90;
export const ACCESS_MS = ACCESS_DAYS * DAY_MS;
/** The request budget an approval gives an assistant. */
const APPROVAL_BUDGET = {maxRequestsPerMinute: 30, maxRequestsPerDay: 500};
const LIVE_SCAN_LIMIT = 20;

export type AccessPermission = "send" | "draft" | "demo" | "records";

/** Every Sales host, or only the ones the Owner named. */
export type HostScope = "all" | "named";

export interface AccessRequest {
  permissions: AccessPermission[];
  /** Names the only hosts it may work on; without any, every Sales host. */
  organizerIds?: string[];
}

export interface AccessScope {
  allowedActions: string[];
  organizerIds: string[];
  hostScope: HostScope;
}

/**
 * The actions behind each permission the Owner ticks. `since` holds actions
 * added after assistants were first given the permission: an older delegation
 * keeps the permission without them until the Owner approves it again.
 */
const PERMISSIONS: Record<AccessPermission,
  {actions: readonly string[]; since: readonly string[]}> = {
    // The sender logs replies and what it sent outside the queue. Any other
    // kind of activity needs the records permission (see logActivity).
    send: {actions: OUTREACH_QUEUE_ACTIONS, since: ["activities.log"]},
    // The Owner's templates come with outreach.status.
    draft: {actions: ["outreach.status", "drafting.catalog",
      "drafting.saveClause", "drafting.generate", "drafting.job"],
    since: ["drafting.drafts", "outreach.propose"]},
    demo: {actions: ["demos.capability", "demos.blueprint",
      "demos.saveBlueprint"], since: []},
    records: {actions: ["hosts.search", "hosts.get", "tasks.list",
      "opportunities.list", "receipts.get", "activities.log", "tasks.upsert",
      "opportunities.upsert", "evidence.propose"],
    since: ["hosts.add", "hosts.update", "contacts.list", "contacts.upsert",
      "leads.list", "leads.complete", "hosts.settleDuplicate"]},
  };

function permissionActions(permission: AccessPermission,
  hostScope: HostScope): string[] {
  const {actions, since} = PERMISSIONS[permission];
  return [...actions, ...since].filter((action) =>
    hostScope === "all" || !ALL_HOSTS_ACTIONS.includes(action));
}

/**
 * The delegation scope for the Owner's ticks, or what is wrong with them.
 * It covers every Sales host unless the Owner names some.
 */
export function accessScope(access: AccessRequest):
  AccessScope | {problem: string} {
  const organizerIds = [...new Set(access.organizerIds ?? [])];
  if (!access.permissions.length) {
    return {problem: "Tick at least one thing this assistant may do."};
  }
  const hostScope = organizerIds.length ? "named" : "all";
  return {hostScope, organizerIds, allowedActions: [...new Set(
    access.permissions.flatMap((permission) =>
      permissionActions(permission, hostScope)))]};
}

/**
 * The permissions a delegation's actions add up to, what is left, and the
 * newer actions of those permissions it doesn't have.
 */
export function accessPermissions(allowedActions: readonly string[],
  hostScope: HostScope = "named"): {permissions: AccessPermission[];
    otherActions: string[]; missingActions: string[]} {
  const permissions = (Object.keys(PERMISSIONS) as AccessPermission[])
    .filter((permission) => PERMISSIONS[permission].actions
      .every((action) => allowedActions.includes(action)));
  const covered = new Set(permissions.flatMap((permission) =>
    permission === "send" ? [...QUEUE_WIDE_ACTIONS] :
      permissionActions(permission, "all")));
  return {permissions,
    otherActions: allowedActions.filter((action) => !covered.has(action)),
    missingActions: [...new Set(permissions.flatMap((permission) =>
      permissionActions(permission, hostScope)))]
      .filter((action) => !allowedActions.includes(action))};
}

/** The hosts the Owner named, with the names the Owner knows them by. */
export function namedOrganizers(db: FirebaseFirestore.Firestore,
  delegation: Record<string, unknown> | undefined):
  Promise<Array<{organizerId: string; name: string | null}>> {
  const ids = Array.isArray(delegation?.organizerIds) ?
    delegation.organizerIds as string[] : [];
  return Promise.all(ids.map(async (organizerId) => {
    const name = (await db.collection("organizers").doc(organizerId).get())
      .data()?.name;
    return {organizerId, name: typeof name === "string" ? name : null};
  }));
}

const sha = (value: string) =>
  createHash("sha256").update(value).digest("hex");

/** A readable id for a new account: the app's name and its request. */
export function assistantClientId(clientName: string, requestId: string):
  string {
  const slug = clientName.toLowerCase().replace(/[^a-z0-9]+/gu, "-")
    .slice(0, 40).replace(/^-+|-+$/gu, "");
  return `${slug || "assistant"}-${sha(requestId).slice(0, 8)}`;
}

/** The Firebase account behind an assistant created by an approval. */
export const assistantAuthUid = (clientId: string) => `assistant-${clientId}`;

/** The account's delegations nobody has revoked, expired ones included. */
export function unrevokedDelegations(db: FirebaseFirestore.Firestore,
  clientId: string) {
  return db.collection("assistantDelegations")
    .where("clientId", "==", clientId).where("revoked", "==", false)
    .limit(LIVE_SCAN_LIMIT);
}

/** The account's live delegation: not revoked, not expired, latest expiry. */
export async function liveDelegation(db: FirebaseFirestore.Firestore,
  clientId: string, now: Date):
  Promise<{id: string; data: FirebaseFirestore.DocumentData} | null> {
  const live = (await unrevokedDelegations(db, clientId).get()).docs
    .map((doc) => ({id: doc.id, data: doc.data()}))
    .filter(({data}) => Date.parse(String(data.expiresAt)) > now.getTime())
    .sort((a, b) => Date.parse(String(b.data.expiresAt)) -
      Date.parse(String(a.data.expiresAt)));
  return live[0] ?? null;
}

export interface NewDelegation {
  delegationId: string;
  actorUid: string;
  clientId: string;
  allowedActions: string[];
  organizerIds: string[];
  /** Set only when the Owner approved every Sales host. */
  hostScope?: "all";
  fieldIds: string[];
  expiresAt: string;
  maxRequestsPerMinute: number;
  maxRequestsPerDay: number;
}

/**
 * Reads the delegations a new one replaces and returns the writes: revoke
 * those, create this one. Call the returned function after every read.
 */
export async function prepareDelegation(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore, issuerUid: string, issuedAt: string,
  input: NewDelegation): Promise<() => Record<string, unknown>> {
  const earlier =
    (await tx.get(unrevokedDelegations(db, input.clientId))).docs;
  return () => {
    for (const doc of earlier) {
      tx.update(doc.ref, {revoked: true, revokedAt: issuedAt,
        revokedByUid: issuerUid,
        revision: Number(doc.data().revision ?? 1) + 1});
    }
    const {maxRequestsPerMinute, maxRequestsPerDay, ...scope} = input;
    const result = {...scope, revision: 1, revoked: false, issuedAt};
    tx.create(db.collection("assistantDelegations").doc(input.delegationId), {
      schemaVersion: 1, classification: "sales_private", ...result,
      maxRequestsPerMinute, maxRequestsPerDay, issuedByUid: issuerUid});
    return result;
  };
}

/** One renewal per delegation, so a repeated renewal finds the first. */
export const renewalDelegationId = (delegationId: string) =>
  `access-${sha(`renew:${delegationId}`).slice(0, 24)}`;

/** One delegation per change of the same access, so a retry finds it. */
export const changedDelegationId = (delegationId: string,
  scope: AccessScope) => `access-${sha(`change:${delegationId}:${
  JSON.stringify([[...scope.allowedActions].sort(),
    [...scope.organizerIds].sort(), scope.hostScope])}`).slice(0, 24)}`;

/** The delegation an approval issues: the ticked scope for ACCESS_DAYS. */
export function approvalDelegation(input: {requestId: string;
  ownerUid: string; clientId: string; allowedActions: string[];
  organizerIds: string[]; hostScope: HostScope; now: Date}): NewDelegation {
  return {delegationId: `access-${sha(input.requestId).slice(0, 24)}`,
    actorUid: input.ownerUid, clientId: input.clientId,
    allowedActions: input.allowedActions, organizerIds: input.organizerIds,
    ...(input.hostScope === "all" ? {hostScope: "all" as const} : {}),
    fieldIds: [],
    expiresAt: new Date(input.now.getTime() + ACCESS_MS).toISOString(),
    ...APPROVAL_BUDGET};
}
