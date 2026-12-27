import type {EventDocument} from
  "../generated/firestoreAdminTypes";

/**
 * Program events: a wedding's Sangeet or an offsite's dinner, kept in
 * `events` with `publicationState: "program"` (contracts/firestore/
 * events.schema.json).
 *
 * The program owns their guests, staff, invitations and door. So the ordinary
 * event paths (search, public pages, booking, tickets, broadcasts, the event
 * list, organizer totals) treat them as absent, and only code under
 * `programs/` reads and writes them. This module is the one place that says
 * which events those are.
 */
export function isProgramEvent(event: unknown): boolean {
  return event !== null && typeof event === "object" &&
    (event as {publicationState?: unknown}).publicationState === "program";
}

/** The rows of an events query that are not program events. */
export function withoutProgramEvents<
  T extends {data(): FirebaseFirestore.DocumentData | undefined}
>(docs: readonly T[]): T[] {
  return docs.filter((doc) => !isProgramEvent(doc.data()));
}

type ProgramDetails = NonNullable<EventDocument["programDetails"]>;

/**
 * A program event in the program's own words: what planners, staff and guests
 * call a function. Code under `programs/` works with this shape and leaves
 * the event's field names to this module. A function's id is its event's id.
 */
export interface ProgramFunction {
  programId: string;
  organizerId: string;
  name: string;
  startsAt: FirebaseFirestore.Timestamp;
  endsAt: FirebaseFirestore.Timestamp;
  venueName: string;
  venueLocation: NonNullable<EventDocument["meetingLocation"]> | null;
  venueNotes: string | null;
  dressCode: string | null;
  instructions: string | null;
  invitationMode: ProgramDetails["invitationMode"];
  checkInEnabled: boolean;
  expectedCount: number | null;
  checkedInCount: number | null;
  status: "scheduled" | "completed" | "cancelled";
  createdAt: FirebaseFirestore.Timestamp;
  updatedAt: FirebaseFirestore.Timestamp;
  anonymizedAt: FirebaseFirestore.Timestamp | null;
  revision: number;
}

/**
 * Reads a function from its event.
 * @param {FirebaseFirestore.DocumentData|undefined} data The event's data.
 * @return {ProgramFunction|undefined} The function, or undefined when the
 *   event is absent or is not a program's.
 */
export function programFunctionOf(
  data: FirebaseFirestore.DocumentData | undefined
): ProgramFunction | undefined {
  if (!isProgramEvent(data)) return undefined;
  const event = data as EventDocument;
  const details = event.programDetails;
  if (!event.programId || !details) return undefined;
  return {
    programId: event.programId,
    organizerId: event.organizerId,
    name: event.name,
    startsAt: event.startTime,
    endsAt: event.endTime as FirebaseFirestore.Timestamp,
    venueName: event.meetingPoint ?? "",
    venueLocation: event.meetingLocation ?? null,
    venueNotes: details.venueNotes ?? null,
    dressCode: details.dressCode ?? null,
    instructions: details.instructions ?? null,
    invitationMode: details.invitationMode,
    checkInEnabled: details.checkInEnabled,
    expectedCount: details.expectedCount ?? null,
    checkedInCount: details.checkedInCount ?? null,
    status: event.status === "cancelled" ? "cancelled" :
      details.completed ? "completed" : "scheduled",
    createdAt: event.createdAt as FirebaseFirestore.Timestamp,
    updatedAt: event.updatedAt as FirebaseFirestore.Timestamp,
    anonymizedAt: details.anonymizedAt ?? null,
    revision: details.revision,
  };
}

/**
 * The event's own copy of its local start, which event lists sort and group
 * by. The start time stays the truth, so a zone change only rewrites these.
 */
export function programEventLocalStart(
  startsAt: FirebaseFirestore.Timestamp, timezone: string
): Pick<EventDocument,
  "eventLocalDate" | "eventLocalStartTime" | "eventTimezone"> {
  const parts = Object.fromEntries(new Intl.DateTimeFormat("en-GB", {
    timeZone: timezone, calendar: "gregory", hourCycle: "h23",
    year: "numeric", month: "2-digit", day: "2-digit", hour: "2-digit",
    minute: "2-digit",
  }).formatToParts(startsAt.toMillis()).map((part) =>
    [part.type, part.value]));
  return {
    eventLocalDate: `${parts.year}-${parts.month}-${parts.day}`,
    eventLocalStartTime: `${parts.hour}:${parts.minute}`,
    eventTimezone: timezone,
  };
}

/**
 * The whole event for one function. It never has bookings, seats, a price or
 * a public listing: the program owns its guests and its door.
 * @param {ProgramFunction} fn The function.
 * @param {string} timezone The program's time zone.
 * @param {EventDocument} [previous] The event being replaced.
 * @return {EventDocument} The event to store.
 */
export function programFunctionEvent(fn: ProgramFunction, timezone: string,
  previous?: EventDocument): EventDocument {
  const cancelled = fn.status === "cancelled";
  return {
    organizerId: fn.organizerId,
    name: fn.name,
    publicationState: "program",
    setupRevision: (previous?.setupRevision ?? 0) + 1,
    programId: fn.programId,
    programDetails: {
      invitationMode: fn.invitationMode,
      checkInEnabled: fn.checkInEnabled,
      completed: fn.status === "completed",
      venueNotes: fn.venueNotes,
      dressCode: fn.dressCode,
      instructions: fn.instructions,
      expectedCount: fn.expectedCount,
      checkedInCount: fn.checkedInCount,
      anonymizedAt: fn.anonymizedAt,
      revision: fn.revision,
    },
    startTime: fn.startsAt,
    endTime: fn.endsAt,
    ...programEventLocalStart(fn.startsAt, timezone),
    meetingPoint: fn.venueName,
    ...(fn.venueLocation ? {meetingLocation: fn.venueLocation} : {}),
    publicRegistrationEnabled: false,
    bookedCount: 0,
    checkedInCount: 0,
    waitlistedCount: 0,
    genderCounts: {},
    status: cancelled ? "cancelled" : "active",
    cancelledAt: cancelled ? previous?.cancelledAt ?? fn.updatedAt : null,
    cancellationReason: null,
    createdAt: fn.createdAt,
    updatedAt: fn.updatedAt,
  };
}

/**
 * More functions than any program has: a read of them all stops here, and one
 * transaction, which can write 500 documents, can still change each of them.
 */
export const PROGRAM_FUNCTION_LIMIT = 400;

/** What a program changes on a stored function outside its setup form. */
type ProgramFunctionPatch = Partial<Pick<ProgramFunction, "invitationMode" |
  "expectedCount" | "checkedInCount" | "venueNotes" | "anonymizedAt">>;

/**
 * An update for the function's counts, invitation mode or retention scrub.
 * It names single fields, so it can't undo a setup edit made alongside it.
 */
export function programFunctionUpdate(patch: ProgramFunctionPatch,
  revision: number, now: FirebaseFirestore.Timestamp):
  FirebaseFirestore.UpdateData<FirebaseFirestore.DocumentData> {
  return {
    ...Object.fromEntries(Object.entries(patch).map(([field, value]) =>
      [`programDetails.${field}`, value])),
    "programDetails.revision": revision,
    "updatedAt": now,
  };
}
