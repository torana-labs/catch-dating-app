import type {EventAttendeeDocument, EventDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {defineProjections} from "../../../platform/dispatch/runtime";
import {peopleWithPlaces, rowPlace} from "./people";
import {type News, tellPeople, type TellPeopleDeps, tellPeopleDeps} from
  "./tellPeople";

type Data = FirebaseFirestore.DocumentData | undefined;
type EventNews = Pick<News, "kind" | "occurrence" | "planChangeRevision">;

/**
 * What a write to an event gives its guests to hear. The host's save decides
 * what counts as a change (planChangeRevision, domain/events/mutateEvent.ts),
 * so editing the description or the photos tells nobody.
 */
export function eventNewsDue(before: Data, after: Data): EventNews | null {
  if (!before || !after || before.status === "cancelled") return null;
  if (after.status === "cancelled") {
    return {kind: "cancelled", occurrence: "cancelled"};
  }
  const revision = Number(after.planChangeRevision ?? 0);
  return revision > Number(before.planChangeRevision ?? 0) ?
    {kind: "changed", occurrence: `changed:${revision}`,
      planChangeRevision: revision} : null;
}

/** Tells everyone with a place that their event changed or was cancelled. */
export async function eventChanged(db: FirebaseFirestore.Firestore,
  eventId: string, before: Data, after: Data,
  deps: TellPeopleDeps = tellPeopleDeps): Promise<number> {
  const news = eventNewsDue(before, after);
  const event = after as EventDocument | undefined;
  if (!news || !event?.organizerId) return 0;
  return tellPeople(db, {eventId, event, ...news},
    await peopleWithPlaces(db, eventId, event), deps);
}

/**
 * Whether a write gave a guest who signed in on the web a place of their own.
 * An app booking is confirmed in the app, and a place another platform sold
 * is confirmed there.
 */
export function placeJustBooked(before: Data, after: Data): boolean {
  const row = after as EventAttendeeDocument | undefined;
  return row?.status === "registered" && Boolean(row.linkedUid) &&
    row.source !== "catchBooking" && row.source !== "providerSync" &&
    !(before && before.linkedUid &&
      rowPlace(before as EventAttendeeDocument) === "held");
}

/** Tells a guest their web booking is confirmed. */
export async function placeBooked(db: FirebaseFirestore.Firestore,
  attendeeId: string, before: Data, after: Data,
  deps: TellPeopleDeps = tellPeopleDeps): Promise<number> {
  if (!placeJustBooked(before, after)) return 0;
  const row = after as EventAttendeeDocument;
  const event = (await db.collection("events").doc(row.eventId).get())
    .data() as EventDocument | undefined;
  // Someone let in at the door doesn't need to hear that they are coming.
  if (!event?.organizerId || event.status === "cancelled" ||
      event.startTime.toMillis() <= deps.now()) return 0;
  return tellPeople(db, {eventId: row.eventId, event, kind: "booked",
    // Booking again after giving up a place is news again.
    occurrence: `booked:${row.updatedAt.toMillis()}`},
  [{uid: row.linkedUid, attendeeId, email: row.email ?? null,
    phoneE164: row.phoneE164 ?? null}], deps);
}

/**
 * Convergent: each person's record is worked out from the event, the person
 * and what happened, and made before anything is sent. It runs from the
 * write rather than the host's save, so the host never waits for it, a crash
 * is retried, and every way an event can be cancelled is heard.
 */
export const eventNoticeEventProjections = defineProjections("events", [{
  id: "eventNotices",
  kind: "projection",
  timeoutSeconds: 300,
  when: ({before, after}) => eventNewsDue(before, after) !== null,
  run: (change, ctx) => eventChanged(ctx.db, change.documentId,
    change.before, change.after),
}]);

export const eventNoticeAttendeeProjections = defineProjections(
  "eventAttendees", [{
    id: "eventNotices",
    kind: "projection",
    when: ({before, after}) => placeJustBooked(before, after),
    run: (change, ctx) => placeBooked(ctx.db, change.documentId,
      change.before, change.after),
  }]);
