import {createHash} from "node:crypto";
import {OUTREACH_QUEUE_ACTIONS, QUEUE_WIDE_ACTIONS} from
  "../admin/sales/outreach";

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

export interface AccessRequest {
  permissions: AccessPermission[];
  /** Needed for everything but sending approved messages. */
  organizerIds?: string[];
}

/** The actions behind each permission the Owner ticks. */
const PERMISSION_ACTIONS: Record<AccessPermission, readonly string[]> = {
  send: OUTREACH_QUEUE_ACTIONS,
  // The Owner's templates come with outreach.status.
  draft: ["outreach.status", "drafting.catalog", "drafting.saveClause",
    "drafting.generate", "drafting.job"],
  demo: ["demos.capability", "demos.blueprint", "demos.saveBlueprint"],
  records: ["hosts.search", "hosts.get", "tasks.list", "opportunities.list",
    "receipts.get", "activities.log", "tasks.upsert", "opportunities.upsert",
    "evidence.propose"],
};

/**
 * The delegation scope for the Owner's ticks, or what is wrong with them.
 * Sending alone covers the whole queue unless organizers are named, and then
 * includes logging the replies. With named organizers the activity log is
 * open to every kind of activity, so it stays with the records permission.
 */
export function accessScope(access: AccessRequest):
  {allowedActions: string[]; organizerIds: string[]} | {problem: string} {
  const organizerIds = [...new Set(access.organizerIds ?? [])];
  if (!access.permissions.length) {
    return {problem: "Tick at least one thing this assistant may do."};
  }
  if (!organizerIds.length &&
      access.permissions.some((permission) => permission !== "send")) {
    return {problem: "Name the organizers this assistant may work on."};
  }
  if (!organizerIds.length) {
    return {allowedActions: [...QUEUE_WIDE_ACTIONS], organizerIds};
  }
  return {allowedActions: [...new Set(access.permissions
    .flatMap((permission) => PERMISSION_ACTIONS[permission]))], organizerIds};
}

/** The permissions a delegation's actions add up to, and what is left. */
export function accessPermissions(allowedActions: readonly string[]):
  {permissions: AccessPermission[]; otherActions: string[]} {
  const permissions = (Object.keys(PERMISSION_ACTIONS) as AccessPermission[])
    .filter((permission) => PERMISSION_ACTIONS[permission]
      .every((action) => allowedActions.includes(action)));
  const covered = new Set(permissions
    .flatMap((permission) => permission === "send" ? QUEUE_WIDE_ACTIONS :
      PERMISSION_ACTIONS[permission]));
  return {permissions,
    otherActions: allowedActions.filter((action) => !covered.has(action))};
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

/** The delegation an approval issues: the ticked scope for ACCESS_DAYS. */
export function approvalDelegation(input: {requestId: string;
  ownerUid: string; clientId: string; allowedActions: string[];
  organizerIds: string[]; now: Date}): NewDelegation {
  return {delegationId: `access-${sha(input.requestId).slice(0, 24)}`,
    actorUid: input.ownerUid, clientId: input.clientId,
    allowedActions: input.allowedActions, organizerIds: input.organizerIds,
    fieldIds: [],
    expiresAt: new Date(input.now.getTime() + ACCESS_MS).toISOString(),
    ...APPROVAL_BUDGET};
}
