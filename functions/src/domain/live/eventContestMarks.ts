import * as admin from "firebase-admin";
import {type CallableRequest} from "firebase-functions/v2/https";
import {requireAuth} from "../../platform/access/auth";
import {requireEventOperatorPermission} from
  "../../platform/access/eventOperatorAuthority";
import {eventOrganizerRef, requireEventOrganizer} from
  "../../platform/access/eventOrganizers";
import {callable} from "../../platform/callables/callable";
import {eventTeam} from "../../platform/callables/policies";
import {checkRateLimit as defaultCheckRateLimit} from
  "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import type {EventContestMarkDocument} from
  "../../platform/generated/firestoreAdminTypes";
import type {SaveEventContestMarkCallablePayload} from
  "../../platform/generated/saveEventContestMarkCallablePayload";
import type {SaveEventContestMarkCallableResponse} from
  "../../platform/generated/saveEventContestMarkCallableResponse";
import {validateSaveEventContestMarkCallablePayload} from
  "../../platform/generated/validators/saveEventContestMarkInput";
import {drawnBoard, type EventContestDeps, loadContestState} from
  "./eventContests";
import {refuse} from "./eventSuccess/contestStore";
import {readRecordIfAny} from
  "../../platform/records/checkedReads";
import {validateEventContestMarkDocument} from
  "../../platform/generated/validators/eventContestMarkDocument";

// saveEventContestMark: one judge's own mark for one stage turn. Judges can
// all save at once, because each mark is its own record. The host can read the
// marks but never change one.

const defaultDeps: Omit<EventContestDeps, "newEntryId"> = {
  firestore: () => admin.firestore(),
  now: () => admin.firestore.Timestamp.now(),
  checkRateLimit: defaultCheckRateLimit,
};

export async function saveEventContestMarkHandler(
  request: CallableRequest<unknown>,
  deps: Omit<EventContestDeps, "newEntryId"> = defaultDeps
): Promise<SaveEventContestMarkCallableResponse> {
  const uid = requireAuth(request);
  const {eventId, entryId, mark, note} =
    validateCallableWithAjv<SaveEventContestMarkCallablePayload>(
      request, validateSaveEventContestMarkCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, uid, "saveEventContestMark",
    {maxRequests: 60, windowMs: 60 * 1000});
  await db.runTransaction(async (tx) => {
    const now = deps.now();
    const state = await loadContestState(db, tx, eventId, now);
    const {event} = state;
    const organizer = requireEventOrganizer(
      await tx.get(eventOrganizerRef(db, event)), event);
    await requireEventOperatorPermission({db, organizer, event, eventId,
      actorUid: uid, permission: "scoreContests", now, transaction: tx});
    const board = drawnBoard(state);
    if (board.result.kind !== "judged") {
      throw refuse("notJudged", "This event has no judges' marks.");
    }
    if (board.revealedAt !== null) {
      throw refuse("revealed",
        "The results are already out, so marks can't change.");
    }
    const status = board.contests.find(({sides}) =>
      sides[0].entryId === entryId)?.status;
    if (status !== "called" && status !== "reported") {
      throw refuse("notBegun", "This turn hasn't begun yet.");
    }
    const {minimumMark, maximumMark} = board.result;
    if (mark < minimumMark || mark > maximumMark) {
      throw refuse("markRange",
        `Give a mark from ${minimumMark} to ${maximumMark}.`);
    }
    const ref = db.collection("eventContestMarks")
      .doc(`${eventId}__${entryId}__${uid}`);
    const previous = readRecordIfAny((await tx.get(ref)),
      validateEventContestMarkDocument);
    tx.set(ref, {
      eventId,
      organizerId: event.organizerId,
      entryId,
      scorerUid: uid,
      mark,
      note: note?.trim() || null,
      createdAt: previous?.createdAt ?? now,
      updatedAt: now,
    } satisfies EventContestMarkDocument);
  });
  return {eventId, entryId, mark};
}

export const saveEventContestMark = callable({
  name: "saveEventContestMark",
  policy: eventTeam,
  input: validateSaveEventContestMarkCallablePayload,
  handler: (request) => saveEventContestMarkHandler(request),
});
