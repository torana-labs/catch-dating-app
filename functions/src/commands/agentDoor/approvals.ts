import {createHash, randomBytes} from "node:crypto";
import {Timestamp} from "firebase-admin/firestore";
import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import {clientBlocked, OAuthError, type OAuthDeps} from
  "../../platform/agentAccess/oauth";
import {AGENT_COMMAND_TOOLS} from "../../shared/generated/agentCommandTools";
import type {CommandSummary} from "../envelope";
import {requireLiveOrganizer, type AccountOf} from "./access";
import {recordActivity} from "./activity";
import {canonical} from "./canonical";
import {AGENT_OAUTH_DOOR, agentSubject} from "./door";
import type {CommandHandler} from "./mcp";
import {AgentDoorRefusal} from "./refusal";

// Pending approvals (README.md, What a person does). An agent may preview a
// command that reaches guests, and ask for it, but only the team member who
// connected the agent can carry it out: on our own screens, signed in,
// against the exact preview they were shown. What runs is the command's own
// handler with that preview's hash, so a guest list or an event that changed
// since stops it, and the person reviews the new preview.

export const AGENT_APPROVALS = "agentApprovals";
export const APPROVAL_HOURS = 24;
const PENDING_LIMIT = 20;
const KEEP_MS = 30 * 24 * 60 * 60 * 1000;
const APPROVE_MS = APPROVAL_HOURS * 60 * 60 * 1000;
/** Longer than decideAgentApproval may run, so a dead attempt frees itself. */
const ATTEMPT_MS = 150 * 1000;

type Data = Record<string, unknown>;

/**
 * pending: waiting for the person. approving: they approved and the command
 * is running, or stopped partway and may be tried again. expired is worked
 * out from approveBy, never stored.
 */
export type ApprovalStatus = "pending" | "approving" | "approved" |
  "declined" | "expired";

export interface ApprovalView {
  approvalId: string;
  organizerId: string;
  agentName: string;
  commandId: string;
  status: ApprovalStatus;
  previewHash: string;
  summary: CommandSummary;
  requestedAt: string;
  approveBy: string;
}

const millis = (value: unknown): number =>
  value instanceof Timestamp ? value.toMillis() : 0;

function statusOf(data: Data, now: Date): ApprovalStatus {
  const stored = data.status as ApprovalStatus;
  return stored === "pending" && millis(data.approveBy) <= now.getTime() ?
    "expired" : stored;
}

function viewOf(data: Data, now: Date): ApprovalView {
  return {approvalId: String(data.approvalId),
    organizerId: String(data.organizerId), agentName: String(data.agentName),
    commandId: String(data.commandId), status: statusOf(data, now),
    previewHash: String(data.previewHash),
    summary: data.summary as CommandSummary,
    requestedAt: new Date(millis(data.createdAt)).toISOString(),
    approveBy: new Date(millis(data.approveBy)).toISOString()};
}

const collection = (deps: OAuthDeps) => deps.db.collection(AGENT_APPROVALS);

/**
 * Stores what the agent asked for. Asking again for the same thing while it
 * still waits refreshes that request, so it never waits twice. One a person
 * already approved but that hasn't finished is returned as it is: a second
 * request could reach the same guests again.
 */
export async function askForApproval(deps: OAuthDeps, params: {
  connectionId: string; oauthClientId: string; organizerId: string;
  memberUid: string; commandId: string; input: Data; previewHash: string;
  summary: CommandSummary}): Promise<{view: ApprovalView; isNew: boolean}> {
  const now = deps.now();
  const inputHash = createHash("sha256").update(params.commandId)
    .update("\u0000").update(canonical(params.input)).digest("hex");
  const client = (await deps.db.collection(AGENT_OAUTH_DOOR.collections.clients)
    .doc(params.oauthClientId).get()).data();
  const approvalId = `ap_${randomBytes(18).toString("base64url")}`;
  /* firestore-index: agentApprovals (
    connectionId:ASCENDING, status:ASCENDING, approveBy:ASCENDING) */
  const waiting = collection(deps)
    .where("connectionId", "==", params.connectionId)
    .where("status", "in", ["pending", "approving"])
    .where("approveBy", ">", Timestamp.fromDate(now))
    .orderBy("approveBy").limit(PENDING_LIMIT);
  return deps.db.runTransaction(async (tx) => {
    const open = (await tx.get(waiting)).docs;
    const same = open.find((doc) => doc.data().inputHash === inputHash);
    if (same?.data().status === "approving") {
      return {view: viewOf(same.data(), now), isNew: false};
    }
    if (!same && open.length >= PENDING_LIMIT) {
      throw new AgentDoorRefusal(`${PENDING_LIMIT} requests already wait for ` +
        "approval. Ask the person to answer some first.");
    }
    const ref = same?.ref ?? collection(deps).doc(approvalId);
    const doc = {schemaVersion: 1,
      classification: AGENT_OAUTH_DOOR.classification, approvalId: ref.id,
      connectionId: params.connectionId, organizerId: params.organizerId,
      memberUid: params.memberUid,
      agentName: String(client?.clientName ?? "") || "Unnamed agent",
      commandId: params.commandId, input: params.input, inputHash,
      previewHash: params.previewHash, summary: params.summary,
      status: "pending", createdAt: Timestamp.fromDate(now),
      approveBy: Timestamp.fromMillis(now.getTime() + APPROVE_MS),
      decidedAt: null, attemptId: null, attemptAt: null,
      expiresAt: Timestamp.fromMillis(now.getTime() + KEEP_MS)};
    tx.set(ref, doc);
    return {view: viewOf(doc, now), isNew: !same};
  });
}

/** What became of the agent's own requests, newest first. */
export async function approvalsOf(deps: OAuthDeps, connectionId: string):
  Promise<ApprovalView[]> {
  /* firestore-index: agentApprovals (
    connectionId:ASCENDING, createdAt:DESCENDING) */
  const found = await collection(deps)
    .where("connectionId", "==", connectionId)
    .orderBy("createdAt", "desc").limit(PENDING_LIMIT).get();
  return found.docs.map((doc) => viewOf(doc.data(), deps.now()));
}

/** Requests waiting for this person, across the organizers they manage. */
export async function listAgentApprovals(deps: OAuthDeps, uid: string):
  Promise<{approvals: ApprovalView[]}> {
  /* firestore-index: agentApprovals (
    memberUid:ASCENDING, status:ASCENDING, approveBy:ASCENDING) */
  const open = ["pending", "approving"].map((status) => collection(deps)
    .where("memberUid", "==", uid).where("status", "==", status)
    .where("approveBy", ">", Timestamp.fromDate(deps.now()))
    .orderBy("approveBy").limit(50).get());
  const docs = (await Promise.all(open)).flatMap((page) => page.docs)
    .map((doc) => doc.data());
  // What an agent can't do any more can't be approved, so it isn't shown.
  const held = new Map(await Promise.all([...new Set(docs.map((data) =>
    String(data.connectionId)))].map(async (id) =>
    [id, await scopesHeld(deps, id)] as const)));
  return {approvals: docs.filter((data) =>
    held.get(String(data.connectionId))?.has(scopeOf(data)))
    .map((data) => viewOf(data, deps.now()))
    .sort((a, b) => b.requestedAt.localeCompare(a.requestedAt))};
}

/** The scope a request needs, by the command it asks for. */
const scopeOf = (data: Data): string => AGENT_COMMAND_TOOLS.find((tool) =>
  tool.commandId === data.commandId)?.scope ?? "";

/**
 * What the agent that asked may still do: the scopes on the one refresh token
 * that still works, as in connections.ts. None once it is disconnected or
 * its app is blocked.
 */
async function scopesHeld(deps: OAuthDeps, connectionId: string):
  Promise<ReadonlySet<string>> {
  const live = await deps.db.collection(AGENT_OAUTH_DOOR.collections.grants)
    .where("familyId", "==", connectionId).where("kind", "==", "refresh")
    .where("revoked", "==", false).where("used", "==", false).limit(10).get();
  const grant = live.docs.map((doc) => doc.data()).find((data) =>
    millis(data.expiresAt) > deps.now().getTime());
  if (!grant || await clientBlocked(deps, AGENT_OAUTH_DOOR,
    grant.oauthClientId)) return new Set();
  return new Set((agentSubject(grant)?.scope ?? "").split(" "));
}

export interface DecideDeps extends OAuthDeps {
  accountOf: AccountOf;
  handlers: Readonly<Record<string, CommandHandler>>;
}

export type DecisionResult =
  {status: "approved" | "declined"; approval: ApprovalView} |
  /** Something changed since the preview: here is the new one to review. */
  {status: "changed"; approval: ApprovalView};

/** Codes a command refuses with before it has sent anything. */
const REFUSED = ["failed-precondition", "invalid-argument", "not-found",
  "permission-denied", "resource-exhausted", "already-exists"];
/** Refusals of a send that already started, so it can't wait again. */
const STARTED = ["send_unfinished", "send_in_progress"];

/** The command's own reasons, for the person who approved it. */
const refused = ({headline, lines}: CommandSummary) => new HttpsError(
  "failed-precondition", [headline, ...lines].join(" "),
  {reason: "command_refused"});

const gone = () => new OAuthError(404, "not_found",
  "This request isn't waiting for your approval any more.");

/**
 * The person's answer. `request` is their own signed-in call: the command
 * runs as them, and `previewHash` names the preview they were looking at.
 */
export async function decideAgentApproval(deps: DecideDeps,
  request: CallableRequest<unknown>, uid: string, input: {approvalId: string;
    decision: "approve" | "decline"; previewHash: string;
    surface: "website" | "catch_host"}): Promise<DecisionResult> {
  const ref = collection(deps).doc(input.approvalId);
  const now = deps.now();
  const seen = (await ref.get()).data();
  // One answer for a request that never was, is someone else's or is over.
  if (!seen || seen.memberUid !== uid ||
      !["pending", "approving"].includes(statusOf(seen, now)) ||
      millis(seen.approveBy) <= now.getTime()) throw gone();
  if (input.decision === "approve") {
    await requireLiveOrganizer(deps.db, String(seen.organizerId), uid)
      .catch((error) => {
        throw error instanceof AgentDoorRefusal ? gone() : error;
      });
    if (!(await scopesHeld(deps, String(seen.connectionId)))
      .has(scopeOf(seen)) || (await deps.accountOf(uid)).disabled) throw gone();
  }
  const attemptId = randomBytes(12).toString("base64url");
  const claimed = await deps.db.runTransaction(async (tx) => {
    const data = (await tx.get(ref)).data();
    if (!data) throw gone();
    const status = statusOf(data, now);
    if (input.decision === "decline") {
      if (status === "approving") {
        throw new OAuthError(409, "invalid_request",
          "You approved this already. Try approving again to finish it.");
      }
      if (status !== "pending") throw gone();
      tx.update(ref, {status: "declined",
        decidedAt: Timestamp.fromDate(now)});
      return {...data, status: "declined"} as Data;
    }
    if (status !== "pending" && status !== "approving") throw gone();
    if (data.previewHash !== input.previewHash) return data;
    // One attempt at a time, so what follows never races another one.
    if (status === "approving" &&
        millis(data.attemptAt) + ATTEMPT_MS > now.getTime()) {
      throw new HttpsError("aborted", "This is already being sent. Check " +
        "again in a few minutes.", {reason: "send_in_progress"});
    }
    // Finishing a stopped attempt gets its own 24 hours.
    const attempt = {status: "approving", attemptId,
      attemptAt: Timestamp.fromDate(now), approveBy: Timestamp.fromMillis(
        Math.max(millis(data.approveBy), now.getTime() + APPROVE_MS))};
    tx.update(ref, attempt);
    return {...data, ...attempt, first: status === "pending"} as Data;
  });
  if (claimed.status === "declined") {
    await record(deps, claimed, "declined");
    return {status: "declined", approval: viewOf(claimed, now)};
  }
  // The agent refreshed the request after this person opened it.
  if (claimed.previewHash !== input.previewHash) {
    return {status: "changed", approval: viewOf(claimed, now)};
  }
  const tool = AGENT_COMMAND_TOOLS.find((candidate) =>
    candidate.commandId === claimed.commandId);
  const handler = tool && deps.handlers[tool.callable];
  if (!handler) throw new Error(`No handler for ${claimed.commandId}.`);
  const call = (payload: Data) => handler({...request, data: {
    idempotencyKey: claimed.approvalId, surface: input.surface,
    input: claimed.input, ...payload}} as CallableRequest<unknown>) as
    Promise<Data>;
  // Ends this attempt, unless a later one took over.
  const endAttempt = (patch: Data) => deps.db.runTransaction(async (tx) => {
    if ((await tx.get(ref)).data()?.attemptId === attemptId) {
      tx.update(ref, {attemptId: null, attemptAt: null, ...patch});
    }
  });
  // Back to waiting: only when the command says nothing was sent.
  const reopen = (patch: Data = {}) => endAttempt({status: "pending",
    approveBy: seen.approveBy, ...patch});
  let outcome: CommandSummary;
  try {
    const response = await call({mode: "apply", confirm: {
      commandId: claimed.commandId, previewHash: claimed.previewHash}});
    if (response.status !== "applied" && response.status !== "replayed") {
      await reopen();
      throw refused(response.summary as CommandSummary);
    }
    outcome = response.summary as CommandSummary;
  } catch (error) {
    if (!(error instanceof HttpsError)) {
      await endAttempt({});
      throw error;
    }
    const reason = (error.details as {reason?: string} | undefined)?.reason;
    if (reason === "changed_since_preview") {
      const fresh = await call({mode: "preview"});
      if (fresh.status !== "previewed") {
        await reopen();
        throw refused(fresh.summary as CommandSummary);
      }
      const patch = {previewHash: fresh.previewHash, summary: fresh.summary};
      await reopen(patch);
      return {status: "changed", approval: viewOf({...claimed, ...patch,
        status: "pending", approveBy: seen.approveBy}, now)};
    }
    // A refusal proves nothing was sent only on the first attempt. Later it
    // may come before the command looks at what an earlier attempt sent.
    if (claimed.first && REFUSED.includes(error.code) &&
        !STARTED.includes(reason ?? "")) await reopen();
    else await endAttempt({});
    throw error;
  }
  const done = {status: "approved", decidedAt: Timestamp.fromDate(now),
    attemptId: null, attemptAt: null};
  await ref.update(done);
  await record(deps, claimed, "approved");
  // What happened, in the command's words, in place of what would happen.
  return {status: "approved",
    approval: viewOf({...claimed, ...done, summary: outcome}, now)};
}

async function record(deps: OAuthDeps, data: Data,
  outcome: "approved" | "declined"): Promise<void> {
  await recordActivity(deps, {connectionId: String(data.connectionId),
    organizerId: String(data.organizerId), memberUid: String(data.memberUid),
    action: String(data.commandId), scope: scopeOf(data), outcome,
    people: 0, files: 0});
}
