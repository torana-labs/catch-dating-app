import {createHash} from "node:crypto";
import {Timestamp} from "firebase-admin/firestore";
import {
  AGENT_APPROVALS, approvalRef, closeApproval, isWaiting, storeApproval,
  viewOf,
} from "../../../platform/agentAccess/approvals";
import {canonical} from "../../../platform/agentAccess/canonical";
import {adminRolesFromToken} from "../../../platform/access/adminAuth";
import {createAdminAuditLogInTransaction} from "../../../platform/access/adminAudit";
import {readPendingConnection} from "../../../platform/agentAccess/oauth";
import {
  accessPermissions, accessScope, adminPermissionsOf, assistantAuthUid,
  assistantClientId, latestDelegation, namedOrganizers, type AccessRequest,
} from "../../../domain/sales/salesAssistant/access";
import {
  changeAssistantAccess, connectedApp, renewAssistantConnection,
  revokeAssistantConnection,
} from "../../../domain/sales/salesAssistant/connections";
import {
  accessChanged, decideConnectionRequest, isOwner, OAuthError, prepareAccess,
  SALES_OAUTH_DOOR, type ConnectionDecision, type ConnectionDecisionDeps,
  type StaffCaller,
} from "../../../domain/sales/salesAssistant/oauth";
import {ADMIN_AGENT_PERMISSIONS} from
  "../../../platform/generated/adminActionCatalog";
import type {AdminApprovalView, AdminDecision} from "./approvals";
import type {RequestRow} from "./preview";

// A staff member asks the Owner to let an assistant act for them (README.md,
// Who an agent acts as). The request waits beside the ones assistants make,
// for any Owner. Approving creates the assistant's account and its access in
// one transaction, so there is nothing to resume: it either happened or not.

/** The command a connection request is stored under. */
export const CONNECT = "assistants.connect";
const WAITING_LIMIT = 5;
const PAGE = 50;

const SALES_TITLES: Record<string, string> = {
  send: "Send approved messages", draft: "Draft messages",
  demo: "Prepare demos", records: "Read and update Sales records",
};

interface ConnectInput {
  clientId: string;
  /** Whether approving creates the account. */
  isNew: boolean;
  /** The access the person saw, which the new one replaces. */
  delegationId: string | null;
  access: Required<AccessRequest>;
}

type Data = Record<string, unknown>;

const sha = (value: string) => createHash("sha256").update(value);
const millis = (value: unknown): number =>
  value instanceof Timestamp ? value.toMillis() : 0;

const gone = () => new OAuthError(404, "not_found",
  "This request isn't waiting for your approval any more.");

/** Stores what a staff member's assistant would get, for the Owner. */
async function askOwner(deps: ConnectionDecisionDeps, uid: string,
  ask: {clientId: string; clientName: string; isNew: boolean;
    delegationId: string | null; access: AccessRequest}): Promise<void> {
  const person = await deps.getUser(uid);
  // Refused now, so the Owner never sees something that can't be approved.
  const scope = accessScope(ask.access,
    adminRolesFromToken(person.customClaims));
  if ("problem" in scope) {
    throw new OAuthError(400, "invalid_request", scope.problem);
  }
  const input: ConnectInput = {clientId: ask.clientId, isNew: ask.isNew,
    delegationId: ask.delegationId, access: {
      permissions: ask.access.permissions,
      adminPermissions: scope.adminPermissions,
      organizerIds: scope.organizerIds}};
  const inputHash = sha(canonical(input)).digest("hex");
  // One per assistant: asking again replaces what waits.
  const approvalId = `ap_${sha(`${CONNECT}:${uid}:${ask.clientId}`)
    .digest("base64url").slice(0, 24)}`;
  const waiting = waitingOf(deps, uid);
  await deps.db.runTransaction(async (tx) => {
    const open = (await tx.get(waiting)).docs.filter((doc) =>
      doc.data().commandId === CONNECT && doc.id !== approvalId);
    if (open.length >= WAITING_LIMIT) {
      throw new OAuthError(429, "invalid_request",
        `${WAITING_LIMIT} of your assistants already wait for the Owner.`);
    }
    storeApproval(tx, deps, SALES_OAUTH_DOOR, approvalId, {
      connectionId: ask.clientId, organizerId: null, memberUid: uid,
      agentName: ask.clientName, commandId: CONNECT, input: {...input},
      inputHash, previewHash: inputHash,
      summary: {headline: "Let an assistant act for a staff member",
        lines: []}});
  });
}

/* firestore-index: agentApprovals (
  memberUid:ASCENDING, status:ASCENDING, approveBy:ASCENDING) */
const waitingOf = (deps: Pick<ConnectionDecisionDeps, "db" | "now">,
  uid: string) => deps.db.collection(AGENT_APPROVALS)
  .where("memberUid", "==", uid).where("status", "==", "pending")
  .where("approveBy", ">", Timestamp.fromDate(deps.now()))
  .orderBy("approveBy").limit(PAGE);

/** The caller's own assistants that still wait for the Owner. */
export async function waitingConnections(
  deps: Pick<ConnectionDecisionDeps, "db" | "now">, uid: string):
  Promise<Array<{approvalId: string; agentName: string;
    requestedAt: string}>> {
  return (await waitingOf(deps, uid).get()).docs.map((doc) => doc.data())
    .filter((data) => data.commandId === CONNECT)
    .map((data) => ({approvalId: String(data.approvalId),
      agentName: String(data.agentName),
      requestedAt: new Date(millis(data.createdAt)).toISOString()}));
}

/** What the Owner would allow, one row per area. */
async function rowsFor(db: FirebaseFirestore.Firestore, input: ConnectInput,
  roles: readonly string[]): Promise<RequestRow[]> {
  const areas = new Map<string, string[]>();
  const add = (area: string, title: string) =>
    areas.set(area, [...areas.get(area) ?? [], title]);
  for (const id of input.access.permissions) {
    add("Sales", SALES_TITLES[id] ?? id);
  }
  for (const permission of ADMIN_AGENT_PERMISSIONS) {
    if (input.access.adminPermissions.includes(permission.id)) {
      add(permission.area, permission.title);
    }
  }
  const scope = accessScope(input.access, roles);
  const hostScope = "problem" in scope ? null : scope.hostScope;
  const named = await namedOrganizers(db, {...input.access});
  const hosts = hostScope === "all" ? "Every host in Sales" :
    hostScope === "assigned" ? "Only the ones assigned to them" :
      named.map(({name, organizerId}) => name ?? organizerId).join(", ");
  return [{label: "Their roles", value: roles.join(", ") || "None"},
    ...[...areas].map(([label, titles]) =>
      ({label, value: titles.join("; ")})),
    ...(input.access.permissions.length ?
      [{label: "Sales hosts", value: hosts || "None"}] : []),
    {label: "Lasts", value: "90 days"},
    {label: "Account", value: input.isNew ? "A new assistant" :
      input.clientId}];
}

async function ownerView(deps: ConnectionDecisionDeps, data: Data):
  Promise<AdminApprovalView> {
  const person = await deps.getUser(String(data.memberUid));
  const view = viewOf(data, deps.now());
  const name = person.displayName || person.email || view.approvalId;
  return {...view, permission: "Connect an assistant",
    guiPath: "/settings/assistants",
    summary: {headline: `Let ${view.agentName} act for ${name}`.slice(0, 200),
      lines: ["It could do only what is listed here, within their roles."]},
    rows: await rowsFor(deps.db, data.input as ConnectInput,
      adminRolesFromToken(person.customClaims))};
}

/** Staff members' assistants that wait for an Owner. */
export async function listConnectRequests(deps: ConnectionDecisionDeps):
  Promise<AdminApprovalView[]> {
  /* firestore-index: agentApprovals (
    commandId:ASCENDING, status:ASCENDING, approveBy:ASCENDING) */
  const waiting = await deps.db.collection(AGENT_APPROVALS)
    .where("commandId", "==", CONNECT).where("status", "==", "pending")
    .where("approveBy", ">", Timestamp.fromDate(deps.now()))
    .orderBy("approveBy").limit(PAGE).get();
  return Promise.all(waiting.docs.map((doc) => ownerView(deps, doc.data())));
}

/** Whether this request is a staff member's, for the Owner to answer. */
export async function isConnectRequest(
  deps: Pick<ConnectionDecisionDeps, "db">, approvalId: string):
  Promise<boolean> {
  return (await approvalRef(deps.db, approvalId).get())
    .data()?.commandId === CONNECT;
}

/** The Owner's answer. Approving gives the access exactly as it was shown. */
export async function decideConnectRequest(deps: ConnectionDecisionDeps,
  ownerUid: string, answer: {approvalId: string;
    decision: "approve" | "decline"; previewHash: string}):
  Promise<AdminDecision> {
  const ref = approvalRef(deps.db, answer.approvalId);
  const seen = (await ref.get()).data();
  if (seen?.commandId !== CONNECT) throw gone();
  const {clientId, isNew} = seen.input as ConnectInput;
  if (answer.decision === "approve" && isNew) {
    // Powerless until the transaction below, which a retry can repeat.
    await deps.ensureAccount(assistantAuthUid(clientId),
      String(seen.agentName));
  }
  const decided = await deps.db.runTransaction(async (tx) => {
    const data = (await tx.get(ref)).data();
    if (!isWaiting(data, deps.now()) || data.commandId !== CONNECT) {
      throw gone();
    }
    // The person asked again after the Owner opened this.
    if (data.previewHash !== answer.previewHash) return data;
    if (answer.decision === "approve") {
      const input = data.input as ConnectInput;
      const actorUid = String(data.memberUid);
      const issue = await prepareAccess(tx, deps, {ownerUid, actorUid,
        clientId: input.clientId, isNew: input.isNew, access: input.access,
        replaces: input.delegationId, requestId: ref.id,
        delegationId: `access-${sha(`${ref.id}:${millis(data.createdAt)}`)
          .digest("hex").slice(0, 24)}`,
        auditAction: "assistant.connections.approve"});
      // Reads end here.
      issue();
    } else {
      createAdminAuditLogInTransaction(tx, deps.db,
        {uid: ownerUid, roles: ["adminOwner"]}, {
          action: "assistant.connections.decline", targetPath: ref.path,
          requestId: ref.id, before: {status: "pending"},
          after: {status: "declined", source: "adminAgentDoor"},
        }, {docId: `assistant_decline_${ref.id}_${millis(data.createdAt)}`});
    }
    return {...data, ...closeApproval(tx, deps, ref.id,
      answer.decision === "approve" ? "approved" : "declined")};
  });
  const approval = await ownerView(deps, decided);
  if (decided.status === "pending") return {status: "changed", approval};
  if (decided.status === "declined") return {status: "declined", approval};
  return {status: "approved", approval: {...approval, summary: {
    headline: `Done: ${approval.summary.headline}`.slice(0, 200),
    lines: ["They can now start the connection again from the app."]}}};
}

/** The access a delegation gives, as the consent screen would send it. */
function accessOf(delegation: Data): AccessRequest {
  const actions = delegation.allowedActions as string[];
  return {adminPermissions: adminPermissionsOf(delegation),
    permissions: accessPermissions(actions,
      delegation.hostScope === "assigned" ? "assigned" : "named").permissions,
    organizerIds: delegation.organizerIds as string[]};
}

const sameItems = (a: readonly string[], b: readonly string[]) =>
  a.length === b.length && a.every((item) => b.includes(item));

/**
 * The access to ask for when a staff member renews. An older delegation may
 * hold something today's choices can't say, such as only the outreach queue.
 * Asking for the nearest choice would widen it, so the person picks instead.
 */
function renewedAccess(delegation: Data, roles: readonly string[]):
  AccessRequest {
  const access = accessOf(delegation);
  const scope = accessScope(access, roles);
  if ("problem" in scope ||
      scope.hostScope !== (delegation.hostScope ?? "named") ||
      !sameItems(scope.organizerIds, delegation.organizerIds as string[]) ||
      !sameItems(scope.allowedActions,
        delegation.allowedActions as string[])) {
    throw new OAuthError(409, "invalid_request", "This assistant's access " +
      "can't be renewed as it is. Choose Change access instead.");
  }
  return access;
}

/** An assistant that acts for this person, with its last access. */
async function ownDelegation(deps: ConnectionDecisionDeps, uid: string,
  clientId: string) {
  const last = await latestDelegation(deps.db, clientId);
  if (last?.data.actorUid !== uid) {
    throw new OAuthError(404, "not_found", "Assistant not found.");
  }
  return last;
}

/**
 * A staff member's answer to a connecting app. Theirs is enough to use an
 * assistant they already have, or to refuse. New or wider access waits for
 * the Owner, and the person starts the connection again after that.
 */
export async function answerConnection(deps: ConnectionDecisionDeps,
  caller: StaffCaller, input: ConnectionDecision):
  Promise<{redirectUrl: string | null; askedOwner: boolean}> {
  const {access, clientId, decision, requestId} = input;
  if (isOwner(caller) || decision === "deny" || !access) {
    return {...await decideConnectionRequest(deps, caller, input),
      askedOwner: false};
  }
  const {clientName} = await readPendingConnection(deps, SALES_OAUTH_DOOR,
    requestId);
  await askOwner(deps, caller.uid, {access, clientName, isNew: !clientId,
    clientId: clientId ?? assistantClientId(clientName, requestId),
    delegationId: clientId ?
      (await ownDelegation(deps, caller.uid, clientId)).id : null});
  return {redirectUrl: null, askedOwner: true};
}

/** Renews, changes or ends an assistant's access, or asks the Owner to. */
export async function updateAssistant(deps: ConnectionDecisionDeps,
  caller: StaffCaller, input: {clientId: string;
    decision: "renew" | "change" | "revoke"; delegationId?: string;
    access?: AccessRequest}):
  Promise<{expiresAt: string | null; askedOwner: boolean}> {
  const {access, clientId, decision, delegationId} = input;
  if (decision === "revoke") {
    return {...await revokeAssistantConnection(deps, caller, {clientId}),
      askedOwner: false};
  }
  if (decision === "change" && !access) {
    throw new OAuthError(400, "invalid_request",
      "Choose what this assistant may do.");
  }
  if (decision === "renew" && !delegationId) {
    throw new OAuthError(400, "invalid_request", "Name the access to renew.");
  }
  if (isOwner(caller)) {
    const result = access && decision === "change" ?
      await changeAssistantAccess(deps, caller,
        {clientId, delegationId: delegationId ?? null, access}) :
      await renewAssistantConnection(deps, caller.uid,
        {clientId, delegationId: String(delegationId)});
    return {...result, askedOwner: false};
  }
  const seen = await ownDelegation(deps, caller.uid, clientId);
  if (seen.id !== delegationId) throw accessChanged();
  const app = await connectedApp(deps.db, clientId, deps.now());
  await askOwner(deps, caller.uid, {clientId, isNew: false,
    clientName: app?.name ?? clientId, delegationId: seen.id,
    access: decision === "change" && access ? access :
      renewedAccess(seen.data, caller.roles)});
  return {expiresAt: null, askedOwner: true};
}
