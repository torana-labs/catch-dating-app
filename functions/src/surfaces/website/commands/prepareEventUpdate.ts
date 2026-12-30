import * as admin from "firebase-admin";
import {type CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {
  type BroadcastClaimReview,
  type BroadcastTarget,
  announcementRings,
  finishedBroadcast,
  mapWithConcurrency,
  normalizeSendEventBroadcastPayload,
  readBroadcastTarget,
  readBroadcastTargetUids,
  resolveRecipients,
  sendEventBroadcastHandler,
} from "../../../domain/events/sendEventBroadcast";
import {moderateText} from "../../../domain/safety/moderation/textFilter";
import {type CallableSpec, callableWithLimits, runCallable} from
  "../../../platform/callables/callable";
import {CallablePolicy, eventManagers, withPhone}
  from "../../../platform/callables/policies";
import {eventBroadcastId} from "../../../platform/push/eventBroadcasts";
import {eventTitleLabel} from "../../../platform/profiles/eventLabels";
import {BRAND} from "../../../platform/generated/brand";
import type {EventAttendeeDocument, EventDocument} from "../../../platform/generated/firestoreAdminTypes";
import type {PrepareEventUpdateCallablePayload} from
  "../../../platform/generated/prepareEventUpdateCallablePayload";
import type {PrepareEventUpdateCallableResponse} from
  "../../../platform/generated/prepareEventUpdateCallableResponse";
import type {SendEventBroadcastCallablePayload} from
  "../../../platform/generated/sendEventBroadcastCallablePayload";
import type {SendEventBroadcastCallableResponse} from
  "../../../platform/generated/sendEventBroadcastCallableResponse";
import {validatePrepareEventUpdateCallablePayload} from
  "../../../platform/generated/validators/prepareEventUpdateInput";
import {checkRateLimit as defaultCheckRateLimit} from "../../../platform/callables/rateLimit";
import {
  assertConfirmMatches,
  commandPreviewHash,
  commandReceiptDocumentId,
  commandReceiptKey,
  commandRequestHash,
  recordCommand,
  replayCommand,
  requirePhoneVerifiedCaller,
} from "../../../platform/commands/envelope";
import {readRecord, readRecordIfAny} from
  "../../../platform/records/checkedReads";
import {validateEventAttendeeDocument} from
  "../../../platform/generated/validators/eventAttendeeDocument";
import {validateEventDocument} from
  "../../../platform/generated/validators/eventDocument";

// Command message.event-update (contracts/commands/catalog.json). A
// phone-verified manager of an event's organizer writes one update to its
// guests. Preview makes every check the send makes, through the send's own
// functions, and shows the exact text and how many guests get it. Apply
// needs that preview's hash, so guests get only what a person approved, and
// sends through sendEventBroadcast, the one sender.
//
// The send can't share a transaction with the command receipt. Its request
// id is worked out from the caller and idempotency key instead, so a retry
// after a crash finds the broadcast that already started and finishes or
// replays it; it never starts a second one.

export const COMMAND_ID = "message.event-update";
const MINUTE_MS = 60 * 1000;
/** Guest-list rows read to count who the update can't reach. */
const ROSTER_SCAN_LIMIT = 1000;
const PUSH_READ_CONCURRENCY = 20;

type Payload = PrepareEventUpdateCallablePayload;
type Input = Payload["input"];
type Response = PrepareEventUpdateCallableResponse;
type Result = Response["result"];
type Actor = {uid: string};

export interface PrepareEventUpdateDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => Date;
  checkRateLimit: typeof defaultCheckRateLimit;
  /** The existing sender, with the check it runs before it claims a send. */
  broadcast: (request: CallableRequest<unknown>,
    reviewClaim: (claim: BroadcastClaimReview) => void) =>
    Promise<SendEventBroadcastCallableResponse>;
}

const defaultDeps: PrepareEventUpdateDeps = {
  firestore: () => admin.firestore(),
  now: () => new Date(),
  checkRateLimit: defaultCheckRateLimit,
  broadcast: (request, reviewClaim) =>
    sendEventBroadcastHandler(request, undefined, reviewClaim),
};

/** Checks the phone here; the handler checks the manager with the event. */
const verifiedManagers: CallablePolicy<Payload, Actor> = {
  name: withPhone(eventManagers).name,
  authorizeRequest: (request) => ({uid: requirePhoneVerifiedCaller(request).uid}),
};

const spec = (deps: PrepareEventUpdateDeps): CallableSpec<Payload, Actor, Response> => ({
  name: "prepareEventUpdate",
  policy: verifiedManagers,
  input: validatePrepareEventUpdateCallablePayload,
  normalize: normalizedPayload,
  handle: async ({request, data, actor}) => {
    const db = deps.firestore();
    if (data.input.eventId.includes("/")) {
      throw new HttpsError("invalid-argument", "Event id is invalid.");
    }
    if (data.mode === "apply") requireApproval(data);
    // An agent's previews never use up the person's own allowance.
    await deps.checkRateLimit(db, actor.uid, data.surface === "agent" ? "agent_prepareEventUpdate" : "prepareEventUpdate", {maxRequests: 30, windowMs: MINUTE_MS});
    return data.mode === "preview" ? preview(db, deps, data.input, actor.uid) :
      apply(db, deps, data, actor.uid, request);
  },
});

export function prepareEventUpdateHandler(request: CallableRequest<unknown>,
  deps: PrepareEventUpdateDeps = defaultDeps): Promise<Response> {
  return runCallable(spec(deps), request);
}

// Apply sends in this process, so it has the send's own limits.
export const prepareEventUpdate = callableWithLimits(
  {concurrency: 2, maxInstances: 5, timeoutSeconds: 120}, spec(defaultDeps));

/** The trimming the send does, before validation as the send does it. */
function normalizedPayload(raw: unknown): unknown {
  if (typeof raw !== "object" || raw === null || Array.isArray(raw)) return raw;
  const payload = raw as Record<string, unknown>;
  return {...payload, input: normalizeSendEventBroadcastPayload(payload.input)};
}

/** Only a person, in our own screens, with the preview they read. */
function requireApproval(data: Payload): void {
  if (data.surface !== "website" && data.surface !== "catch_host") {
    throw new HttpsError("permission-denied",
      `Only the person you work for can approve this, in ${BRAND.name}. ` +
      "Nothing was sent.",
      {reason: "approval_required"});
  }
  if (!data.confirm) {
    throw new HttpsError("invalid-argument",
      "Review the update before you send it.", {reason: "confirm_required"});
  }
}

interface Evaluation {
  target: BroadcastTarget;
  reasons: string[];
  hash: string;
  /** Accounts the audience names, before anyone is left out. */
  targetUids: string[];
  /** Null when the update was refused before guests were counted. */
  audience: Awaited<ReturnType<typeof resolveRecipients>> | null;
  unreachableCount: number | null;
}

/** Works out what a send would do now, through the send's own reads. */
async function evaluate(db: FirebaseFirestore.Firestore, now: Date,
  input: Input, uid: string): Promise<Evaluation> {
  const reasons: string[] = [];
  if (moderateText(input.body).action !== "allow") reasons.push("text_not_allowed");
  const read = await db.runTransaction(async (tx) => {
    const target = await readBroadcastTarget(tx, {db, eventId: input.eventId, actorUid: uid, now});
    if (target.refusal || reasons.length > 0) return {target, targetUids: [], roster: null};
    const [targetUids, roster] = await Promise.all([
      readBroadcastTargetUids(tx, {db, eventId: input.eventId, audience: input.audience, actorUid: uid}),
      tx.get(db.collection("eventAttendees").where("eventId", "==", input.eventId)
        .where("status", "in", ROSTER_STATUSES[input.audience]).limit(ROSTER_SCAN_LIMIT + 1)),
    ]);
    return {target, targetUids, roster};
  }, {readOnly: true});
  const {target} = read;
  if (target.refusal) reasons.push(target.refusal.reason);
  if (read.targetUids === null) reasons.push("too_many_recipients");
  const targetUids = read.targetUids ?? [];
  const audience = reasons.length > 0 ? null : await resolveRecipients({db, actorUid: uid, targetUids});
  if (audience?.recipients.length === 0) reasons.push("no_recipients");
  return {
    target, reasons, targetUids, audience,
    // One total for every reason: who blocked whom, or closed their account,
    // is not for the organizer to learn.
    unreachableCount: audience && read.roster ?
      unreachable(read.roster, [...audience.recipients.map((recipient) => recipient.uid), uid]) : null,
    hash: commandPreviewHash(COMMAND_ID, uid, input, {title: target.title, organizerId: target.event.organizerId,
      ...eventState(target.event), reasons, recipients: audience?.recipients.map(({uid}) => uid).sort() ?? null}),
  };
}

/** The guest-list statuses that stand for each audience's bookings. */
const ROSTER_STATUSES: Record<Input["audience"], EventAttendeeDocument["status"][]> = {
  booked: ["registered", "checkedIn"],
  prospective: ["waitlisted"],
  everyone: ["registered", "checkedIn", "waitlisted"],
};

/** Guest-list entries the update won't reach; null past the limit. */
function unreachable(roster: FirebaseFirestore.QuerySnapshot, reached: string[]): number | null {
  if (roster.size > ROSTER_SCAN_LIMIT) return null;
  const uids = new Set(reached);
  return roster.docs.filter((doc) => {
    const {linkedUid} = readRecord(doc,
      validateEventAttendeeDocument);
    return !linkedUid || !uids.has(linkedUid);
  }).length;
}

function eventState(event: EventDocument) {
  return {status: event.status ?? null, endAtMillis: event.endTime?.toMillis() ?? null};
}

async function preview(db: FirebaseFirestore.Firestore, deps: PrepareEventUpdateDeps,
  input: Input, uid: string): Promise<Response> {
  const evaluation = await evaluate(db, deps.now(), input, uid);
  const rings = evaluation.audience && await mapWithConcurrency(evaluation.audience.recipients,
    PUSH_READ_CONCURRENCY, (recipient) => announcementRings(db, recipient));
  return previewResponse(input, evaluation, rings && rings.filter(Boolean).length);
}

async function apply(db: FirebaseFirestore.Firestore, deps: PrepareEventUpdateDeps,
  data: Payload, uid: string, request: CallableRequest<unknown>): Promise<Response> {
  const {input, idempotencyKey} = data;
  const receipt = {commandId: COMMAND_ID, uid, idempotencyKey,
    requestHash: commandRequestHash(COMMAND_ID, uid, input, data.confirm)};
  const replay = (tx: FirebaseFirestore.Transaction) => replayCommand<Response>(tx, db,
    {...receipt, nowMillis: deps.now().getTime()});
  const replayed = await db.runTransaction(replay, {readOnly: true});
  if (replayed) return fromReceipt(replayed.response, input);

  const message: SendEventBroadcastCallablePayload = {
    requestId: `update_${commandReceiptKey(uid, idempotencyKey)}`, ...input};
  const broadcastRef = db.collection("eventBroadcasts")
    .doc(eventBroadcastId({actorUid: uid, eventId: input.eventId, requestId: message.requestId}));
  const started = await broadcastRef.get();
  let sent: SendEventBroadcastCallableResponse | null = null;
  let evaluation: Evaluation | null = null;
  try {
    // A broadcast under this id passed the approval check when it started.
    // Its audience is frozen, so today's preview hash no longer matters.
    if (started.exists) {
      assertConfirmMatches(COMMAND_ID, data.confirm, data.confirm!.previewHash);
      sent = finishedBroadcast(started, message, uid);
    } else {
      evaluation = await evaluate(db, deps.now(), input, uid);
      assertConfirmMatches(COMMAND_ID, data.confirm, evaluation.hash);
      if (evaluation.reasons.length > 0) return previewResponse(input, evaluation, null);
    }
  } catch (error) {
    throw plainSendError(error, {started: started.exists, claimed: false});
  }
  const finishedEarlier = sent !== null;
  if (!sent) {
    let claimed = false;
    try {
      sent = await deps.broadcast({...request, data: message}, (claim) => {
        if (!evaluation || !sameAudience(claim, evaluation)) throw changedSincePreview();
        claimed = true;
      });
    } catch (error) {
      const begun = started.exists || (claimed && (await broadcastRef.get()).exists);
      throw plainSendError(error, {started: begun, claimed: claimed && !begun});
    }
  }

  const event = evaluation?.target.event ??
    readRecordIfAny((await db.collection("events").doc(input.eventId).get()),
      validateEventDocument);
  const applied = appliedResponse(input, sent, {
    eventName: event ? eventTitleLabel(event) : "your event",
    // A broadcast that started earlier keeps the organizer and title it froze.
    organizerId: evaluation?.target.event.organizerId ?? started.data()?.organizerId,
    title: evaluation?.target.title ?? started.data()?.title,
    unreachableCount: evaluation?.unreachableCount ?? null,
    hash: data.confirm!.previewHash,
    receiptId: commandReceiptDocumentId(db, COMMAND_ID, uid, idempotencyKey),
  });
  return db.runTransaction(async (tx) => {
    const other = await replay(tx);
    if (other) return fromReceipt(other.response, input);
    // Receipts hold 4 KB; the request hash already binds the text.
    recordCommand(tx, db, {...receipt, nowMillis: deps.now().getTime(),
      response: {...applied, result: {...applied.result, body: ""}}});
    return finishedEarlier ? {...applied, status: "replayed" as const} : applied;
  });
}

function fromReceipt(stored: Response, input: Input): Response {
  return {...stored, status: "replayed", result: {...stored.result, body: input.body}};
}

/** Whether the send is about to freeze what the preview counted. */
function sameAudience(claim: BroadcastClaimReview, {target, targetUids}: Evaluation): boolean {
  const facts = (title: string, event: EventDocument, uids: string[]) => JSON.stringify(
    [title, event.organizerId, eventState(event), [...uids].sort()]);
  return facts(claim.title, claim.event, claim.targetUids) ===
    facts(target.title, target.event, targetUids);
}

function changedSincePreview(): HttpsError {
  return new HttpsError("aborted", "This changed since your preview. Review it again.",
    {reason: "changed_since_preview"});
}

/** The send's refusals, said plainly and with a reason a screen can use. */
function plainSendError(error: unknown, {started, claimed}: {started: boolean; claimed: boolean}): unknown {
  if (!(error instanceof HttpsError) || error.details) return error;
  if (error.code === "resource-exhausted" && claimed) {
    return new HttpsError(error.code, "You can send 3 updates an hour. This one wasn't sent. Try again later.",
      {reason: "send_limit_reached"});
  }
  if (error.code === "aborted") {
    return new HttpsError(error.code, "This update is already being sent. Check again in a few minutes.",
      {reason: "send_in_progress"});
  }
  if (error.code === "already-exists") {
    return new HttpsError(error.code, "This request changed. Start again with a new request.",
      {reason: "idempotency_key_reused"});
  }
  if (started && ["failed-precondition", "not-found", "permission-denied"].includes(error.code)) {
    return new HttpsError(error.code, "This update started sending but didn't finish, and it can't continue now. Some guests may have it.",
      {reason: "send_unfinished"});
  }
  return error;
}

function previewResponse(input: Input, evaluation: Evaluation, pushCount: number | null): Response {
  const {audience, reasons, target} = evaluation;
  const result: Result = {
    eventId: input.eventId, eventName: eventTitleLabel(target.event), organizerId: target.event.organizerId,
    audience: input.audience, title: target.title, body: input.body,
    recipientCount: audience?.recipients.length ?? null,
    pushCount, unreachableCount: evaluation.unreachableCount, delivery: null, reasons,
  };
  return {
    commandId: COMMAND_ID, status: reasons.length > 0 ? "refused" : "previewed", previewHash: evaluation.hash,
    summary: reasons.length > 0 ? refusedSummary(result) : previewSummary(result),
    effects: [], next: [], receiptId: null, result,
  };
}

function appliedResponse(input: Input, sent: SendEventBroadcastCallableResponse, facts: {eventName: string;
  organizerId: string; title: string; unreachableCount: number | null; hash: string; receiptId: string}): Response {
  const delivered = sent.activityAvailableCount;
  const failed = sent.recipientCount - delivered;
  const unconfirmed = sent.pushFailedCount + sent.pushUnknownCount;
  const headline = failed > 0 ?
    `Update sent to ${delivered} of ${people(sent.recipientCount, input.audience)} ${forEvent(input.audience, facts.eventName)}` :
    `Update sent to ${people(delivered, input.audience)} ${forEvent(input.audience, facts.eventName)}`;
  const lines = [`${delivered} got the notice in the ${BRAND.name} app. ${sent.pushAcceptedCount} also got a push.`];
  if (failed > 0) lines.push(`We couldn't deliver it to ${failed}.`);
  if (unconfirmed > 0) lines.push(`${unconfirmed} ${unconfirmed === 1 ? "push" : "pushes"} may not have arrived.`);
  return {
    commandId: COMMAND_ID, status: "applied", previewHash: facts.hash,
    summary: {headline: headline.slice(0, 200), lines},
    effects: [{kind: "guest_update", ref: `eventBroadcasts/${sent.broadcastId}`,
      label: `Update sent to ${people(delivered, input.audience)}`}],
    next: [], receiptId: facts.receiptId,
    result: {
      eventId: input.eventId, eventName: facts.eventName, organizerId: facts.organizerId,
      audience: input.audience, title: facts.title, body: input.body,
      recipientCount: sent.recipientCount, pushCount: sent.pushAcceptedCount,
      unreachableCount: facts.unreachableCount,
      delivery: {broadcastId: sent.broadcastId, status: sent.status, deliveredCount: delivered, failedCount: failed,
        pushUnconfirmedCount: unconfirmed},
      reasons: [],
    },
  };
}

const REFUSALS: Record<string, string> = {
  text_not_allowed: "The text has words we can't deliver. Change it and try again.",
  organizer_name_not_allowed: "Your organizer name has words we can't use in a message title.",
  event_needs_end_time: "Add an end time to the event first.",
  event_cancelled: "This event is canceled, so updates are off.",
  event_ended: "This event has ended, so updates are off.",
  too_many_recipients: "An update can go to 500 guests at most, and this event has more.",
  no_recipients: "Nobody in this group can get an update in the app yet.",
};

function refusedSummary(result: Result): Response["summary"] {
  const lines = result.reasons.map((reason) => REFUSALS[reason] ?? "Check the event and try again.");
  return {headline: "We can't send this update.", lines: [...lines, ...leftOutLines(result), "Nothing was sent."]};
}

function previewSummary(result: Result): Response["summary"] {
  const count = result.recipientCount ?? 0;
  return {
    headline: `Update to ${people(count, result.audience)} ${forEvent(result.audience, result.eventName)}`.slice(0, 200),
    lines: [
      `Title: ${result.title}`,
      ...textLines(`Text: ${result.body}`),
      `${count === 1 ? "This guest gets" : "Each guest gets"} a notice in the ${BRAND.name} app. ${result.pushCount ? `About ${result.pushCount} also get a push.` : "No pushes go out."}`,
      ...leftOutLines(result),
      "Nothing is sent until you approve it.",
    ],
  };
}

function leftOutLines({audience, recipientCount, unreachableCount}: Result): string[] {
  if (recipientCount === null) return [];
  const lines: string[] = [];
  const list = audience === "prospective" ? "waitlist" : "guest list";
  if (unreachableCount === null) {
    lines.push(`Anyone on your ${list} without a booking in the app won't get it. The list is too long to count them here.`);
  } else if (unreachableCount > 0) {
    lines.push(`${unreachableCount} ${unreachableCount === 1 ? "entry" : "entries"} on your ${list} can't get it in the app.`);
  }
  return lines;
}

/** Summary lines hold 300 characters, so a long text takes up to three. */
function textLines(text: string): string[] {
  const lines: string[] = [];
  let rest = [...text];
  while (rest.length > 300) {
    const space = rest.lastIndexOf(" ", 299);
    const end = space > 200 ? space + 1 : 300;
    lines.push(rest.slice(0, end).join(""));
    rest = rest.slice(end);
  }
  return [...lines, rest.join("")];
}

function people(count: number, audience: Input["audience"]): string {
  if (audience === "prospective") return `${count} ${count === 1 ? "person" : "people"}`;
  return `${count} ${count === 1 ? "guest" : "guests"}`;
}

function forEvent(audience: Input["audience"], eventName: string): string {
  return audience === "prospective" ? `on the waitlist of ${eventName}` : `of ${eventName}`;
}
