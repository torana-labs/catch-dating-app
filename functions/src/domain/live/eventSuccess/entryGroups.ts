import {Timestamp} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import type {EventAttendeeDocument, EventEntryDocument} from
  "../../../platform/generated/firestoreAdminTypes";

// Pairs and teams that signed up together. Members are the attendees who
// share an arrivalGroup: an entry's id, or the same name on a guest list.

type AttendeeRow = Pick<EventAttendeeDocument,
  "status" | "arrivalGroup" | "registeredAt" | "partySize">;

/** Whether this attendee has a place at the event. */
export function holdsPlace(row: Pick<AttendeeRow, "status">): boolean {
  return row.status === "registered" || row.status === "checkedIn";
}

/** How many places an attendee's booking holds. */
export function placesOf(row: Pick<AttendeeRow, "partySize">): number {
  return row.partySize ?? 1;
}

/** Two spellings of one name are one group. */
export function entryKey(label: string | null | undefined): string | null {
  return label?.trim().toLowerCase() || null;
}

/**
 * Who belongs to each pair or team, earliest booking first. Someone who
 * cancelled and booked again after their place was taken comes alone.
 */
export function entryMembers<T extends AttendeeRow>(
  rows: T[],
  maxMembers: number
): Map<string, T[]> {
  const members = new Map<string, T[]>();
  const bookedAt = (row: T) => row.registeredAt instanceof Timestamp ?
    row.registeredAt.toMillis() : 0;
  for (const row of [...rows].sort((a, b) => bookedAt(a) - bookedAt(b))) {
    const key = entryKey(row.arrivalGroup);
    if (key === null || !holdsPlace(row)) continue;
    const joined = members.get(key) ?? [];
    const taken = joined.reduce((sum, member) => sum + placesOf(member), 0);
    if (taken + placesOf(row) <= maxMembers) members.set(key, [...joined, row]);
  }
  return members;
}

/** The chosen name, or the first free number: "Team 3". */
export function entryName(
  requested: string | undefined,
  kind: EventEntryDocument["kind"],
  others: ReadonlyArray<Pick<EventEntryDocument, "name" | "status">>
): string {
  const taken = new Set(others
    .filter((entry) => entry.status !== "withdrawn")
    .map((entry) => entryKey(entry.name)));
  const name = requested?.trim().replace(/\s+/gu, " ");
  if (name) {
    if (/\p{Cc}/u.test(name)) {
      throw new HttpsError("invalid-argument",
        "Use letters and numbers in the name.", {reason: "name"});
    }
    if (taken.has(entryKey(name))) {
      throw new HttpsError("already-exists",
        `Another ${kind} already has that name. Choose a different one.`,
        {reason: "nameTaken"});
    }
    return name;
  }
  const label = kind === "pair" ? "Pair" : "Team";
  let number = 1;
  while (taken.has(entryKey(`${label} ${number}`))) number++;
  return `${label} ${number}`;
}

export interface EntryGroups {
  /** One size per group, largest first. */
  unitSizes: number[];
  /** Which group each pair's or team's members belong to. */
  anchorUidsByGroupIndex: Record<string, string[]>;
}

/**
 * One group for every pair or team, never split and never merged. People who
 * came alone fill the smallest groups first, and make new groups only when
 * the open places run out.
 */
export function planEntryGroups(
  guests: Array<{uid: string; arrivalGroup?: string | null;
    /** Places their pair or team holds for people who have no account. */
    heldPlaces?: number}>,
  maxMembers: number
): EntryGroups {
  const entries = new Map<string, {uids: string[]; held: number}>();
  let alone = 0;
  for (const {uid, arrivalGroup, heldPlaces: held = 0} of guests) {
    const key = entryKey(arrivalGroup) ?? (held > 0 ? `booking/${uid}` : null);
    if (key === null) alone++;
    else entries.set(key, {held, uids: [...entries.get(key)?.uids ?? [], uid]});
  }
  const groups = [...entries.values()].map(({uids, held}) => ({uids, held,
    size: uids.length}));
  const held = groups.reduce((sum, group) => sum + group.held, 0);
  const count = Math.max(groups.length,
    Math.ceil((guests.length + held) / maxMembers));
  while (groups.length < count) groups.push({uids: [], held: 0, size: 0});
  const places = (group: typeof groups[number]) => group.size + group.held;
  for (; alone > 0; alone--) {
    const open = groups.filter((group) => places(group) < maxMembers);
    if (open.length === 0) {
      groups.push({uids: [], held: 0, size: 1});
      continue;
    }
    open.reduce((least, group) =>
      places(group) < places(least) ? group : least).size++;
  }
  const filled = groups.filter((group) => group.size > 0)
    .sort((a, b) => b.size - a.size);
  return {
    unitSizes: filled.map((group) => group.size),
    anchorUidsByGroupIndex: Object.fromEntries(filled.flatMap((group, index) =>
      group.uids.length === 0 ? [] : [[String(index), group.uids]])),
  };
}
