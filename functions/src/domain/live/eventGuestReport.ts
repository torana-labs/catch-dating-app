import {FieldPath, Timestamp, type Firestore} from "firebase-admin/firestore";
import {invalidSource} from "./eventSuccess/operations/groupProgressSource";
import type {EventAttendeeDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {attendanceEventAuthority} from "./attendanceDispositionReader";
import {buildEventAttendanceReport, type Report} from "./attendanceReport";

// Who came to one event, by name: the attendance report's own classification
// joined to the guest list it was made from. Agents and the Host app's guest
// list CSV (surfaces/host/hostReadModels/exportEventReport.ts) read it.

type Classification = Report["members"][number]["classification"];

/**
 * Where one guest stands. no_show is only ever a recorded no-show. A guest
 * nobody has marked is unresolved, also after the event ends.
 */
export type EventGuestStatus = "checked_in" | "no_show" | "unresolved" |
  "waitlisted" | "invited" | "cancelled";

/** One guest-list row. The name is as the organizer has it. */
export interface EventGuest {
  attendeeId: string;
  name: string;
  status: EventGuestStatus;
  /** Places the row holds: the guest and anyone arriving with them. */
  partySize: number;
  /** The names of those arriving with them, when the booking gave any. */
  guestNames: string[];
  ticketType: string | null;
  source: EventAttendeeDocument["source"];
  registeredAtMillis: number | null;
  waitlistedAtMillis: number | null;
  checkedInAtMillis: number | null;
  cancelledAtMillis: number | null;
}

export interface EventGuestTotals {
  /** Guests with a place: checkedIn, noShow and unresolved together. */
  guests: number;
  /** Places those guests hold, with the people they bring. */
  places: number;
  checkedIn: number;
  noShow: number;
  unresolved: number;
  waitlisted: number;
  invited: number;
  /** Cancelled places, and every unmarked place of a cancelled event. */
  cancelled: number;
}

export interface EventGuestReport {
  event: {
    eventId: string;
    name: string | null;
    startsAtMillis: number | null;
    endsAtMillis: number | null;
    isOver: boolean;
    isCancelled: boolean;
  };
  totals: EventGuestTotals;
  guests: EventGuest[];
}

function statusOf(classification: Classification): EventGuestStatus {
  switch (classification.kind) {
  case "attended": return "checked_in";
  case "recordedNoShow": return "no_show";
  case "unresolved": return "unresolved";
  case "notExpected":
    return classification.reason === "eventCancelled" ? "cancelled" :
      classification.reason;
  }
}

const millis = (value: unknown): number | null =>
  value instanceof Timestamp ? value.toMillis() : null;

const total = (counts: Record<string, number>): number =>
  Object.values(counts).reduce((sum, count) => sum + count, 0);

/**
 * One event's guest report, for someone who runs its organizer's door or
 * may see its guests; a caller that shows more than names asks for guests
 * itself. Refuses anyone else, and a guest list past the attendance report's limit
 * ("resource-exhausted").
 * @param {Firestore} db Firestore.
 * @param {object} input The actor, the organizer, the event and the time.
 * @return {Promise<EventGuestReport>} The report.
 */
export async function readEventGuestReport(db: Firestore, input: {
  actorUid: string; organizerId: string; eventId: string; nowMillis: number;
}): Promise<EventGuestReport> {
  const {actorUid, organizerId, eventId, nowMillis} = input;
  const context = {mode: "live" as const, eventId, organizerId};
  return db.runTransaction(async (tx) => {
    const [eventSnap, organizerSnap, planSnap] = await tx.getAll(
      db.collection("events").doc(eventId),
      db.collection("organizers").doc(organizerId),
      db.collection("eventSuccessPlans").doc(eventId));
    const authority = attendanceEventAuthority(actorUid, context, eventSnap,
      organizerSnap, planSnap, ["door", "guests"]);
    const report = await buildEventAttendanceReport(db, tx, authority,
      nowMillis);
    // The same rows in the same snapshot, for what the report leaves out.
    const rows = await tx.get(db.collection("eventAttendees")
      .where("eventId", "==", eventId).orderBy(FieldPath.documentId())
      .limit(report.members.length + 1)
      .select("displayName", "partySize", "guestNames", "ticketType",
        "source", "registeredAt", "waitlistedAt", "checkedInAt",
        "cancelledAt"));
    const rowById = new Map(rows.docs.map((row) => [row.id, row.data()]));
    const guests = report.members.map(({attendeeId, classification}) => {
      const row = rowById.get(attendeeId);
      if (!row) throw invalidSource();
      const status = statusOf(classification);
      return {attendeeId, name: String(row.displayName), status,
        partySize: typeof row.partySize === "number" ? row.partySize : 1,
        guestNames: Array.isArray(row.guestNames) ?
          row.guestNames.map(String) : [],
        ticketType: typeof row.ticketType === "string" ? row.ticketType : null,
        source: row.source as EventGuest["source"],
        registeredAtMillis: millis(row.registeredAt),
        waitlistedAtMillis: millis(row.waitlistedAt),
        checkedInAtMillis: status === "checked_in" ?
          millis(row.checkedInAt) : null,
        cancelledAtMillis: millis(row.cancelledAt)};
    });
    const {counts, closure} = report;
    const checkedIn = counts.attended;
    const noShow = total(counts.recordedNoShow);
    const unresolved = total(counts.unresolved);
    const name = eventSnap.data()?.name;
    return {
      event: {eventId,
        name: typeof name === "string" && name.trim() ? name : null,
        startsAtMillis: millis(eventSnap.data()?.startTime),
        endsAtMillis: millis(eventSnap.data()?.endTime),
        isOver: closure.kind === "scheduledEnd" ||
          closure.kind === "runtimeComplete",
        isCancelled: closure.kind === "cancelled"},
      totals: {guests: checkedIn + noShow + unresolved,
        places: guests.reduce((sum, guest) =>
          ["checked_in", "no_show", "unresolved"].includes(guest.status) ?
            sum + guest.partySize : sum, 0),
        checkedIn, noShow, unresolved,
        waitlisted: counts.notExpected.waitlisted,
        invited: counts.notExpected.invited,
        cancelled: counts.notExpected.cancelled +
          counts.notExpected.eventCancelled},
      guests,
    };
  }, {readOnly: true});
}
