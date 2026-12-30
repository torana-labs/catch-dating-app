import {HttpsError} from "firebase-functions/v2/https";
import type {EventAttendeeDocument, EventDocument, EventSuccessPlanDocument} from "../../../platform/generated/firestoreAdminTypes";
import {
  eventOrganizerRef,
  canForEventOrganizer,
  requireEventOrganizer,
} from "../../../platform/access/eventOrganizers";
import {
  assignmentPairKey,
  type AssignmentParticipant,
} from "./assignmentOptimizer";
import {
  activityAttributesForRosterEntry,
  type StructureConfigEngineInputs,
} from "./assignmentPrimitiveControls";
import {entryMembers, holdsPlace, placesOf} from "./entryGroups";
import {loadEventSuccessRoster} from "./eventSuccessRoster";
import {
  eventSuccessPresencePolicy,
  loadLikelyDepartedEventSuccessUids,
} from "./presence";
import {readRecord, readRecords} from
  "../../../platform/records/checkedReads";
import {validateEventAttendeeDocument} from
  "../../../platform/generated/validators/eventAttendeeDocument";
import {validateEventDocument} from
  "../../../platform/generated/validators/eventDocument";
import {validateEventSuccessPlanDocument} from
  "../../../platform/generated/validators/eventSuccessPlanDocument";
import {validateBlockDocument} from
  "../../../platform/generated/validators/blockDocument";

const MAX_IN_FILTER_VALUES = 30;

/** What differs between one kind of grouping and another when loading. */
export interface GroupingKind {
  moduleId: string;
  /** Shown when the event's plan does not use this grouping. */
  notEnabledMessage: string;
  /** Shown to someone who does not manage the event. */
  notManagerMessage: string;
  /** The guest preference that leaves them out. */
  optOutField: "microPodsOptedOut" | "guidedRotationsOptedOut";
  /** Whether a checked-in guest who seems to have left is skipped. */
  skipsDeparted: boolean;
  /** Whether guests see one round at a time, or the whole plan together. */
  shownByRound: boolean;
}

export const GROUPS_KIND: GroupingKind = {
  moduleId: "micro_pods",
  notEnabledMessage: "Micro-pods are not enabled for this event.",
  notManagerMessage: "Only an organizer manager can manage event groups.",
  optOutField: "microPodsOptedOut",
  skipsDeparted: false,
  shownByRound: false,
};

export const ROTATIONS_KIND: GroupingKind = {
  moduleId: "guided_rotations",
  notEnabledMessage: "Guided rotations are not enabled for this event.",
  notManagerMessage: "Only an organizer manager can manage event rotations.",
  optOutField: "guidedRotationsOptedOut",
  skipsDeparted: true,
  shownByRound: true,
};

/** The plan fields every grouping reads before it starts. */
export interface GroupingGuest extends AssignmentParticipant {
  uid: string;
  status: "attended" | "signedUp";
  gender?: string;
  interestedInGenders: string[];
  /** Places their pair or team holds for people who have no account. */
  heldPlaces?: number;
}

/**
 * Loads the event and its live plan for one kind of grouping.
 * @param {object} params Event, kind, and the manager to authorize; without a
 * manager the caller is the server itself.
 * @return {Promise<object>} The event and its plan.
 */
export async function loadGroupingContext(params: {
  db: FirebaseFirestore.Firestore;
  eventId: string;
  kind: GroupingKind;
  managerUid?: string;
}): Promise<{event: EventDocument; plan: EventSuccessPlanDocument}> {
  const {db, eventId, kind, managerUid} = params;
  const [eventSnap, planSnap] = await Promise.all([
    db.collection("events").doc(eventId).get(),
    db.collection("eventSuccessPlans").doc(eventId).get(),
  ]);
  if (!eventSnap.exists) {
    throw new HttpsError("not-found", "Event not found.");
  }
  if (!planSnap.exists) {
    throw new HttpsError("failed-precondition",
      "Event-success setup has not been saved.");
  }
  const event = readRecord(eventSnap, validateEventDocument);
  if (event.status === "cancelled") {
    throw new HttpsError("failed-precondition",
      "This event has been cancelled.");
  }
  if (managerUid !== undefined) {
    const organizerSnap = await eventOrganizerRef(db, event).get();
    const organizer = requireEventOrganizer(organizerSnap, event);
    if (!canForEventOrganizer(organizer, event, managerUid, ["events", "door"])) {
      throw new HttpsError("permission-denied", kind.notManagerMessage);
    }
  }
  const plan = readRecord(planSnap, validateEventSuccessPlanDocument);
  if (plan.eventId !== undefined && plan.eventId !== eventId) {
    throw new HttpsError("failed-precondition",
      "Event-success plan does not match this event.");
  }
  if (plan.organizerId !== undefined &&
      plan.organizerId !== event.organizerId) {
    throw new HttpsError("failed-precondition",
      "Event-success plan does not match this club.");
  }
  if (!planUsesModule(plan.selectedModuleIds, kind.moduleId)) {
    throw new HttpsError("failed-precondition", kind.notEnabledMessage);
  }
  return {event, plan};
}

/**
 * Loads the guests to group and the pairs that must stay apart.
 * @param {object} params Event, kind and optional roster cap. `attributes`
 * may add gender or age band to what the engine sees; without it, the guests
 * keep only their saved activity attributes.
 * @return {Promise<object>} The guests and blocked pair keys.
 */
export async function loadGroupingGuests(params: {
  db: FirebaseFirestore.Firestore;
  eventId: string;
  kind: GroupingKind;
  nowMillis: number;
  maxEntries?: number;
  /** The most people one pair or team holds; without it, no limit. */
  maxMembers?: number;
  attributes?: {inputs: StructureConfigEngineInputs; atMillis: number};
}): Promise<{guests: GroupingGuest[]; blockedPairs: Set<string>}> {
  const {db, eventId, kind, attributes} = params;
  const [roster, optedOutUids, cameWith] = await Promise.all([
    loadEventSuccessRoster(db, eventId, params.maxEntries),
    loadOptedOutUids(db, eventId, kind.optOutField),
    loadCameWith(db, eventId, params.maxMembers ?? Infinity),
  ]);
  let entries = roster.filter((entry) => !optedOutUids.has(entry.uid));
  // Once two guests are here, group only those who are.
  const attended = entries.filter((entry) => entry.status === "attended");
  if (attended.length >= 2) entries = attended;
  if (kind.skipsDeparted) {
    const departed = await loadLikelyDepartedEventSuccessUids({
      db,
      eventId,
      eligibleUids: new Set(entries.map((entry) => entry.uid)),
      nowMillis: params.nowMillis,
      policy: eventSuccessPresencePolicy(),
    });
    entries = entries.filter((entry) => !departed.has(entry.uid));
  }
  const guests = entries.map((entry): GroupingGuest => ({
    uid: entry.uid,
    status: entry.status,
    gender: entry.gender,
    interestedInGenders: entry.interestedInGenders,
    arrivalGroup: cameWith.get(entry.uid)?.group ?? null,
    heldPlaces: cameWith.get(entry.uid)?.heldPlaces ?? 0,
    activityAttributes: attributes === undefined ?
      entry.activityAttributes :
      activityAttributesForRosterEntry(
        entry,
        attributes.inputs,
        attributes.atMillis
      ),
  }));
  return {guests, blockedPairs: await loadBlockedPairs(db, guests)};
}

/**
 * Whether the saved plan includes a module.
 * @param {unknown} selectedModuleIds Persisted module ids.
 * @param {string} moduleId Module to look for.
 * @return {boolean} True when selected.
 */
export function planUsesModule(
  selectedModuleIds: unknown,
  moduleId: string
): boolean {
  return Array.isArray(selectedModuleIds) &&
    selectedModuleIds.includes(moduleId);
}

/**
 * Who each guest came with. The attendee record has it for everyone, whether
 * they booked in the app or on the web. Some of a group's places can belong to
 * people the engine can't see, because they have no account.
 */
async function loadCameWith(
  db: FirebaseFirestore.Firestore,
  eventId: string,
  maxMembers: number
): Promise<Map<string, {group: string | null; heldPlaces: number}>> {
  const snap = await db.collection("eventAttendees")
    .where("eventId", "==", eventId).get();
  const rows = readRecords(snap.docs, validateEventAttendeeDocument).map(({data}) => data);
  const heldPlaces = (some: EventAttendeeDocument[]) => some.reduce(
    (sum, row) => sum + placesOf(row) - (row.linkedUid ? 1 : 0), 0);
  const cameWith = new Map<string,
    {group: string | null; heldPlaces: number}>();
  for (const row of rows) {
    if (row.linkedUid && holdsPlace(row)) {
      cameWith.set(row.linkedUid,
        {group: null, heldPlaces: heldPlaces([row])});
    }
  }
  for (const [group, members] of entryMembers(rows, maxMembers)) {
    for (const {linkedUid} of members) {
      if (linkedUid) {
        cameWith.set(linkedUid, {group, heldPlaces: heldPlaces(members)});
      }
    }
  }
  return cameWith;
}

/** Guests who asked to be left out of this kind of grouping. */
async function loadOptedOutUids(
  db: FirebaseFirestore.Firestore,
  eventId: string,
  field: GroupingKind["optOutField"]
): Promise<Set<string>> {
  const snap = await db
    .collection("eventSuccessPreferences")
    .where("eventId", "==", eventId)
    .get();
  const optedOut = new Set<string>();
  for (const doc of snap.docs) {
    const {uid, [field]: out} = doc.data();
    if (out === true && typeof uid === "string" && uid.length > 0) {
      optedOut.add(uid);
    }
  }
  return optedOut;
}

/** Pairs of these guests where either one blocked the other. */
async function loadBlockedPairs(
  db: FirebaseFirestore.Firestore,
  guests: GroupingGuest[]
): Promise<Set<string>> {
  const uids = [...new Set(guests.map((guest) => guest.uid))];
  if (uids.length < 2) return new Set();
  const here = new Set(uids);
  const chunks: string[][] = [];
  for (let at = 0; at < uids.length; at += MAX_IN_FILTER_VALUES) {
    chunks.push(uids.slice(at, at + MAX_IN_FILTER_VALUES));
  }
  const snaps = await Promise.all(chunks.map((blockers) =>
    db.collection("blocks").where("blockerUserId", "in", blockers).get()));
  const pairs = new Set<string>();
  for (const snap of snaps) {
    for (const doc of snap.docs) {
      const {blockerUserId, blockedUserId} =
        readRecord(doc, validateBlockDocument);
      if (typeof blockerUserId !== "string" ||
          typeof blockedUserId !== "string" ||
          !here.has(blockerUserId) || !here.has(blockedUserId)) continue;
      pairs.add(assignmentPairKey(blockerUserId, blockedUserId));
    }
  }
  return pairs;
}
