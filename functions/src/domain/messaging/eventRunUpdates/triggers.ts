import {onDocumentWritten} from "firebase-functions/v2/firestore";
import {eventRunSettingsFor, contestProgressionFor,
  type EventRunSettingsPlan} from "../../formats/eventRunSettings";
import type {
  EventContestDocument,
  EventDocument,
  EventSuccessAssignmentDocument,
  EventSuccessPlanDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {runningEvent} from "./readUpdate";
import {firestore, guestsOf, tellGuests, type TellGuestsDeps, tellGuestsDeps,
  type Telling} from "./tellGuests";
import {boardUpdatesDue, groupUpdateDue, type RunMessage} from "./updatesDue";
import {readCopy, readRecordIfAny, readRecords} from
  "../../../platform/records/checkedReads";
import {validateEventAttendeeDocument} from
  "../../../platform/generated/validators/eventAttendeeDocument";
import {validateEventContestDocument} from
  "../../../platform/generated/validators/eventContestDocument";
import {validateEventEntryDocument} from
  "../../../platform/generated/validators/eventEntryDocument";
import {validateEventSuccessAssignmentDocument} from
  "../../../platform/generated/validators/eventSuccessAssignmentDocument";
import {validateEventSuccessPlanDocument} from
  "../../../platform/generated/validators/eventSuccessPlanDocument";

// What a running event tells its guests by itself, and only what the host
// chose in its setup.

type Db = FirebaseFirestore.Firestore;

/** More pairs and teams than one draw can hold. */
const MAX_ENTRIES = 500;

interface Chosen {
  event: EventDocument;
  messages: ReadonlySet<RunMessage>;
  hasContests: boolean;
  hasStandings: boolean;
}

/** The event and what its host chose to tell guests, or null for nothing. */
async function chosenFor(db: Db, eventId: string): Promise<Chosen | null> {
  const [eventSnap, planSnap] = await Promise.all([
    db.collection("events").doc(eventId).get(),
    db.collection("eventSuccessPlans").doc(eventId).get(),
  ]);
  const event = runningEvent(eventSnap.data());
  const plan = readRecordIfAny(planSnap, validateEventSuccessPlanDocument);
  if (!event || !plan) return null;
  const run = eventRunSettingsFor(plan as EventRunSettingsPlan,
    event.eventFormat);
  // A message would give away groups the host reveals on screen.
  const messages = run.messages.filter((kind) => kind === "results" ||
    !plan.selectedModuleIds.includes("live_reveal"));
  return messages.length === 0 ? null : {event, messages: new Set(messages),
    hasContests: contestProgressionFor(run) !== null,
    hasStandings: run.result.kind === "points" || run.result.kind === "rank"};
}

/** Matches or stage turns were shown, sent on or decided. */
export async function boardChanged(db: Db, eventId: string,
  before: EventContestDocument | undefined,
  after: EventContestDocument | undefined,
  deps: TellGuestsDeps = tellGuestsDeps): Promise<number> {
  if (!after?.shownAt || !deps.enabled()) return 0;
  const chosen = await chosenFor(db, eventId);
  if (!chosen) return 0;
  const due = boardUpdatesDue(before, after, chosen.messages);
  if (due.length === 0) return 0;
  const [entries, guests] = await Promise.all([
    db.collection("eventEntries").where("eventId", "==", eventId)
      .limit(MAX_ENTRIES).get(),
    guestsOf(db, eventId)]);
  const attendeesOf = new Map(readRecords(entries.docs,
    validateEventEntryDocument).map(({snap: doc, data}) => [doc.id, data.attendeeIds ?? []]));
  const guestById = new Map(guests.map((guest) => [guest.attendeeId, guest]));
  const tellings = due.flatMap((update): Telling[] =>
    (attendeesOf.get(update.entryId ?? "") ?? []).flatMap((id) => {
      const guest = guestById.get(id);
      return guest ? [{guest, due: update}] : [];
    }));
  return tellGuests(db, {eventId, event: chosen.event, tellings}, deps);
}

/** The host showed one guest their group, or where they play next. */
export async function groupChanged(db: Db,
  before: EventSuccessAssignmentDocument | undefined,
  after: EventSuccessAssignmentDocument | undefined,
  deps: TellGuestsDeps = tellGuestsDeps): Promise<number> {
  if (!after || !deps.enabled()) return 0;
  const {eventId, uid} = after;
  const chosen = await chosenFor(db, eventId);
  // An event with matches says who is with whom once its matches are shown.
  if (!chosen || chosen.hasContests) return 0;
  const due = groupUpdateDue(before, after, chosen.messages);
  if (!due) return 0;
  const rows = await db.collection("eventAttendees")
    .where("eventId", "==", eventId).where("linkedUid", "==", uid)
    .limit(5).get();
  const tellings = readRecords(rows.docs, validateEventAttendeeDocument)
    .map(({snap: doc, data}) =>
      ({due, guest: {attendeeId: doc.id, row: data}}));
  return tellGuests(db, {eventId, event: chosen.event, tellings}, deps);
}

/** The host finished an event that keeps a scoreboard. */
export async function planChanged(db: Db, eventId: string,
  before: EventSuccessPlanDocument | undefined,
  after: EventSuccessPlanDocument | undefined,
  deps: TellGuestsDeps = tellGuestsDeps): Promise<number> {
  if (after?.status !== "complete" || before?.status === "complete" ||
      !deps.enabled()) return 0;
  const [chosen, standings] = await Promise.all([chosenFor(db, eventId),
    db.collection("eventSuccessStandings").doc(eventId).get()]);
  if (!chosen?.messages.has("results") || !chosen.hasStandings ||
      !standings.exists) return 0;
  const due = {kind: "results" as const, occurrence: "results", entryId: null,
    contestId: null, roundIndex: null};
  const tellings = (await guestsOf(db, eventId))
    .map((guest) => ({guest, due}));
  return tellGuests(db, {eventId, event: chosen.event, tellings}, deps);
}

/** A change this old has nothing left to tell anyone. */
const TOO_OLD = 60 * 60_000;
const isOld = (time: string) => Date.now() - Date.parse(time) > TOO_OLD;
const limits = {retry: true, timeoutSeconds: 300, maxInstances: 10};

export const onEventContestsRunUpdate = onDocumentWritten(
  {document: "eventContests/{eventId}", ...limits}, async (event) => {
    if (isOld(event.time)) return;
    await boardChanged(firestore(), event.params.eventId,
      (readCopy(event.data?.before, validateEventContestDocument) ?? undefined),
      readRecordIfAny(event.data?.after, validateEventContestDocument));
  });

export const onEventGroupRunUpdate = onDocumentWritten(
  {document: "eventSuccessAssignments/{assignmentId}", ...limits},
  async (event) => {
    if (isOld(event.time)) return;
    await groupChanged(firestore(),
      (readCopy(event.data?.before,
        validateEventSuccessAssignmentDocument) ?? undefined),
      readRecordIfAny(event.data?.after,
        validateEventSuccessAssignmentDocument));
  });

export const onEventPlanRunUpdate = onDocumentWritten(
  {document: "eventSuccessPlans/{eventId}", ...limits}, async (event) => {
    if (isOld(event.time)) return;
    await planChanged(firestore(), event.params.eventId,
      (readCopy(event.data?.before,
        validateEventSuccessPlanDocument) ?? undefined),
      readRecordIfAny(event.data?.after, validateEventSuccessPlanDocument));
  });
