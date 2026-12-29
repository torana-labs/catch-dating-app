import type {
  EventAttendeeDocument,
  EventEntryDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import type {EventRunSettings} from "../../formats/eventRunSettings";
import {entryKey, entryMembers, entryName, holdsPlace, placesOf} from
  "./entryGroups";
import {personEntryId} from "./contestStore";

// Who takes part. Someone who plays alone is their own entry. Pairs and teams
// are the groups the host made, and their members point to the entry the way
// people who signed up together do. Every entry has an eventEntries record.

export interface AttendeeRow {
  id: string;
  row: EventAttendeeDocument;
}

export interface DrawnEntry {
  entryId: string;
  name: string;
  /** Null when the entry has no record yet. */
  existing: EventEntryDocument | null;
  /** The bookings in it. Two people on one booking can play alone. */
  members: AttendeeRow[];
}

export interface SavedEntry {
  id: string;
  entry: EventEntryDocument;
}

export interface ContestDraw {
  entries: DrawnEntry[];
  /** People who hold a place but are in no pair or team. */
  leftOut: number;
}

/** Everyone who plays alone, earliest booking first. */
export function drawPeople(
  attendees: readonly AttendeeRow[], saved: readonly SavedEntry[]
): ContestDraw {
  const records = new Map(saved.map(({id, entry}) => [id, entry]));
  return {
    leftOut: 0,
    entries: byBooking(attendees).flatMap((attendee) =>
      Array.from({length: placesOf(attendee.row)}, (_, seat) => {
        const {displayName, guestNames} = attendee.row;
        const entryId = personEntryId(attendee.id, seat);
        return {
          entryId,
          name: (seat === 0 ? displayName :
            guestNames?.[seat - 1] ?? `${displayName} +${seat}`).slice(0, 80),
          existing: records.get(entryId) ?? null,
          members: [attendee],
        };
      })),
  };
}

/**
 * The host's groups as entries. A group keeps the entry most of its members
 * signed up with; people who booked without an account come with their team.
 */
export function drawTeams({
  attendees, groups, saved, settings, newEntryId,
}: {
  attendees: readonly AttendeeRow[];
  /** Account ids in each group, in group order. */
  groups: ReadonlyArray<readonly string[]>;
  saved: readonly SavedEntry[];
  settings: EventRunSettings["entry"];
  newEntryId: () => string;
}): ContestDraw {
  const rows = byBooking(attendees);
  const byUid = new Map(rows.flatMap((attendee) => attendee.row.linkedUid ?
    [[attendee.row.linkedUid, attendee] as const] : []));
  const grouped = new Set(groups.flat());
  const cameTogether = entryMembers(rows.map((attendee) =>
    ({...attendee.row, attendee})), settings.maxMembers);
  // Members the grouping engine can't see, because they have no account.
  const unseen = new Map([...cameTogether].map(([key, members]) => [key,
    members.map(({attendee}) => attendee).filter(({row}) =>
      !row.linkedUid || !grouped.has(row.linkedUid))] as const));

  const used = new Set<string>();
  const teams = groups.map((uids) => {
    const members = uids.flatMap((uid) => byUid.get(uid) ?? []);
    const key = commonKey(members, used);
    if (key !== null) used.add(key);
    return {key, members: [...members, ...unseen.get(key ?? "") ?? []]};
  });
  for (const [key, members] of unseen) {
    if (!used.has(key) && members.length > 0) teams.push({key, members});
  }

  const savedByKey = new Map(saved.map((record) =>
    [entryKey(record.id), record]));
  const names: Array<Pick<EventEntryDocument, "name" | "status">> =
    saved.map(({entry}) => entry);
  const entries = teams.filter(({members}) => members.length > 0)
    .map(({key, members}): DrawnEntry => {
      const record = key === null ? undefined : savedByKey.get(key);
      if (record) {
        return {entryId: record.id, name: record.entry.name,
          existing: record.entry, members};
      }
      // A name from an imported guest list, unless another team has it.
      const label = key === null ? undefined : members
        .find(({row}) => entryKey(row.arrivalGroup) === key)
        ?.row.arrivalGroup?.trim().slice(0, 80);
      const name = entryName(names.some((other) =>
        other.status !== "withdrawn" && entryKey(other.name) === key) ?
        undefined : label, settings.kind, names);
      names.push({name, status: "locked"});
      return {entryId: newEntryId(), name, existing: null, members};
    });
  const playing = new Set(entries.flatMap((entry) =>
    entry.members.map(({id}) => id)));
  return {entries, leftOut: rows.filter(({id}) => !playing.has(id)).length};
}

function byBooking(attendees: readonly AttendeeRow[]): AttendeeRow[] {
  const bookedAt = ({row}: AttendeeRow) => row.registeredAt?.toMillis() ?? 0;
  return attendees.filter(({row}) => holdsPlace(row)).sort((a, b) =>
    bookedAt(a) - bookedAt(b) || a.id.localeCompare(b.id));
}

/** The entry most of these people came with that no other group has taken. */
function commonKey(
  members: readonly AttendeeRow[], used: ReadonlySet<string>
): string | null {
  const counts = new Map<string, number>();
  for (const {row} of members) {
    const key = entryKey(row.arrivalGroup);
    if (key !== null && !used.has(key)) {
      counts.set(key, (counts.get(key) ?? 0) + 1);
    }
  }
  return [...counts].sort((a, b) => b[1] - a[1])[0]?.[0] ?? null;
}
