import {randomBytes} from "node:crypto";
import * as admin from "firebase-admin";
import {type CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../platform/access/auth";
import {callable} from "../../platform/callables/callable";
import {signedInWithin} from "../../platform/callables/policies";
import {checkRateLimit as defaultCheckRateLimit} from
  "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import type {EventAttendeeDocument, EventEntryDocument} from "../../platform/generated/firestoreAdminTypes";
import type {ManageEventEntryCallablePayload} from
  "../../platform/generated/manageEventEntryCallablePayload";
import type {ManageEventEntryCallableResponse} from
  "../../platform/generated/manageEventEntryCallableResponse";
import {validateManageEventEntryCallablePayload} from
  "../../platform/generated/validators/manageEventEntryInput";
import {contestProgressionFor, eventRunSettingsFor, type EventRunSettings} from
  "../formats/eventRunSettings";
import {blockDocId} from "../safety/blocking";
import {entriesPlayedBy, loadContestBoard} from "./eventSuccess/contestStore";
import {entryKey, entryMembers, entryName, holdsPlace, placesOf} from
  "./eventSuccess/entryGroups";
import {readListed, readRecord, readRecordIfAny, readRecords} from
  "../../platform/records/checkedReads";
import {validateEventAttendeeDocument} from
  "../../platform/generated/validators/eventAttendeeDocument";
import {validateEventEntryDocument} from
  "../../platform/generated/validators/eventEntryDocument";
import {validateEventSuccessPlanDocument} from
  "../../platform/generated/validators/eventSuccessPlanDocument";
import {validateEventDocument} from
  "../../platform/generated/validators/eventDocument";

// manageEventEntry: a guest who has booked starts a pair or team, joins one
// from its link, or leaves it. The app and the website both use it, after any
// kind of booking. A member is an attendee whose arrivalGroup is the entry's
// id, which is what the grouping engine already keeps together.

const COLLECTION = "eventEntries";
const MAX_ENTRIES = 200;
/** One pair's or team's rows, with room for people who cancelled. */
const MAX_ENTRY_ROWS = 200;

type Entry = EventRunSettings["entry"];
type Transaction = FirebaseFirestore.Transaction;

export interface EventEntryDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => FirebaseFirestore.Timestamp;
  newEntryId: () => string;
  checkRateLimit: typeof defaultCheckRateLimit;
}

const defaultDeps: EventEntryDeps = {
  firestore: () => admin.firestore(),
  now: () => admin.firestore.Timestamp.now(),
  // The id is also the link, so it must not be guessable.
  newEntryId: () => randomBytes(16).toString("hex"),
  checkRateLimit: defaultCheckRateLimit,
};

export async function manageEventEntryHandler(
  request: CallableRequest<unknown>,
  deps: EventEntryDeps = defaultDeps
): Promise<ManageEventEntryCallableResponse> {
  const uid = requireAuth(request);
  const payload = validateCallableWithAjv<ManageEventEntryCallablePayload>(
    request, validateManageEventEntryCallablePayload);
  if (payload.eventId.includes("/") || payload.entryId?.includes("/")) {
    throw new HttpsError("invalid-argument", "This link isn't right.");
  }
  const db = deps.firestore();
  await deps.checkRateLimit(db, uid, "manageEventEntry",
    {maxRequests: 30, windowMs: 60 * 1000});
  return db.runTransaction(async (tx) => {
    const state = await loadState(db, tx, payload, uid, deps.now());
    switch (payload.action) {
    case "view": return describe(state);
    case "start": return start(state, payload.name, deps.newEntryId());
    case "join": return join(state);
    case "leave": return leave(state);
    }
  });
}

export const manageEventEntry = callable({
  name: "manageEventEntry",
  policy: signedInWithin("their own pair or team, and the one a link names"),
  input: validateManageEventEntryCallablePayload,
  handler: (request) => manageEventEntryHandler(request),
});

interface Member {
  ref: FirebaseFirestore.DocumentReference;
  row: EventAttendeeDocument;
}

/** One pair or team as stored, with the people in it now. */
interface Group {
  ref: FirebaseFirestore.DocumentReference;
  entry: EventEntryDocument;
  members: Member[];
}

interface State {
  db: FirebaseFirestore.Firestore;
  tx: Transaction;
  uid: string;
  eventId: string;
  organizerId: string;
  now: FirebaseFirestore.Timestamp;
  settings: Entry;
  open: boolean;
  /** The caller's own attendee record, when they hold a place. */
  me: Member | null;
  mine: Group | null;
  invited: Group | null;
  playing: ManageEventEntryCallableResponse["playing"];
}

/** Everything any action reads, before anything is written. */
async function loadState(
  db: FirebaseFirestore.Firestore,
  tx: Transaction,
  {eventId, entryId}: ManageEventEntryCallablePayload,
  uid: string,
  now: FirebaseFirestore.Timestamp
): Promise<State> {
  const attendees = db.collection("eventAttendees")
    .where("eventId", "==", eventId);
  const [eventSnap, planSnap, own] = await Promise.all([
    tx.get(db.collection("events").doc(eventId)),
    tx.get(db.collection("eventSuccessPlans").doc(eventId)),
    tx.get(attendees.where("linkedUid", "==", uid).limit(5)),
  ]);
  if (!eventSnap.exists) {
    throw new HttpsError("not-found", "This event is no longer available.");
  }
  const event = readRecord(eventSnap, validateEventDocument);
  const plan = readRecordIfAny(planSnap, validateEventSuccessPlanDocument);
  const run = eventRunSettingsFor(
    (plan ?? {}) as Parameters<typeof eventRunSettingsFor>[0],
    event.eventFormat);
  const settings = run.entry;
  const places = own.docs
    .map((doc) => ({ref: doc.ref, row: readRecord(doc,
      validateEventAttendeeDocument)}))
    .filter(({row}) => holdsPlace(row))
    .sort((a, b) => a.ref.id.localeCompare(b.ref.id));
  const me = places[0] ?? null;

  const load = async (id: string | null | undefined): Promise<Group | null> => {
    if (!id || id.includes("/")) return null;
    const ref = db.collection(COLLECTION).doc(id);
    const [snap, rows] = await Promise.all([tx.get(ref),
      tx.get(attendees.where("arrivalGroup", "==", id)
        .limit(MAX_ENTRY_ROWS))]);
    if (!snap.exists) return null;
    const entry = readRecord(snap, validateEventEntryDocument);
    if (entry.eventId !== eventId || entry.status === "withdrawn") return null;
    const members = entryMembers(readRecords(rows.docs,
      validateEventAttendeeDocument).map(({snap, data: row}) =>
      ({...row, member: {ref: snap.ref, row}})), settings.maxMembers).get(entryKey(id) ?? "") ?? [];
    return {ref, entry, members: members.map(({member}) => member)};
  };
  const [[group, invited], playing] = await Promise.all([
    settings.kind === "person" ? [null, null] :
      Promise.all([load(me?.row.arrivalGroup), load(entryId)]),
    contestProgressionFor(run) === null ? [] :
      playedBy(db, tx, eventId, places),
  ]);
  // Someone whose place was taken after they cancelled is no longer in it.
  const mine = group?.members.some(({ref}) => ref.id === me?.ref.id) ?
    group : null;
  return {
    db, tx, uid, eventId, organizerId: event.organizerId, now, settings, me,
    mine, invited, playing,
    open: event.status === "active" && settings.kind !== "person" &&
      event.startTime.toMillis() > now.toMillis() && plan?.status === "setup",
  };
}

/** Who the caller plays as, once the host has shown the matches. */
async function playedBy(
  db: FirebaseFirestore.Firestore, tx: Transaction, eventId: string,
  places: Member[]
): Promise<State["playing"]> {
  const board = places.length === 0 ? null :
    await loadContestBoard(db, tx, eventId);
  if (!board?.shownAt) return [];
  const drawn = new Set(board.entries.map(({entryId}) => entryId));
  const entries = (await entriesPlayedBy(db, tx, eventId,
    places.map(({ref}) => ref.id))).filter(({id}) => drawn.has(id));
  return Promise.all(entries.map(async ({id, entry}) => {
    const members = await Promise.all((entry.attendeeIds ?? []).map((member) =>
      tx.get(db.collection("eventAttendees").doc(member))));
    return {entryId: id, name: entry.name,
      memberNames: entry.kind === "person" ? [entry.name] :
        members.flatMap((doc) => {
          const row = readListed(doc, validateEventAttendeeDocument);
          return row && holdsPlace(row) ? namesOn(row) : [];
        })};
  }));
}

function namesOn(row: EventAttendeeDocument): string[] {
  return [row.displayName, ...row.guestNames ?? []];
}

function openPlaces(state: State, members: Member[]): number {
  return Math.max(0, state.settings.maxMembers -
    members.reduce((sum, {row}) => sum + placesOf(row), 0));
}

/** What the caller may see: names only for the group they are in. */
function describe(state: State): ManageEventEntryCallableResponse {
  const {settings, mine, invited} = state;
  return {
    kind: settings.kind,
    maxMembers: settings.maxMembers,
    holdsPlace: state.me !== null,
    open: state.open,
    mine: mine && {
      entryId: mine.ref.id,
      name: mine.entry.name,
      memberNames: mine.members.flatMap(({row}) => namesOn(row)),
      openPlaces: openPlaces(state, mine.members),
    },
    invited: invited && invited.entry.status !== "locked" ? {
      entryId: invited.ref.id,
      name: invited.entry.name,
      openPlaces: openPlaces(state, invited.members),
    } : null,
    playing: state.playing,
  };
}

/** The caller's place, once pairs and teams can still change. */
function requireChangeable(state: State): Member {
  const {settings, me, mine} = state;
  if (settings.kind === "person") {
    throw new HttpsError("failed-precondition",
      "Everyone comes to this event on their own.", {reason: "notUsed"});
  }
  if (!me) {
    throw new HttpsError("failed-precondition",
      `Book your place first, then choose your ${settings.kind}.`,
      {reason: "noPlace"});
  }
  if (!state.open || mine?.entry.status === "locked") {
    throw new HttpsError("failed-precondition",
      `This event's ${settings.kind}s can't change anymore. ` +
      "Ask the organizer for help.", {reason: "closed"});
  }
  return me;
}

function refuseSecondEntry({mine, settings}: State): void {
  if (!mine) return;
  throw new HttpsError("failed-precondition",
    `You're already in ${mine.entry.name}. Leave it first to choose ` +
    `another ${settings.kind}.`, {reason: "alreadyIn"});
}

async function start(
  state: State,
  requestedName: string | undefined,
  entryId: string
): Promise<ManageEventEntryCallableResponse> {
  const me = requireChangeable(state);
  refuseSecondEntry(state);
  const {db, tx, settings, now} = state;
  if (placesOf(me.row) > settings.maxMembers) {
    throw new HttpsError("failed-precondition",
      `Your booking has more people than one ${settings.kind} can hold.`,
      {reason: "tooMany"});
  }
  const others = (await tx.get(db.collection(COLLECTION)
    .where("eventId", "==", state.eventId).limit(MAX_ENTRIES))).docs
    .map((doc) => readRecord(doc, validateEventEntryDocument));
  if (others.length >= MAX_ENTRIES) {
    throw new HttpsError("resource-exhausted",
      `This event can't take another ${settings.kind}.`);
  }
  const entry: EventEntryDocument = {
    eventId: state.eventId,
    organizerId: state.organizerId,
    kind: settings.kind,
    name: entryName(requestedName, settings.kind, others),
    captainUid: state.uid,
    memberCount: placesOf(me.row),
    seed: null,
    status: placesOf(me.row) >= settings.maxMembers ? "full" : "open",
    createdAt: now,
    updatedAt: now,
  };
  const ref = db.collection(COLLECTION).doc(entryId);
  tx.create(ref, entry);
  return moved(state, me, {ref, entry, members: [me]});
}

async function join(state: State): Promise<ManageEventEntryCallableResponse> {
  const {invited, mine, settings, tx, db} = state;
  if (mine && invited && mine.ref.id === invited.ref.id) return describe(state);
  const me = requireChangeable(state);
  refuseSecondEntry(state);
  // Closed, gone and blocked all read the same, so a block is never revealed.
  const closed = () => new HttpsError("failed-precondition",
    `This ${settings.kind} isn't taking new people. Start your own, or come ` +
    "alone and be placed.", {reason: "unavailable"});
  if (!invited || invited.entry.status === "locked") throw closed();
  const peers = invited.members.flatMap(({row}) => row.linkedUid ?? []);
  const blocks = await Promise.all(peers.flatMap((peer) =>
    [blockDocId(state.uid, peer), blockDocId(peer, state.uid)])
    .map((id) => tx.get(db.collection("blocks").doc(id))));
  if (blocks.some((snap) => snap.exists)) throw closed();
  if (openPlaces(state, invited.members) < placesOf(me.row)) {
    throw new HttpsError("failed-precondition",
      `${invited.entry.name} is full.`, {reason: "full"});
  }
  const members = [...invited.members, me];
  return moved(state, me, {...invited, members,
    entry: saveMembers(state, invited, members)});
}

function leave(state: State): ManageEventEntryCallableResponse {
  if (!state.mine) return describe(state);
  const me = requireChangeable(state);
  const {mine} = state;
  saveMembers(state, mine,
    mine.members.filter(({ref}) => ref.id !== me.ref.id));
  return moved(state, me, null);
}

/** Saves who is left, and hands an entry on when its captain leaves. */
function saveMembers(
  state: State,
  {ref, entry}: Group,
  members: Member[]
): EventEntryDocument {
  const uids = members.flatMap(({row}) => row.linkedUid ?? []);
  const patch: Partial<EventEntryDocument> = {
    memberCount: members.reduce((sum, {row}) => sum + placesOf(row), 0),
    captainUid: entry.captainUid && uids.includes(entry.captainUid) ?
      entry.captainUid : uids[0] ?? null,
    status: members.length === 0 ? "withdrawn" :
      openPlaces(state, members) === 0 ? "full" : "open",
    updatedAt: state.now,
  };
  state.tx.update(ref, patch);
  return {...entry, ...patch};
}

/** Points the caller's attendee record at their pair or team, or at none. */
function moved(
  state: State,
  me: Member,
  mine: Group | null
): ManageEventEntryCallableResponse {
  state.tx.update(me.ref, {arrivalGroup: mine?.ref.id ?? null,
    updatedAt: state.now});
  return describe({...state, mine, invited: null});
}
