import {Timestamp} from "firebase-admin/firestore";
import {contractFixture} from "../../platform/testing/contractFixtures";
import {FakeFirestore, FakeSnapshot, type FakeData} from
  "../../platform/testing/fakeFirestore";
import {EventAttendanceDispositionStore} from "./attendanceDispositionStore";

// One valid event with a guest list, for the guest report's tests. The shared
// fake keeps no creation time, which the attendance report binds its evidence
// to, so every document here was created at the same instant.
Object.defineProperty(FakeSnapshot.prototype, "createTime",
  {configurable: true, get: () => Timestamp.fromMillis(1)});

export const ORGANIZER = "org-one";
export const EVENT = "event-one";
export const OWNER = "owner-uid";
export const MANAGER = "member-uid";
export const STARTS = Date.UTC(2026, 11, 20, 1, 30);
export const ENDS = Date.UTC(2026, 11, 20, 4, 30);
export const BEFORE_END = STARTS + 60_000;
export const AFTER_END = ENDS + 60_000;

const at = (value: number) => Timestamp.fromMillis(value);

/** A guest-list row; by default imported, with no profile and no booking. */
export function attendee(changes: FakeData = {}): FakeData {
  const row: FakeData = {eventId: EVENT, organizerId: ORGANIZER,
    displayName: "Asha Example", source: "hostImport", status: "registered",
    linkedUid: null, phoneE164: null, email: null, externalReference: null,
    arrivalGroup: null, ticketType: null, importId: null, sourceRowId: null,
    createdAt: at(STARTS - 1000), updatedAt: at(STARTS - 1000),
    registeredAt: at(STARTS - 1000), waitlistedAt: null, checkedInAt: null,
    cancelledAt: null, checkedInBy: null, linkedAt: null, ...changes};
  return {...row, searchName: String(row.displayName).toLowerCase()};
}

export const checkedIn = (changes: FakeData = {}): FakeData =>
  attendee({status: "checkedIn", checkedInAt: at(STARTS + 30_000),
    checkedInBy: MANAGER, ...changes});

/** The event, its organizer and these guests, by attendee id. */
export function eventWithGuests(guests: Record<string, FakeData>,
  event: FakeData = {}): FakeFirestore {
  return new FakeFirestore({
    [`events/${EVENT}`]: {...contractFixture("event_doc"),
      organizerId: ORGANIZER, name: "Harbor Lane Run",
      startTime: at(STARTS), endTime: at(ENDS), ...event},
    [`organizers/${ORGANIZER}`]: {...contractFixture("organizer_doc"),
      hostUserId: OWNER, ownerUserId: OWNER, hostUserIds: [OWNER, MANAGER]},
    ...Object.fromEntries(Object.entries(guests).map(([id, row]) =>
      [`eventAttendees/${id}`, row])),
  });
}

/** Records a no-show the way the Host app's close-out does. */
export async function recordNoShow(db: FakeFirestore, attendeeId: string,
  now = AFTER_END): Promise<void> {
  const store = new EventAttendanceDispositionStore(db.asFirestore(),
    () => now);
  const context = {mode: "live" as const, eventId: EVENT,
    organizerId: ORGANIZER};
  const {view} = await store.get(MANAGER, {context, attendeeId});
  await store.recordNoShow(MANAGER, {expectedSourceHash: view.sourceHash,
    command: {kind: "recordNoShow", context, eventId: EVENT,
      operationId: `close-${attendeeId}`, payload: {attendeeId,
        expectedAttendanceRevision: view.attendance.revision,
        expectedDispositionRevision: view.disposition.revision,
        decision: {kind: "record", evidence: {kind: "hostConfirmed"}}}}});
}
