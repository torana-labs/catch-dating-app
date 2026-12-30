import {BRAND} from "../../../platform/generated/brand";
import type {EventDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {validateEventRunUpdateDocument} from
  "../../../platform/generated/validators/eventRunUpdateDocument";
import {destinationPath, eventDestination} from
  "../../../platform/links/destinations";
import {eventTitleLabel} from "../../../platform/profiles/eventLabels";
import {leadFirstName} from "../catchMessaging/catchTemplates";
import type {MessageTypeDefinition} from "../transactional/registry";
import {EVENT_RUN_UPDATES, type Get, hasPlace, readUpdateWords, runningEvent}
  from "./readUpdate";
import type {UpdateWords} from "./words";
import {readRecordIfAny} from
  "../../../platform/records/checkedReads";
import {validateEventAttendeeDocument} from
  "../../../platform/generated/validators/eventAttendeeDocument";
import {validateOrganizerDocument} from
  "../../../platform/generated/validators/organizerDocument";

/** The email a guest gets when their phone can't be reached by the app. */
export function renderEventRunEmail({words, eventId, event, organizerName,
  guestName}: {
  words: UpdateWords;
  eventId: string;
  event: EventDocument;
  organizerName: string | null;
  guestName: string | null;
}): {subject: string; text: string} {
  const title = eventTitleLabel(event);
  const runtimeId = event.runtimeAccess?.enabled === true ?
    event.runtimeAccess.publicRuntimeId : null;
  const path = destinationPath(runtimeId ?
    eventDestination("eventRuntime", runtimeId) :
    eventDestination("event", eventId));
  return {
    subject: `${title}: ${words.headline}`,
    text: [
      `Hi ${leadFirstName(guestName)},`,
      "",
      words.text,
      "",
      `Follow the event here: ${BRAND.web.origin}${path}`,
      "",
      `You're getting this because you have a place at ${title}. ` +
        `${BRAND.name} sends it for ${organizerName ?? "the organizer"}.`,
    ].join("\n"),
  };
}

/** News of a running event for one guest: the eventRunUpdates record. */
export const eventRunUpdateMessage: MessageTypeDefinition = {
  type: "eventRunUpdate",
  lanes: ["email"],
  resolve: async ({db, tx, context, now, account}) => {
    const stop = (reason: string) => ({kind: "stop" as const, reason});
    const update = (await tx.get(db.collection(EVENT_RUN_UPDATES)
      .doc(context.subjectId))).data();
    if (!validateEventRunUpdateDocument(update)) return stop("updateGone");
    const [eventSnap, attendeeSnap, organizerSnap] = await Promise.all([
      tx.get(db.collection("events").doc(update.eventId)),
      tx.get(db.collection("eventAttendees").doc(update.attendeeId)),
      tx.get(db.collection("organizers").doc(update.organizerId)),
    ]);
    const event = runningEvent(eventSnap.data());
    if (!event) return stop("eventUnavailable");
    const attendee = readRecordIfAny(attendeeSnap,
      validateEventAttendeeDocument);
    if (!attendee || !hasPlace(attendee) ||
        (attendee.linkedUid ?? null) !== update.uid) {
      return stop("noPlace");
    }
    const contact = update.uid === null ? null : await account(update.uid);
    if (update.uid !== null && (!contact || contact.disabled)) {
      return stop("accountUnavailable");
    }
    const words = await readUpdateWords(db, ((target: never) =>
      tx.get(target)) as Get, update, event, now);
    if (!words) return stop("outOfDate");
    const organizer = readRecordIfAny(organizerSnap, validateOrganizerDocument);
    return {
      kind: "ready",
      content: {email: renderEventRunEmail({words, eventId: update.eventId,
        event, organizerName: organizer?.name?.trim() || null,
        guestName: attendee.displayName})},
      recipient: {email: contact?.email ?? attendee.email ?? null,
        phoneE164: null},
    };
  },
  billedTo: async ({db, context}) => {
    const update = (await db.collection(EVENT_RUN_UPDATES)
      .doc(context.subjectId).get()).data();
    return validateEventRunUpdateDocument(update) ?
      {organizerId: update.organizerId, eventId: update.eventId} : null;
  },
};
