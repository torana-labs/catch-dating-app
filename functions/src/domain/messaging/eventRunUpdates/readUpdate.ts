import type {EventAttendeeDocument, EventDocument, EventRunUpdateDocument} from "../../../platform/generated/firestoreAdminTypes";
import {DEFAULT_SCOPE_TIMEZONE} from "../moments/momentPlanning";
import {accountsNamedIn, type EntryFacts, groupWords, photoWords, resultWords,
  roundWords, startWords, type UpdateWords, upNextWords} from "./words";
import {readListed, readRecordIfAny} from
  "../../../platform/records/checkedReads";
import {validateEventAttendeeDocument} from
  "../../../platform/generated/validators/eventAttendeeDocument";
import {validateEventContestDocument} from
  "../../../platform/generated/validators/eventContestDocument";
import {validateEventEntryDocument} from
  "../../../platform/generated/validators/eventEntryDocument";
import {validateEventSuccessAssignmentDocument} from
  "../../../platform/generated/validators/eventSuccessAssignmentDocument";

// Reads what a message says from the event as it is when the message goes
// out, so a late one never repeats something that has changed.

export const EVENT_RUN_UPDATES = "eventRunUpdates";
/** News that someone is on now is no use to them after this. */
const UP_NEXT_LASTS = 15 * 60_000;

export type Get = {
  (ref: FirebaseFirestore.DocumentReference):
    Promise<FirebaseFirestore.DocumentSnapshot>;
  (query: FirebaseFirestore.Query):
    Promise<FirebaseFirestore.QuerySnapshot>;
};

export type Update = Omit<EventRunUpdateDocument, "route" | "expireAt">;

/** Whether someone on the guest list still has a place. */
export function hasPlace({status}: Pick<EventAttendeeDocument, "status">):
  boolean {
  return status === "registered" || status === "checkedIn";
}

/** The event while its guests may hear from it; demonstrations never do. */
export function runningEvent(data: FirebaseFirestore.DocumentData | undefined):
  EventDocument | null {
  return data !== undefined && data.status !== "cancelled" &&
    data.synthetic !== true && data.demoOps === undefined &&
    data.dataOrigin !== "catchDemo" ? data as EventDocument : null;
}

/** What to tell them now, or null when there is nothing left to say. */
export async function readUpdateWords(
  db: FirebaseFirestore.Firestore, get: Get, update: Update,
  event: EventDocument, now: number
): Promise<UpdateWords | null> {
  if (update.kind === "photos") return photoWords;
  if (update.kind === "upNext" &&
      now > update.createdAtMillis + UP_NEXT_LASTS) return null;
  if (update.entryId !== null) {
    const facts = await readEntry(db, get, update, update.entryId, event);
    if (!facts) return null;
    return update.kind === "start" ? startWords(facts) :
      update.kind === "results" ? resultWords(facts) :
        upNextWords(facts, update.contestId ?? "");
  }
  if (update.kind === "results") return resultWords();
  return update.uid === null ? null : readGroup(db, get, update, update.uid);
}

async function readEntry(
  db: FirebaseFirestore.Firestore, get: Get, update: Update, entryId: string,
  event: EventDocument
): Promise<EntryFacts | null> {
  const [boardSnap, entrySnap] = await Promise.all([
    get(db.collection("eventContests").doc(update.eventId)),
    get(db.collection("eventEntries").doc(entryId)),
  ]);
  const board = readRecordIfAny(boardSnap, validateEventContestDocument);
  const entry = readRecordIfAny(entrySnap, validateEventEntryDocument);
  if (!board?.shownAt || !entry || !board.entries.some((drawn) =>
    drawn.entryId === entryId && !drawn.withdrawn)) return null;
  const members = entry.kind === "person" ? [] : await Promise.all(
    (entry.attendeeIds ?? []).map((id) =>
      get(db.collection("eventAttendees").doc(id))));
  const others = members.flatMap((snap) => {
    const row = readListed(snap, validateEventAttendeeDocument);
    return !row || !hasPlace(row) ? [] :
      [...snap.id === update.attendeeId ? [] : [row.displayName],
        ...row.guestNames ?? []];
  });
  return {board, entry, entryId, others, clock: clockFor(event)};
}

async function readGroup(
  db: FirebaseFirestore.Firestore, get: Get, update: Update, uid: string
): Promise<UpdateWords | null> {
  const {eventId, kind, roundIndex} = update;
  const moduleId = kind === "start" ? "micro_pods" : "guided_rotations";
  const assignment = readRecordIfAny(await get(db.collection("eventSuccessAssignments")
    .doc(`${eventId}_${moduleId}_${uid}`)),
  validateEventSuccessAssignmentDocument);
  if (!assignment) return null;
  const names = new Map(await Promise.all(
    accountsNamedIn(assignment, roundIndex).map(async (other) => {
      const rows = await get(db.collection("eventAttendees")
        .where("eventId", "==", eventId).where("linkedUid", "==", other)
        .limit(1));
      return [other, rows.docs[0]?.data().displayName as
        string | undefined] as const;
    })));
  return roundIndex === null ?
    groupWords(assignment, [...names.values()].flatMap((name) => name ?? [])) :
    roundWords(assignment, roundIndex, (other) => names.get(other));
}

/** Times as the event's own clock shows them. */
function clockFor(event: EventDocument): (millis: number) => string {
  const {eventTimezone} = event as {eventTimezone?: string};
  const format = new Intl.DateTimeFormat("en-US", {hour: "numeric",
    minute: "2-digit", timeZone: eventTimezone || DEFAULT_SCOPE_TIMEZONE});
  // Phones show a narrow no-break space as a box in some notifications.
  return (millis) => format.format(millis).replace(/\s/gu, " ");
}
