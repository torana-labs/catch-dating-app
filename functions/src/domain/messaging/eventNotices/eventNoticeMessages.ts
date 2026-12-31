import type {EventAttendeeDocument, EventBookingDocument, EventDocument,
  EventRunUpdateDocument, OrganizerDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {validateEventRunUpdateDocument} from
  "../../../platform/generated/validators/eventRunUpdateDocument";
import {eventParticipationId} from
  "../../../platform/access/relationshipDocuments";
import {EVENT_RUN_UPDATES, isPractice} from "../eventRunUpdates/readUpdate";
import type {MessageTypeDefinition} from "../transactional/registry";
import {bookingPlace, type NoticeKind, noticeTypes, rowPlace} from
  "./people";
import {renderEventNotice} from "./words";

/** Why the news is no longer worth sending, or null while it is. */
function outOfDate(kind: NoticeKind, event: EventDocument,
  update: Pick<EventRunUpdateDocument, "planChangeRevision">, now: number): string | null {
  const ends = event.endTime?.toMillis() ?? event.startTime.toMillis();
  if (now >= ends) return "eventOver";
  if (kind === "cancelled") {
    return event.status === "cancelled" ? null : "eventNotCancelled";
  }
  if (event.status === "cancelled") return "eventCancelled";
  if (kind === "reminder" && now >= event.startTime.toMillis()) {
    return "eventStarted";
  }
  // Two edits in a row are one piece of news: the later message says it all.
  if (kind === "changed" && (event.planChangeRevision ?? 0) >
      (update.planChangeRevision ?? 0)) return "changedAgain";
  return null;
}

/**
 * One kind of event news for one person: the eventRunUpdates record says who
 * and what, and the words come from the event as it is when it goes out.
 * @param {NoticeKind} kind The news.
 * @return {MessageTypeDefinition} Its message type.
 */
function eventNotice(kind: NoticeKind): MessageTypeDefinition {
  return {
    type: noticeTypes[kind],
    lanes: kind === "reminder" ? ["whatsapp"] : ["email", "whatsapp"],
    resolve: async ({db, tx, context, now, account}) => {
      const stop = (reason: string) => ({kind: "stop" as const, reason});
      const update = (await tx.get(db.collection(EVENT_RUN_UPDATES)
        .doc(context.subjectId))).data();
      if (!validateEventRunUpdateDocument(update) || update.kind !== kind ||
          update.uid !== context.uid) return stop("updateGone");
      const {eventId, uid, attendeeId} = update;
      const [eventSnap, organizerSnap, rowSnap, bookingSnap, deletedSnap] =
        await Promise.all([
          tx.get(db.collection("events").doc(eventId)),
          tx.get(db.collection("organizers").doc(update.organizerId)),
          attendeeId === null ? null :
            tx.get(db.collection("eventAttendees").doc(attendeeId)),
          uid === null ? null : tx.get(db.collection("eventBookings")
            .doc(eventParticipationId(eventId, uid))),
          uid === null ? null :
            tx.get(db.collection("deletedUsers").doc(uid)),
        ]);
      const event = eventSnap.data() as EventDocument | undefined;
      if (!event || isPractice(event)) return stop("eventUnavailable");
      const old = outOfDate(kind, event, update, now);
      if (old) return stop(old);

      const row = rowSnap?.data() as EventAttendeeDocument | undefined;
      const booking = bookingSnap?.data() as EventBookingDocument | undefined;
      if (attendeeId !== null &&
          (!row || (row.linkedUid ?? null) !== uid)) return stop("noPlace");
      const place = (row && rowPlace(row)) ??
        (booking && bookingPlace(booking)) ?? null;
      // A cancelled event gives its places back before everyone has heard.
      if (kind !== "cancelled" && (place === null ||
          place === "waiting" && kind !== "changed")) return stop("noPlace");

      const contact = uid === null ? null : await account(uid);
      if (deletedSnap?.exists || uid !== null &&
          (!contact || contact.disabled)) return stop("accountUnavailable");
      const organizer = organizerSnap.data() as OrganizerDocument | undefined;
      return {
        kind: "ready",
        content: renderEventNotice({kind, eventId, event,
          organizerName: organizer?.name?.trim() || null,
          guestName: row?.displayName ?? contact?.displayName ?? null,
          waiting: place === "waiting", places: row?.partySize ?? 1}),
        recipient: {
          email: contact?.email ?? row?.email ?? null,
          phoneE164: contact?.phoneE164 ?? row?.phoneE164 ?? null,
        },
      };
    },
    billedTo: async ({db, context}) => {
      const update = (await db.collection(EVENT_RUN_UPDATES)
        .doc(context.subjectId).get()).data();
      return validateEventRunUpdateDocument(update) ?
        {organizerId: update.organizerId, eventId: update.eventId} : null;
    },
  };
}

export const bookingConfirmedMessage = eventNotice("booked");
export const eventChangedMessage = eventNotice("changed");
export const eventCancelledMessage = eventNotice("cancelled");
export const eventReminderMessage = eventNotice("reminder");
