import {createHash, randomBytes} from "node:crypto";
import {Timestamp} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import {canonical} from "./canonical";
import {OAuthError, type OAuthDeps, type OAuthDoor} from "./oauth";
import {randomId} from "../records/randomId";

// Pending approvals, shared by every agent door (README.md, Approvals). An
// agent may prepare something it can't do itself. Only the person it acts
// for can carry it out: on our own screens, signed in, against the exact
// preview they were shown. The door says what a preview is and what carrying
// it out means; a preview that no longer matches stops it, and the person
// reviews the new one.

export const AGENT_APPROVALS = "agentApprovals";
export const APPROVAL_HOURS = 24;
export const PENDING_LIMIT = 20;
const KEEP_MS = 30 * 24 * 60 * 60 * 1000;
const APPROVE_MS = APPROVAL_HOURS * 60 * 60 * 1000;
/** Longer than an approving Function may run: a dead attempt frees itself. */
const ATTEMPT_MS = 330 * 1000;

type Data = Record<string, unknown>;

/** What a person reads before they answer. */
export interface ApprovalSummary {
  headline: string;
  lines: string[];
}

/** A door's part: whose requests these are, and what its agents still hold. */
export interface ApprovalDoor {
  oauth: OAuthDoor;
  /** Whether requests name an organizer, as the organizer door's do. */
  forOrganizers: boolean;
  /** The permission a request needs, by the command it asks for. */
  permissionOf(commandId: string): string;
  /** What the agent that asked may still do; nothing once it is cut off. */
  permissionsHeld(deps: OAuthDeps, connectionId: string):
    Promise<ReadonlySet<string>>;
  /** The event whose whole plan a request would approve, if it is one. */
  eventOf?(request: Data): string | undefined;
  /** Logs the answer beside the agent's calls (activity.ts). */
  record(deps: OAuthDeps, request: Data, outcome: "approved" | "declined"):
    Promise<void>;
}

/**
 * pending: waiting for the person. approving: they approved and the command
 * is running, or stopped partway and may be tried again. expired is worked
 * out from approveBy, never stored.
 */
export type ApprovalStatus = "pending" | "approving" | "approved" |
  "declined" | "expired";

export interface ApprovalView {
  approvalId: string;
  organizerId: string | null;
  agentName: string;
  commandId: string;
  status: ApprovalStatus;
  previewHash: string;
  summary: ApprovalSummary;
  /** The event whose whole plan this would approve; the organizer door's. */
  eventId?: string;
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

export function viewOf(data: Data, now: Date, door?: ApprovalDoor):
  ApprovalView {
  const eventId = door?.eventOf?.(data);
  return {approvalId: String(data.approvalId),
    organizerId: data.organizerId as string | null,
    agentName: String(data.agentName),
    commandId: String(data.commandId), status: statusOf(data, now),
    previewHash: String(data.previewHash),
    summary: data.summary as ApprovalSummary, ...(eventId ? {eventId} : {}),
    requestedAt: new Date(millis(data.createdAt)).toISOString(),
    approveBy: new Date(millis(data.approveBy)).toISOString()};
}

/** Both doors' requests share the collection, so a page holds spares. */
const WAITING_SCAN = 200;

const collection = (deps: OAuthDeps) => deps.db.collection(AGENT_APPROVALS);

/** A request as it is stored, waiting for its person. */
function pendingApproval(door: ApprovalDoor["oauth"], approvalId: string,
  params: Omit<ApprovalRequest, "oauthClientId"> & {agentName: string;
    inputHash: string}, now: Date): Data {
  return {schemaVersion: 1, classification: door.classification, approvalId,
    connectionId: params.connectionId, organizerId: params.organizerId,
    memberUid: params.memberUid, agentName: params.agentName,
    commandId: params.commandId, input: params.input,
    inputHash: params.inputHash, previewHash: params.previewHash,
    summary: params.summary, status: "pending",
    createdAt: Timestamp.fromDate(now),
    approveBy: Timestamp.fromMillis(now.getTime() + APPROVE_MS),
    decidedAt: null, attemptId: null, attemptAt: null,
    expiresAt: Timestamp.fromMillis(now.getTime() + KEEP_MS)};
}

export const approvalRef = (db: FirebaseFirestore.Firestore,
  approvalId: string) => db.collection(AGENT_APPROVALS).doc(approvalId);

/** Whether a request still waits for an answer. */
export const isWaiting = (data: Data | undefined, now: Date): data is Data =>
  data !== undefined && statusOf(data, now) === "pending";

/**
 * Stores a request a person makes themself, whose approval is one
 * transaction (surfaces/admin/agentDoor/connect.ts). Asking again replaces it.
 */
export function storeApproval(tx: FirebaseFirestore.Transaction,
  deps: OAuthDeps, door: OAuthDoor, approvalId: string,
  params: Omit<ApprovalRequest, "oauthClientId"> & {agentName: string;
    inputHash: string}): void {
  tx.set(approvalRef(deps.db, approvalId),
    pendingApproval(door, approvalId, params, deps.now()));
}

/** Closes such a request, in the transaction that carries it out. */
export function closeApproval(tx: FirebaseFirestore.Transaction,
  deps: OAuthDeps, approvalId: string, status: "approved" | "declined"):
  Data {
  const patch = {status, decidedAt: Timestamp.fromDate(deps.now())};
  tx.update(approvalRef(deps.db, approvalId), patch);
  return patch;
}

/** What an agent asks a person to approve, as it was previewed. */
export interface ApprovalRequest {
  connectionId: string;
  oauthClientId: string;
  organizerId: string | null;
  memberUid: string;
  commandId: string;
  input: Data;
  previewHash: string;
  summary: ApprovalSummary;
}

/**
 * Stores what the agent asked for. Asking again for the same thing while it
 * still waits refreshes that request, so it never waits twice. One a person
 * already approved but that hasn't finished is returned as it is: a second
 * request could reach the same guests again.
 */
export async function askForApproval(deps: OAuthDeps, door: ApprovalDoor,
  params: ApprovalRequest, refuse: (message: string) => Error):
  Promise<{view: ApprovalView; isNew: boolean}> {
  const now = deps.now();
  const inputHash = createHash("sha256").update(params.commandId)
    .update("\u0000").update(canonical(params.input)).digest("hex");
  const client = (await deps.db.collection(door.oauth.collections.clients)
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
      throw refuse(`${PENDING_LIMIT} requests already wait for ` +
        "approval. Ask the person to answer some first.");
    }
    const ref = same?.ref ?? collection(deps).doc(approvalId);
    const doc = pendingApproval(door.oauth, ref.id, {...params, inputHash,
      agentName: String(client?.clientName ?? "") || "Unnamed agent"}, now);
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

/** One door's requests that wait for this person, newest first. */
export async function waitingApprovals(deps: OAuthDeps, door: ApprovalDoor,
  uid: string): Promise<Data[]> {
  /* firestore-index: agentApprovals (
    memberUid:ASCENDING, status:ASCENDING, approveBy:ASCENDING) */
  const open = ["pending", "approving"].map((status) => collection(deps)
    .where("memberUid", "==", uid).where("status", "==", status)
    .where("approveBy", ">", Timestamp.fromDate(deps.now()))
    .orderBy("approveBy").limit(WAITING_SCAN).get());
  const docs = (await Promise.all(open)).flatMap((page) => page.docs)
    .map((doc) => doc.data())
    .filter((data) => (data.organizerId !== null) === door.forOrganizers);
  // What an agent can't do any more can't be approved, so it isn't shown.
  const held = new Map(await Promise.all([...new Set(docs.map((data) =>
    String(data.connectionId)))].map(async (id) =>
    [id, await door.permissionsHeld(deps, id)] as const)));
  return docs.filter((data) => held.get(String(data.connectionId))
    ?.has(door.permissionOf(String(data.commandId))))
    .sort((a, b) => millis(b.createdAt) - millis(a.createdAt));
}

/**
 * Answers this person's waiting requests for something they just did
 * themselves on our own page, so none is left asking for it.
 */
export async function answerWaiting(deps: OAuthDeps, door: ApprovalDoor,
  uid: string, matches: (request: Data) => boolean): Promise<void> {
  const now = deps.now();
  /* firestore-index: agentApprovals (
    memberUid:ASCENDING, status:ASCENDING, approveBy:ASCENDING) */
  const waiting = await collection(deps).where("memberUid", "==", uid)
    .where("status", "==", "pending")
    .where("approveBy", ">", Timestamp.fromDate(now))
    .orderBy("approveBy").limit(WAITING_SCAN).get();
  for (const {ref} of waiting.docs.filter((doc) => matches(doc.data()))) {
    const answered = await deps.db.runTransaction(async (tx) => {
      const data = (await tx.get(ref)).data();
      // An answer given meanwhile stands.
      if (!data || statusOf(data, now) !== "pending") return null;
      tx.update(ref, {status: "approved",
        decidedAt: Timestamp.fromDate(now)});
      return data;
    });
    if (answered) await door.record(deps, answered, "approved");
  }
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
const refused = ({headline, lines}: ApprovalSummary) => new HttpsError(
  "failed-precondition", [headline, ...lines].join(" "),
  {reason: "command_refused"});

const gone = () => new OAuthError(404, "not_found",
  "This request isn't waiting for your approval any more.");

/** How a door previews a request, and carries it out for the person. */
export interface ApprovalRun {
  /** Throws, or answers false, when this person can't approve it any more. */
  mayApprove(request: Data): Promise<boolean>;
  /**
   * The command's answer. An apply whose preview no longer matches throws
   * with reason changed_since_preview.
   */
  command(request: Data, call: {mode: "preview"} | {mode: "apply";
    previewHash: string}): Promise<{status: string; previewHash?: unknown;
      summary?: unknown}>;
}

/**
 * The person's answer. `previewHash` names the preview they were looking at,
 * and `run` carries it out as them.
 */
export async function decideApproval(deps: OAuthDeps, door: ApprovalDoor,
  uid: string, input: {approvalId: string; decision: "approve" | "decline";
    previewHash: string}, run: ApprovalRun): Promise<DecisionResult> {
  const ref = collection(deps).doc(input.approvalId);
  const now = deps.now();
  const seen = (await ref.get()).data();
  // One answer for a request that never was, is someone else's or is over.
  if (!seen || seen.memberUid !== uid ||
      (seen.organizerId !== null) !== door.forOrganizers ||
      !["pending", "approving"].includes(statusOf(seen, now)) ||
      millis(seen.approveBy) <= now.getTime()) throw gone();
  if (input.decision === "approve") {
    const held = await door.permissionsHeld(deps, String(seen.connectionId));
    if (!held.has(door.permissionOf(String(seen.commandId))) ||
        !(await run.mayApprove(seen))) throw gone();
  }
  const attemptId = randomId(12);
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
    await door.record(deps, claimed, "declined");
    return {status: "declined", approval: viewOf(claimed, now, door)};
  }
  // The agent refreshed the request after this person opened it.
  if (claimed.previewHash !== input.previewHash) {
    return {status: "changed", approval: viewOf(claimed, now, door)};
  }
  // Ends this attempt, unless a later one took over.
  const endAttempt = (patch: Data) => deps.db.runTransaction(async (tx) => {
    if ((await tx.get(ref)).data()?.attemptId === attemptId) {
      tx.update(ref, {attemptId: null, attemptAt: null, ...patch});
    }
  });
  // Back to waiting: only when the command says nothing was sent.
  const reopen = (patch: Data = {}) => endAttempt({status: "pending",
    approveBy: seen.approveBy, ...patch});
  let outcome: ApprovalSummary;
  try {
    const response = await run.command(claimed, {mode: "apply",
      previewHash: String(claimed.previewHash)});
    if (response.status !== "applied" && response.status !== "replayed") {
      await reopen();
      throw refused(response.summary as ApprovalSummary);
    }
    outcome = response.summary as ApprovalSummary;
  } catch (error) {
    if (!(error instanceof HttpsError)) {
      await endAttempt({});
      throw error;
    }
    const reason = (error.details as {reason?: string} | undefined)?.reason;
    if (reason === "changed_since_preview") {
      const fresh = await run.command(claimed, {mode: "preview"});
      if (fresh.status !== "previewed") {
        await reopen();
        throw refused(fresh.summary as ApprovalSummary);
      }
      const patch = {previewHash: fresh.previewHash, summary: fresh.summary};
      await reopen(patch);
      return {status: "changed", approval: viewOf({...claimed, ...patch,
        status: "pending", approveBy: seen.approveBy}, now, door)};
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
  await door.record(deps, claimed, "approved");
  // What happened, in the command's words, in place of what would happen.
  return {status: "approved",
    approval: viewOf({...claimed, ...done, summary: outcome}, now)};
}
