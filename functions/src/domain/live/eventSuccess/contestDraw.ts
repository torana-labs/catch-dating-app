import type {
  EventAttendeeDocument,
  EventEntryDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import type {EventRunSettings} from "../../formats/eventRunSettings";
import {entryKey, entryMembers, entryName, holdsPlace, placesOf} from
  "./entryGroups";
import {personEntryId, refuse} from "./contestStore";

// Who takes part. Someone who plays alone is their own entry. Pairs and teams
// are the groups the host made. Every entry has an eventEntries record that
// says who is in it. Who guests came with is theirs to say, so the draw reads
// that and never changes it.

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

  const savedByKey = new Map(saved.map((record) =>
    [entryKey(record.id), record]));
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

  const claimed = new Set([...used].flatMap((key) =>
    savedByKey.get(key)?.id ?? []));
  const names: Array<Pick<EventEntryDocument, "name" | "status">> =
    saved.map(({entry}) => entry);
  const entries = teams.filter(({members}) => members.length > 0)
    .map(({key, members}): DrawnEntry => {
      const record = key !== null && savedByKey.get(key) ||
        drawnBefore(members, saved, claimed);
      if (record) {
        claimed.add(record.id);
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
  for (const {name, members} of entries) {
    const places = members.reduce((sum, {row}) => sum + placesOf(row), 0);
    if (places > settings.maxMembers) {
      throw refuse("entryTooBig", `${name} has ${places} people, and a ` +
        `${settings.kind} has at most ${settings.maxMembers}. Change the ` +
        "groups first.");
    }
  }
  const playing = new Set(entries.flatMap((entry) =>
    entry.members.map(({id}) => id)));
  return {entries, leftOut: rows.filter(({id}) => !playing.has(id)).length};
}

/**
 * One row for each booking. Someone on the guest list who also booked in the
 * app has two rows and one place; the row that says who they came with counts.
 */
function byBooking(attendees: readonly AttendeeRow[]): AttendeeRow[] {
  const bookedAt = ({row}: AttendeeRow) => row.registeredAt?.toMillis() ?? 0;
  const rows = attendees.filter(({row}) => holdsPlace(row)).sort((a, b) =>
    bookedAt(a) - bookedAt(b) || a.id.localeCompare(b.id));
  const own = new Map<string, AttendeeRow>();
  for (const attendee of rows) {
    const {linkedUid, arrivalGroup} = attendee.row;
    if (!linkedUid) continue;
    const kept = own.get(linkedUid);
    if (!kept || !kept.row.arrivalGroup && arrivalGroup) {
      own.set(linkedUid, attendee);
    }
  }
  return rows.filter((attendee) => !attendee.row.linkedUid ||
    own.get(attendee.row.linkedUid) === attendee);
}

/** The entry most of these people had in the last draw, if it's still free. */
function drawnBefore(
  members: readonly AttendeeRow[], saved: readonly SavedEntry[],
  claimed: ReadonlySet<string>
): SavedEntry | undefined {
  const ids = new Set(members.map(({id}) => id));
  const shared = ({entry}: SavedEntry) =>
    entry.attendeeIds?.filter((id) => ids.has(id)).length ?? 0;
  return saved.filter((record) => !claimed.has(record.id) &&
    shared(record) > 0).sort((a, b) => shared(b) - shared(a))[0];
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
