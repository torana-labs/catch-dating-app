import {randomBytes, timingSafeEqual} from "node:crypto";
import * as admin from "firebase-admin";
import {type CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../platform/access/auth";
import {callable} from "../../platform/callables/callable";
import {eventManagers, linkHolder} from "../../platform/callables/policies";
import {checkRateLimit as defaultCheckRateLimit} from
  "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import type {EventContestDocument, EventScreenLinkDocument} from "../../platform/generated/firestoreAdminTypes";
import type {GetEventScreenCallablePayload} from
  "../../platform/generated/getEventScreenCallablePayload";
import type {GetEventScreenCallableResponse} from
  "../../platform/generated/getEventScreenCallableResponse";
import type {ManageEventScreenLinkCallablePayload} from
  "../../platform/generated/manageEventScreenLinkCallablePayload";
import type {ManageEventScreenLinkCallableResponse} from
  "../../platform/generated/manageEventScreenLinkCallableResponse";
import {validateGetEventScreenCallablePayload} from
  "../../platform/generated/validators/getEventScreenInput";
import {validateManageEventScreenLinkCallablePayload} from
  "../../platform/generated/validators/manageEventScreenLinkInput";
import {eventTitleLabel} from "../../platform/profiles/eventLabels";
import {contestBoardRef} from "./eventSuccess/contestStore";
import {requireEventManager} from "./eventSuccess/liveControl";
import {readRecord, readRecordIfAny} from
  "../../platform/records/checkedReads";
import {validateEventScreenLinkDocument} from
  "../../platform/generated/validators/eventScreenLinkDocument";
import {validateEventContestDocument} from
  "../../platform/generated/validators/eventContestDocument";
import {validateEventDocument} from
  "../../platform/generated/validators/eventDocument";

// The big screen: matches or the stage order on a TV or projector nobody signs
// in to. The host turns its link on and off; whoever holds the link sees what
// guests see, without half-entered scores or judges' marks.

const LINKS = "eventScreenLinks";

export interface EventScreenDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => FirebaseFirestore.Timestamp;
  newToken: () => string;
  checkRateLimit: typeof defaultCheckRateLimit;
}

const defaultDeps: EventScreenDeps = {
  firestore: () => admin.firestore(),
  now: () => admin.firestore.Timestamp.now(),
  newToken: () => randomBytes(20).toString("hex"),
  checkRateLimit: defaultCheckRateLimit,
};

export async function manageEventScreenLinkHandler(
  request: CallableRequest<unknown>,
  deps: EventScreenDeps = defaultDeps
): Promise<ManageEventScreenLinkCallableResponse> {
  const uid = requireAuth(request);
  const {eventId, action} =
    validateCallableWithAjv<ManageEventScreenLinkCallablePayload>(
      request, validateManageEventScreenLinkCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, uid, "manageEventScreenLink",
    {maxRequests: 30, windowMs: 60 * 1000});
  const event = await requireEventManager(db, eventId, uid);
  return db.runTransaction(async (tx) => {
    const ref = db.collection(LINKS).doc(eventId);
    const saved = readRecordIfAny((await tx.get(ref)),
      validateEventScreenLinkDocument);
    if (action === "turnOff") {
      if (saved) tx.delete(ref);
      return {eventId, token: null};
    }
    if (saved || action === "view") {
      return {eventId, token: saved?.token ?? null};
    }
    const token = deps.newToken();
    tx.create(ref, {
      eventId, organizerId: event.organizerId, token, createdAt: deps.now(),
    } satisfies EventScreenLinkDocument);
    return {eventId, token};
  });
}

export const manageEventScreenLink = callable({
  name: "manageEventScreenLink",
  policy: eventManagers,
  input: validateManageEventScreenLinkCallablePayload,
  handler: (request) => manageEventScreenLinkHandler(request),
});

export async function getEventScreenHandler(
  request: CallableRequest<unknown>,
  deps: EventScreenDeps = defaultDeps
): Promise<GetEventScreenCallableResponse> {
  const {eventId, token} =
    validateCallableWithAjv<GetEventScreenCallablePayload>(
      request, validateGetEventScreenCallablePayload);
  const db = deps.firestore();
  const link = readRecordIfAny((await db.collection(LINKS).doc(eventId).get()),
    validateEventScreenLinkDocument);
  // Both are hex of one length, which the payload's own check makes sure of.
  if (!link || !timingSafeEqual(Buffer.from(link.token), Buffer.from(token))) {
    throw new HttpsError("not-found",
      "This link doesn't work anymore. Ask the host for a new one.");
  }
  const [eventSnap, boardSnap] = await Promise.all([
    db.collection("events").doc(eventId).get(),
    contestBoardRef(db, eventId).get(),
  ]);
  if (!eventSnap.exists) {
    throw new HttpsError("not-found", "This event is no longer available.");
  }
  const event = readRecord(eventSnap, validateEventDocument);
  return {
    title: eventTitleLabel(event),
    board: boardSnap.exists ? screenBoard(
      readRecord(boardSnap, validateEventContestDocument)) :
      null,
  };
}

export const getEventScreen = callable({
  name: "getEventScreen",
  policy: linkHolder("big screen link"),
  input: validateGetEventScreenCallablePayload,
  handler: (request) => getEventScreenHandler(request),
});

/** What the room may see. */
function screenBoard(board: EventContestDocument):
  GetEventScreenCallableResponse["board"] {
  if (board.shownAt === null) return null;
  const judged = board.result.kind === "judged";
  return {
    progression: board.progression,
    result: board.result,
    startsAtMillis: board.startsAtMillis,
    entries: board.entries,
    resources: board.resources,
    contests: board.contests.map((contest) => ({
      ...contest, reports: [], scores: judged ? null : contest.scores,
    })),
    pools: board.pools,
    placings: board.placings,
  };
}
