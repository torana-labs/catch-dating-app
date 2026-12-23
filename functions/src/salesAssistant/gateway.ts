import {assertNoPlaceholder, salesAnswer} from "./redact";
import * as admin from "firebase-admin";
import {createHash} from "node:crypto";
import type {Request, Response} from "express";
import {HttpsError} from "firebase-functions/v2/https";
import {adminRolesFromToken} from "../platform/adminAuth";
import {recordDoorActivity, type ActivityOutcome} from
  "../platform/agentAccess/activity";
import {createAdminAuditLogInTransaction} from "../platform/adminAudit";
import {
  assignedSalesAccountIds, SALES_STAFF_ACTIONS,
} from "../admin/sales/staffAccess";
import type {SalesPrincipal} from "../admin/sales/types";
import {ALL_HOSTS_ACTIONS, ASSISTANT_ACTIONS, QUEUE_ACTIONS, READ_ACTIONS,
  WRITE_ACTIONS} from "./actions";
import {
  ACCESS_DAYS, ACCESS_MS, permissionOf, prepareDelegation,
} from "./access";
import {assistantFailure, GatewayError} from "./failures";
import {SALES_OAUTH_DOOR} from "./oauth";
import {SALES_ASSISTANT_OPENAPI} from "./openapi";

export {GatewayError} from "./failures";

const ID = /^[A-Za-z0-9_-]{3,128}$/u;
const REQUEST_ID = /^[A-Za-z0-9][A-Za-z0-9._:-]{7,95}$/u;
const MAX_BODY_BYTES = 16_384;
const MAX_ACTIONS = 40;

export interface AssistantPrincipal {
  uid: string;
  roles: readonly string[];
  clientId: string;
  clientAuthUid: string;
  delegationId: string;
  organizerIds: readonly string[];
  allowedActions: readonly string[];
  fieldIds: readonly string[];
  readEndpoints: false;
  /** An older delegation of outreach queue actions that names no hosts. */
  queueWide?: boolean;
  /** The Owner approved every Sales host. */
  allHosts?: boolean;
  /** organizerIds are the hosts assigned to the actor, read for this call. */
  assignedHosts?: boolean;
}

export interface AssistantAuthorization {
  authorizeInTransaction(
    tx: FirebaseFirestore.Transaction, db: FirebaseFirestore.Firestore,
    principal: SalesPrincipal, action: string,
    organizerId: string | null, fieldId?: string | null
  ): Promise<void>;
  authorizeRead(
    db: FirebaseFirestore.Firestore, principal: SalesPrincipal,
    action: string, organizerId: string | null,
    fieldId?: string | null
  ): Promise<void>;
}

export interface AssistantGatewayDeps {
  db: FirebaseFirestore.Firestore;
  verifyIdToken(token: string): Promise<{uid: string}>;
  getUser(uid: string): Promise<{
    disabled: boolean; customClaims?: Record<string, unknown>;
    tokensValidAfterTime?: string;
  }>;
  executeRead(
    db: FirebaseFirestore.Firestore, principal: AssistantPrincipal,
    action: string, payload: Record<string, unknown>,
    authorization: AssistantAuthorization
  ): Promise<unknown>;
  executeAction(
    db: FirebaseFirestore.Firestore, principal: AssistantPrincipal,
    action: string, payload: Record<string, unknown>, now: Date,
    authorization: AssistantAuthorization
  ): Promise<unknown>;
  now(): Date;
}

export const firebaseAssistantGatewayDeps = {
  db: () => admin.firestore(),
  verifyIdToken: (token: string) => admin.auth().verifyIdToken(token, true),
  getUser: (uid: string) => admin.auth().getUser(uid),
  now: () => new Date(),
};

function object(value: unknown): Record<string, unknown> {
  if (!value || typeof value !== "object" || Array.isArray(value)) {
    throw new GatewayError(400, "Expected an object payload.");
  }
  return value as Record<string, unknown>;
}

function id(value: unknown): string {
  if (typeof value !== "string" || !ID.test(value)) {
    throw new GatewayError(400, "Invalid identifier.");
  }
  return value;
}

function token(header: unknown, prefix: string): string {
  if (typeof header !== "string" || !header.startsWith(prefix)) {
    throw new GatewayError(401, "Authentication required.");
  }
  const value = header.slice(prefix.length);
  if (!/^[A-Za-z0-9._-]{32,8192}$/u.test(value)) {
    throw new GatewayError(401, "Invalid authentication token.");
  }
  return value;
}

async function verifiedUid(value: string,
  deps: Pick<AssistantGatewayDeps, "verifyIdToken">): Promise<string> {
  try {
    return (await deps.verifyIdToken(value)).uid;
  } catch {
    throw new GatewayError(401, "Invalid Firebase identity.");
  }
}

function strings(value: unknown, max: number): string[] {
  if (!Array.isArray(value) || value.length === 0 || value.length > max ||
      value.some((part) => typeof part !== "string" || !ID.test(part))) {
    throw new GatewayError(403, "Delegation scope is invalid.");
  }
  return [...new Set(value as string[])];
}

function fieldScope(value: unknown): string[] {
  if (value === undefined ||
      (Array.isArray(value) && value.length === 0)) return [];
  if (!Array.isArray(value) || value.length > 50 ||
      value.some((part) => typeof part !== "string" ||
        part.length > 96 || !/^sales\.[A-Za-z0-9._:-]+$/u.test(part))) {
    throw new GatewayError(403, "Delegation field scope is invalid.");
  }
  return [...new Set(value as string[])];
}

function actions(value: unknown): string[] {
  if (!Array.isArray(value) || value.length === 0 ||
      value.length > MAX_ACTIONS ||
      value.some((part) => typeof part !== "string" ||
        !ASSISTANT_ACTIONS.includes(part))) {
    throw new GatewayError(403, "Delegation actions are invalid.");
  }
  return [...new Set(value as string[])];
}

interface OrganizerScope {
  queueWide: boolean;
  allHosts: boolean;
  /** The hosts assigned to the Sales staff member it acts for, now. */
  assigned: boolean;
  organizerIds: string[];
}

/**
 * The hosts a delegation covers. It says `hostScope: "all"` and covers every
 * Sales host; or `"assigned"` and covers the ones assigned to the person it
 * acts for; or names its organizers; or, as older ones do, names none and
 * holds only outreach queue actions, which then reach every approved message
 * in the queue. An empty list alone never means every host, so a delegation
 * issued before `hostScope` existed keeps exactly the access it had.
 */
function organizerScope(organizerIds: unknown,
  allowedActions: readonly string[], hostScope: unknown): OrganizerScope {
  if (hostScope === "all") {
    if (!Array.isArray(organizerIds) || organizerIds.length > 0) {
      throw new GatewayError(403, "Delegation scope is invalid.");
    }
    return {queueWide: false, allHosts: true, assigned: false,
      organizerIds: []};
  }
  if (hostScope === "assigned") {
    if (!Array.isArray(organizerIds) || organizerIds.length > 0 ||
        !allowedActions.every((action) =>
          (SALES_STAFF_ACTIONS as readonly string[]).includes(action))) {
      throw new GatewayError(403, "Delegation scope is invalid.");
    }
    return {queueWide: false, allHosts: false, assigned: true,
      organizerIds: []};
  }
  if (hostScope !== undefined ||
      allowedActions.some((action) => ALL_HOSTS_ACTIONS.includes(action))) {
    throw new GatewayError(403, "Delegation scope is invalid.");
  }
  if (Array.isArray(organizerIds) && organizerIds.length === 0) {
    if (!allowedActions.every((action) => QUEUE_ACTIONS.includes(action))) {
      throw new GatewayError(403,
        "Name the organizers, or set hostScope to all.");
    }
    return {queueWide: true, allHosts: false, assigned: false,
      organizerIds: []};
  }
  return {queueWide: false, allHosts: false, assigned: false,
    organizerIds: strings(organizerIds, 30)};
}

/** Who may act in Sales: Sales staff only through their assigned hosts. */
const worksInSales = (roles: readonly string[], assigned: boolean): boolean =>
  roles.some((role) => role === "admin" || role === "adminOwner" ||
    (assigned && role === "salesStaff"));

function sameScope(a: readonly string[], b: readonly string[]): boolean {
  return a.length === b.length && a.every((value) => b.includes(value));
}

function expiry(value: unknown): number {
  if (typeof value === "string") return Date.parse(value);
  if (value && typeof value === "object" && "toMillis" in value &&
      typeof (value as {toMillis: unknown}).toMillis === "function") {
    return (value as {toMillis: () => number}).toMillis();
  }
  return Number.NaN;
}

function positiveInteger(value: unknown, ceiling: number): number {
  if (!Number.isInteger(value) || typeof value !== "number" ||
      value < 1 || value > ceiling) {
    throw new GatewayError(403, "Delegation budget is invalid.");
  }
  return value;
}

function requestId(value: unknown): string {
  if (typeof value !== "string" || !REQUEST_ID.test(value)) {
    throw new GatewayError(400, "A stable requestId is required.");
  }
  return value;
}

function expectedRevision(value: unknown): number {
  if (typeof value !== "number" || !Number.isInteger(value) ||
      value < 0 || value > 1_000_000_000) {
    throw new GatewayError(400, "A valid expectedRevision is required.");
  }
  return value;
}

function exactKeys(body: Record<string, unknown>, allowed: string[]): void {
  if (Object.keys(body).some((key) => !allowed.includes(key))) {
    throw new GatewayError(400, "Unknown management field.");
  }
}

interface ManagementChange {
  result: Record<string, unknown>;
  beforeRevision: number;
  afterRevision: number;
}

async function managementMutation(
  deps: AssistantGatewayDeps, issuerUid: string,
  action: string, targetId: string, targetPath: string,
  stableRequestId: string, material: Record<string, unknown>,
  apply: (tx: FirebaseFirestore.Transaction) => Promise<ManagementChange>
): Promise<Record<string, unknown>> {
  const key = createHash("sha256")
    .update(`${issuerUid}\u0000${stableRequestId}`).digest("hex");
  const materialHash = createHash("sha256")
    .update(JSON.stringify({action, targetId, material})).digest("hex");
  const receiptRef = deps.db.collection("assistantManagementReceipts").doc(key);
  return deps.db.runTransaction(async (tx) => {
    // Auth is checked before a receipt can be replayed; receipts grant no role.
    const owner = await deps.getUser(issuerUid);
    if (owner.disabled || owner.customClaims?.adminOwner !== true) {
      throw new GatewayError(403, "Current admin owner required.");
    }
    const oldReceipt = await tx.get(receiptRef);
    if (oldReceipt.exists) {
      const stored = oldReceipt.data();
      if (stored?.issuerUid !== issuerUid || stored?.action !== action ||
          stored?.targetId !== targetId ||
          stored?.materialHash !== materialHash) {
        throw new GatewayError(409, "Request id belongs to other material.");
      }
      return stored.result as Record<string, unknown>;
    }
    const changed = await apply(tx);
    const createdAt = deps.now().toISOString();
    tx.create(receiptRef, {schemaVersion: 1,
      classification: "sales_private", receiptId: key, issuerUid,
      requestId: stableRequestId, action, targetId, materialHash,
      result: changed.result, createdAt});
    createAdminAuditLogInTransaction(tx, deps.db,
      {uid: issuerUid, roles: ["adminOwner"]}, {
        action, targetPath, requestId: stableRequestId,
        before: {revision: changed.beforeRevision},
        after: {revision: changed.afterRevision, materialHash,
          source: "salesAssistant"},
      }, {docId: `assistant_${key}`});
    return changed.result;
  });
}

async function ownerUid(req: Request, deps: AssistantGatewayDeps):
  Promise<string> {
  const bearer = token(req.headers.authorization, "Bearer ");
  const uid = await verifiedUid(bearer, deps);
  const user = await deps.getUser(uid);
  if (user.disabled || user.customClaims?.adminOwner !== true) {
    throw new GatewayError(403, "Current admin owner required.");
  }
  return uid;
}

async function manageDelegation(req: Request, deps: AssistantGatewayDeps):
  Promise<unknown> {
  const issuerUid = await ownerUid(req, deps);
  const at = deps.now();
  await chargeBudget(deps.db, {clientId: "owner", delegationId: issuerUid},
    {perMinute: 10, perDay: 100}, at);
  const clientMatch = /^\/v1\/clients\/([A-Za-z0-9_-]{3,128})$/u
    .exec(req.path);
  const delegationMatch =
    /^\/v1\/delegations\/([A-Za-z0-9_-]{3,128})$/u.exec(req.path);
  const receiptMatch =
    /^\/v1\/management\/receipts\/([A-Za-z0-9._:-]{8,96})$/u
      .exec(req.path);
  if (req.method === "GET") {
    let ref: FirebaseFirestore.DocumentReference | null = null;
    if (clientMatch) {
      ref = deps.db.collection("assistantClients").doc(clientMatch[1]);
    } else if (delegationMatch) {
      ref = deps.db.collection("assistantDelegations")
        .doc(delegationMatch[1]);
    } else if (receiptMatch) {
      const key = createHash("sha256")
        .update(`${issuerUid}\u0000${requestId(receiptMatch[1])}`)
        .digest("hex");
      ref = deps.db.collection("assistantManagementReceipts").doc(key);
    }
    if (!ref) throw new GatewayError(404, "Unknown endpoint.");
    const snap = await ref.get();
    if (!snap.exists) throw new GatewayError(404, "Record not found.");
    return {id: snap.id, ...snap.data()};
  }
  const body = object(req.body);
  if (Buffer.byteLength(JSON.stringify(body), "utf8") > MAX_BODY_BYTES) {
    throw new GatewayError(413, "Payload is too large.");
  }
  if (req.method === "PUT" && clientMatch) {
    exactKeys(body, ["requestId", "expectedRevision", "authUid", "active"]);
    const clientId = clientMatch[1];
    const stableRequestId = requestId(body.requestId);
    const expected = expectedRevision(body.expectedRevision);
    const authUid = id(body.authUid);
    if (typeof body.active !== "boolean" || authUid === issuerUid) {
      throw new GatewayError(400, "Invalid client registration.");
    }
    const ref = deps.db.collection("assistantClients").doc(clientId);
    return managementMutation(deps, issuerUid, "assistant.clients.set",
      clientId, ref.path, stableRequestId,
      {expectedRevision: expected, authUid, active: body.active},
      async (tx) => {
        const existing = await tx.get(ref);
        if (existing.exists && existing.data()?.authUid !== authUid) {
          throw new GatewayError(409, "Client identity cannot be reassigned.");
        }
        const revision = Number(existing.data()?.revision ?? 0);
        if (revision !== expected) {
          throw new GatewayError(409, "Client revision changed.");
        }
        const user = await deps.getUser(authUid);
        if (user.disabled ||
            adminRolesFromToken(user.customClaims).length > 0) {
          throw new GatewayError(403,
            "Client must be a separate non-admin account.");
        }
        const updatedAt = deps.now().toISOString();
        const result = {clientId, authUid, active: body.active,
          revision: revision + 1, updatedAt};
        tx.set(ref, {schemaVersion: 1, classification: "sales_private",
          ...result, updatedByUid: issuerUid,
          createdAt: existing.data()?.createdAt ?? updatedAt});
        return {result, beforeRevision: revision, afterRevision: revision + 1};
      });
  }
  if (req.method === "POST" && req.path === "/v1/delegations") {
    exactKeys(body, [
      "requestId", "expectedRevision", "delegationId", "actorUid",
      "clientId", "allowedActions",
      "organizerIds", "hostScope", "fieldIds", "expiresAt",
      "maxRequestsPerMinute", "maxRequestsPerDay",
    ]);
    const stableRequestId = requestId(body.requestId);
    const expected = expectedRevision(body.expectedRevision);
    const delegationId = id(body.delegationId);
    const actorUid = id(body.actorUid);
    const clientId = id(body.clientId);
    const allowedActions = actions(body.allowedActions);
    const {organizerIds, allHosts, assigned} = organizerScope(
      body.organizerIds, allowedActions, body.hostScope);
    if (assigned) {
      throw new GatewayError(400, "Sales staff connect an assistant in " +
        "Admin, at Settings → Assistants.");
    }
    const hostScope = allHosts ? {hostScope: "all" as const} : {};
    const fieldIds = fieldScope(body.fieldIds);
    const expiresAt = expiry(body.expiresAt);
    const maxRequestsPerMinute = positiveInteger(
      body.maxRequestsPerMinute, 60);
    const maxRequestsPerDay = positiveInteger(body.maxRequestsPerDay, 1000);
    if (!Number.isFinite(expiresAt) || expected !== 0) {
      throw new GatewayError(400, "Invalid delegation scope or expiry.");
    }
    const ref = deps.db.collection("assistantDelegations").doc(delegationId);
    return managementMutation(deps, issuerUid, "assistant.delegations.issue",
      delegationId, ref.path, stableRequestId,
      {expectedRevision: expected, actorUid, clientId, allowedActions,
        organizerIds, ...hostScope, fieldIds,
        expiresAt: new Date(expiresAt).toISOString(),
        maxRequestsPerMinute, maxRequestsPerDay}, async (tx) => {
        const [existing, clientDoc] = await Promise.all([
          tx.get(ref),
          tx.get(deps.db.collection("assistantClients").doc(clientId)),
        ]);
        if (existing.exists) {
          throw new GatewayError(409, "Delegation already exists.");
        }
        if (expiresAt <= deps.now().getTime() ||
          expiresAt > deps.now().getTime() + ACCESS_MS) {
          throw new GatewayError(400,
            `Delegation expiry must be within ${ACCESS_DAYS} days.`);
        }
        const actor = await deps.getUser(actorUid);
        const actorRoles = adminRolesFromToken(actor.customClaims);
        const clientUid = clientDoc.data()?.authUid;
        const clientUser = typeof clientUid === "string" ?
          await deps.getUser(clientUid) : null;
        if (actor.disabled || !actorRoles.some((role) =>
          role === "admin" || role === "adminOwner") ||
        clientDoc.data()?.active !== true || !clientUser ||
        clientUser.disabled ||
        adminRolesFromToken(clientUser.customClaims).length > 0) {
          throw new GatewayError(403, "Employee and client must be active.");
        }
        const issue = await prepareDelegation(tx, deps.db, issuerUid,
          deps.now().toISOString(), {delegationId, actorUid, clientId,
            allowedActions, organizerIds, ...hostScope, fieldIds,
            expiresAt: new Date(expiresAt).toISOString(),
            maxRequestsPerMinute, maxRequestsPerDay});
        return {result: issue(), beforeRevision: 0, afterRevision: 1};
      });
  }
  const revoke = /^\/v1\/delegations\/([A-Za-z0-9_-]{3,128})\/revoke$/u
    .exec(req.path);
  if (req.method === "POST" && revoke) {
    exactKeys(body, ["requestId", "expectedRevision"]);
    const stableRequestId = requestId(body.requestId);
    const expected = expectedRevision(body.expectedRevision);
    const ref = deps.db.collection("assistantDelegations").doc(revoke[1]);
    return managementMutation(deps, issuerUid, "assistant.delegations.revoke",
      revoke[1], ref.path, stableRequestId,
      {expectedRevision: expected}, async (tx) => {
        const existing = await tx.get(ref);
        if (!existing.exists) {
          throw new GatewayError(404, "Delegation not found.");
        }
        const revision = Number(existing.data()?.revision);
        if (revision !== expected || existing.data()?.revoked === true) {
          throw new GatewayError(409, "Delegation revision changed.");
        }
        const revokedAt = deps.now().toISOString();
        const result = {delegationId: revoke[1], revoked: true,
          revision: revision + 1, revokedAt, revokedByUid: issuerUid};
        tx.update(ref, result);
        return {result, beforeRevision: revision, afterRevision: revision + 1};
      });
  }
  throw new GatewayError(404, "Unknown endpoint.");
}

/** Whether a delegation covers a host, by its scope alone. */
export function coversOrganizer(principal: Pick<SalesPrincipal,
  "queueWide" | "allHosts" | "organizerIds">, organizerId: string): boolean {
  return principal.queueWide === true || principal.allHosts === true ||
    (principal.organizerIds ?? []).includes(organizerId);
}

/** Refuses a host the delegation doesn't cover. */
export const outsideHosts = () => new GatewayError(403,
  "Host is outside delegation.", "host_not_covered",
  "This assistant works on named hosts only. The Owner can widen its " +
  "access in Admin, at Settings → Assistants.");

export function assertPayload(action: string, payload: Record<string, unknown>,
  principal: AssistantPrincipal): void {
  if (Buffer.byteLength(JSON.stringify(payload), "utf8") >
      MAX_BODY_BYTES) {
    throw new GatewayError(413, "Payload is too large.");
  }
  if (WRITE_ACTIONS.includes(action as typeof WRITE_ACTIONS[number])) {
    if (typeof payload.requestId !== "string" ||
        !REQUEST_ID.test(payload.requestId)) {
      throw new GatewayError(400, "A stable requestId is required.");
    }
  }
  const requestedOrg = payload.organizerId;
  if (requestedOrg !== undefined &&
      (typeof requestedOrg !== "string" ||
       !coversOrganizer(principal, requestedOrg))) {
    throw outsideHosts();
  }
  if (action === "hosts.search" && payload.limit !== undefined &&
      (!Number.isInteger(payload.limit) ||
       (payload.limit as number) < 1 || (payload.limit as number) > 50)) {
    throw new GatewayError(400, "Search limit must be 1 through 50.");
  }
  if (action === "fields.setValue" &&
      (typeof payload.fieldId !== "string" ||
       !principal.fieldIds.includes(payload.fieldId))) {
    throw new GatewayError(403, "Field is outside delegation.",
      "field_not_covered", "fields.list shows the fields you may set.");
  }
  if (action === "fields.create" &&
      (!principal.allowedActions.includes("fields.create") ||
       !payload.field || typeof payload.field !== "object" ||
       Array.isArray(payload.field))) {
    throw new GatewayError(403, "A private sales field is required.");
  }
  // No assistant route may alter protected product or sales authority fields.
  for (const key of ["assignedUid", "paymentStatus",
    "suppression", "scorePolicy", "publicVisibility", "publish",
    "sendMessage", "claimStatus"]) {
    if (key in payload ||
        (payload.fields && typeof payload.fields === "object" &&
         key in payload.fields) ||
        (payload.field && typeof payload.field === "object" &&
         key in payload.field)) {
      throw new GatewayError(403, "Protected field.");
    }
  }
}

/** Revalidates live delegation immediately before a domain read or commit. */
export function createSalesAssistantAuthorization(
  deps: Pick<AssistantGatewayDeps, "getUser" | "now" | "verifyIdToken">,
  clientIdentity: string | (() => Promise<string>)
): AssistantAuthorization {
  // The HTTP API re-verifies the client's Firebase ID token; the MCP door
  // re-reads its OAuth grant. Either way the answer is the client's uid now.
  const currentClientUid = typeof clientIdentity === "string" ?
    () => verifiedUid(clientIdentity, deps) : clientIdentity;
  const verify = async (db: FirebaseFirestore.Firestore,
    principal: SalesPrincipal, action: string,
    organizerId: string | null, fieldId: string | null | undefined,
    tx?: FirebaseFirestore.Transaction): Promise<void> => {
    if (!principal.clientId || !principal.clientAuthUid ||
        !principal.delegationId) {
      throw new GatewayError(403, "Delegation identity required.");
    }
    if (await currentClientUid() !== principal.clientAuthUid) {
      throw new GatewayError(403, "Client identity changed.");
    }
    const clientRef = db.collection("assistantClients").doc(principal.clientId);
    const delegationRef = db.collection("assistantDelegations")
      .doc(principal.delegationId);
    const [currentClient, currentDelegation] = await Promise.all([
      tx ? tx.get(clientRef) : clientRef.get(),
      tx ? tx.get(delegationRef) : delegationRef.get(),
    ]);
    const liveClient = currentClient.data();
    const liveDelegation = currentDelegation.data();
    const [currentEmployee, currentClientUser] = await Promise.all([
      deps.getUser(principal.uid), deps.getUser(principal.clientAuthUid),
    ]);
    const currentRoles = adminRolesFromToken(currentEmployee.customClaims);
    const liveActions = actions(liveDelegation?.allowedActions);
    const liveScope = organizerScope(liveDelegation?.organizerIds, liveActions,
      liveDelegation?.hostScope);
    if (!liveClient || liveClient.active !== true ||
        liveClient.authUid !== principal.clientAuthUid || !liveDelegation ||
        liveDelegation.revoked === true ||
        liveDelegation.actorUid !== principal.uid ||
        liveDelegation.clientId !== principal.clientId ||
        !(expiry(liveDelegation.expiresAt) > deps.now().getTime()) ||
        currentEmployee.disabled || currentClientUser.disabled ||
        adminRolesFromToken(currentClientUser.customClaims).length > 0 ||
        !worksInSales(currentRoles, liveScope.assigned) ||
        !sameScope(principal.allowedActions ?? [], liveActions) ||
        (principal.queueWide === true) !== liveScope.queueWide ||
        (principal.allHosts === true) !== liveScope.allHosts ||
        // The service re-reads each host's assignment as it writes.
        (principal.assignedHosts === true) !== liveScope.assigned ||
        (!liveScope.assigned && !sameScope(principal.organizerIds ?? [],
          liveScope.organizerIds)) ||
        !sameScope(principal.fieldIds ?? [],
          fieldScope(liveDelegation.fieldIds)) ||
        !liveActions.includes(action) ||
        (organizerId !== null && !coversOrganizer(liveScope.assigned ?
          principal : liveScope, organizerId)) ||
        (fieldId !== null && fieldId !== undefined &&
          !fieldScope(liveDelegation.fieldIds).includes(fieldId))) {
      throw new GatewayError(403, "Delegation changed before execution.",
        "access_changed", "The Owner changed or ended this access. Read " +
        "what you may do now, then retry.");
    }
  };
  return {
    authorizeInTransaction: (tx, db, principal, action, organizerId,
      fieldId) => verify(db, principal, action, organizerId, fieldId, tx),
    authorizeRead: (db, principal, action, organizerId, fieldId) =>
      verify(db, principal, action, organizerId, fieldId),
  };
}

export interface DelegatedScope {
  principal: AssistantPrincipal;
  perMinute: number;
  perDay: number;
}

async function principalFor(req: Request, deps: AssistantGatewayDeps,
  action: string): Promise<DelegatedScope> {
  const clientToken = token(req.headers.authorization, "Bearer ");
  const clientId = id(req.headers["x-assistant-client-id"]);
  const delegationId = id(req.headers["x-assistant-delegation-id"]);
  const clientUid = await verifiedUid(clientToken, deps);
  return delegatedPrincipal(deps, {clientId, clientUid, delegationId}, action);
}

/**
 * The principal one client acts as under one delegation, from the live
 * client, delegation and both Firebase users. With an action, the delegation
 * must hold it; without one (listing tools) any live delegation will do.
 */
export async function delegatedPrincipal(
  deps: Pick<AssistantGatewayDeps, "db" | "getUser" | "now">,
  {clientId, clientUid, delegationId}: {
    clientId: string; clientUid: string; delegationId: string;
  },
  action: string | null): Promise<DelegatedScope> {
  const clientRef = deps.db.collection("assistantClients").doc(clientId);
  const delegationRef = deps.db.collection("assistantDelegations")
    .doc(delegationId);
  const [clientDoc, delegationDoc] = await Promise.all([
    clientRef.get(), delegationRef.get(),
  ]);
  const clientRecord = clientDoc.data();
  const delegation = delegationDoc.data();
  if (!clientRecord || clientRecord.active !== true ||
      clientRecord.authUid !== clientUid || !delegation ||
      typeof delegation.actorUid !== "string" ||
      !ID.test(delegation.actorUid)) {
    throw new GatewayError(403, "Active delegation required.");
  }
  const employeeUid = delegation.actorUid;
  if (employeeUid === clientUid) {
    throw new GatewayError(403, "Separate client identity required.");
  }
  const [employeeUser, clientUser] = await Promise.all([
    deps.getUser(employeeUid), deps.getUser(clientUid),
  ]);
  const roles = adminRolesFromToken(employeeUser.customClaims);
  if (employeeUser.disabled || clientUser.disabled ||
      adminRolesFromToken(clientUser.customClaims).length > 0 ||
      !worksInSales(roles, delegation.hostScope === "assigned")) {
    throw new GatewayError(403, "Current employee authority required.");
  }
  if (delegation.revoked === true ||
      delegation.actorUid !== employeeUid ||
      delegation.clientId !== clientId ||
      !(expiry(delegation.expiresAt) > deps.now().getTime())) {
    throw new GatewayError(403, "Active delegation required.");
  }
  const allowedActions = actions(delegation.allowedActions);
  if (action !== null && !allowedActions.includes(action)) {
    throw new GatewayError(403, "Action is outside delegation.",
      "action_not_allowed", "The Owner can allow it in Admin, at Settings → " +
      "Assistants.");
  }
  const {queueWide, allHosts, assigned, ...scope} = organizerScope(
    delegation.organizerIds, allowedActions, delegation.hostScope);
  const organizerIds = assigned ?
    await assignedSalesAccountIds(deps.db, employeeUid) : scope.organizerIds;
  const fieldIds = fieldScope(delegation.fieldIds);
  return {
    principal: {uid: employeeUid, roles, clientId, clientAuthUid: clientUid,
      delegationId,
      organizerIds, allowedActions, fieldIds, readEndpoints: false,
      ...(queueWide ? {queueWide} : {}),
      ...(allHosts ? {allHosts} : {}),
      ...(assigned ? {assignedHosts: true} : {}),
    },
    perMinute: positiveInteger(delegation.maxRequestsPerMinute, 60),
    perDay: positiveInteger(delegation.maxRequestsPerDay, 1000),
  };
}

export async function chargeBudget(db: FirebaseFirestore.Firestore,
  principal: Pick<AssistantPrincipal, "clientId" | "delegationId">,
  limits: {perMinute: number; perDay: number},
  now: Date): Promise<void> {
  const digest = createHash("sha256")
    .update(`${principal.clientId}:${principal.delegationId}`)
    .digest("hex").slice(0, 40);
  const minute = Math.floor(now.getTime() / 60_000);
  const day = now.toISOString().slice(0, 10);
  const refs = [
    db.collection("assistantGatewayBudgets").doc(`${digest}_m_${minute}`),
    db.collection("assistantGatewayBudgets").doc(`${digest}_d_${day}`),
  ];
  await db.runTransaction(async (tx) => {
    const snapshots = await Promise.all(refs.map((ref) => tx.get(ref)));
    if (snapshots.some((snap, index) =>
      (snap.data()?.count ?? 0) >=
      (index === 0 ? limits.perMinute : limits.perDay))) {
      throw new GatewayError(429, "Delegation budget reached.",
        "budget_reached", "Wait a minute. If it still refuses, the day's " +
        "budget is used up and opens again at midnight UTC.");
    }
    refs.forEach((ref, index) => tx.set(ref, {
      schemaVersion: 1, classification: "sales_private",
      budgetId: ref.id, windowKind: index === 0 ? "minute" : "day",
      count: (snapshots[index].data()?.count ?? 0) + 1,
      expiresAt: admin.firestore.Timestamp.fromMillis(now.getTime() +
        (index === 0 ? 120_000 : 172_800_000)),
    }));
  });
}

/**
 * Runs one Sales action and logs it before the answer leaves, whichever way
 * the assistant called it. Callers charge the budget first, so a refused
 * assistant that keeps calling can't fill the log.
 */
export async function runLogged<T>(deps: Pick<AssistantGatewayDeps,
  "db" | "now">, principal: AssistantPrincipal, action: string,
run: () => Promise<T>): Promise<T> {
  let outcome: ActivityOutcome = "failed";
  try {
    const result = await run();
    outcome = (READ_ACTIONS as readonly string[]).includes(action) ?
      "done" : "saved";
    return result;
  } catch (error) {
    if (error instanceof GatewayError || (error instanceof HttpsError &&
        error.code !== "internal")) outcome = "refused";
    throw error;
  } finally {
    await recordDoorActivity(deps, SALES_OAUTH_DOOR, {
      connectionId: principal.clientId, organizerId: null,
      memberUid: principal.uid, action, scope: permissionOf(action),
      outcome, people: 0, files: 0});
  }
}

/** Versioned HTTP adapter sharing the Admin sales services. */
export function createSalesAssistantGateway(deps: AssistantGatewayDeps) {
  return async (req: Request, res: Response): Promise<void> => {
    res.set("Cache-Control", "no-store");
    res.set("X-Content-Type-Options", "nosniff");
    try {
      if (req.method === "GET" && req.path === "/v1/openapi.json") {
        res.status(200).json(SALES_ASSISTANT_OPENAPI);
        return;
      }
      if (req.path.startsWith("/v1/delegations") ||
          req.path.startsWith("/v1/clients/") ||
          req.path.startsWith("/v1/management/receipts/")) {
        if (req.method !== "GET" && !req.is("application/json")) {
          throw new GatewayError(415, "JSON required.");
        }
        res.status(200).json({schemaVersion: 1,
          result: await manageDelegation(req, deps)});
        return;
      }
      if (req.method !== "POST" ||
          !/^\/v1\/actions\/[a-z]+\.[A-Za-z]+$/u.test(req.path)) {
        throw new GatewayError(404, "Unknown endpoint.");
      }
      const action = req.path.slice("/v1/actions/".length);
      if (!ASSISTANT_ACTIONS.includes(action)) {
        throw new GatewayError(404, "Unknown action.");
      }
      if (!req.is("application/json")) {
        throw new GatewayError(415, "JSON required.");
      }
      const payload = object(req.body);
      const scope = await principalFor(req, deps, action);
      const authorization = createSalesAssistantAuthorization(
        deps, token(req.headers.authorization, "Bearer "));
      await chargeBudget(deps.db, scope.principal, scope, deps.now());
      const isRead = READ_ACTIONS.includes(
        action as typeof READ_ACTIONS[number]);
      const result = await runLogged(deps, scope.principal, action,
        async () => {
          assertPayload(action, payload, scope.principal);
          if (!isRead) {
            assertNoPlaceholder(payload);
            return salesAnswer(action, await deps.executeAction(deps.db,
              scope.principal, action, payload, deps.now(), authorization));
          }
          const answer = await deps.executeRead(deps.db, scope.principal,
            action, payload, authorization);
          await authorization.authorizeRead(deps.db, scope.principal, action,
            typeof payload.organizerId === "string" ?
              payload.organizerId : null);
          return salesAnswer(action, answer);
        });
      res.status(200).json({schemaVersion: 1, asOf: deps.now().toISOString(),
        result});
    } catch (error) {
      const {status, code, message, remedy} = assistantFailure(error);
      res.status(status).json({error: message, code, remedy});
    }
  };
}
