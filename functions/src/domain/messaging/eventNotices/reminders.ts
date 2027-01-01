import * as admin from "firebase-admin";
import type {EventAttendeeDocument, EventDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {isEventPubliclyAccessible} from "../../events/eventPublicationAccess";
import {eventParticipationId} from
  "../../../platform/access/relationshipDocuments";
import {messageReachesApp} from "../../../platform/messaging/sendMessage";
import {MOMENTS_COLLECTION, momentFromDocument} from
  "../moments/momentDocuments";
import type {MomentRunnerDeps} from "../moments/momentRunner";
import {runOrganizerMomentSweep} from "../moments/momentSchedule";
import {eventStartReminder} from "../moments/momentTemplates";
import {lanesFor} from "../transactional/config";
import {peopleWithPlaces, type Person, rowPlace} from "./people";
import {tellPeople, type TellPeopleDeps, tellPeopleDeps} from "./tellPeople";

/** The earliest a host can ask for the reminder that we look for. */
const LOOK_AHEAD_MILLIS = 24 * 60 * 60_000;
const MAX_EVENTS = 500;

/**
 * Reminds the guests the app's own reminder can't reach. It follows that
 * reminder's record (moments), so a host who paused or moved it decides for
 * everyone. Reads nothing while no way to send is switched on.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {TellPeopleDeps} deps Senders; tests replace them.
 * @return {Promise<number>} How many were newly reminded.
 */
export async function remindGuestsWithoutTheApp(
  db: FirebaseFirestore.Firestore = admin.firestore(),
  deps: TellPeopleDeps = tellPeopleDeps,
): Promise<number> {
  if (lanesFor(deps.config(), "eventReminder").length === 0) return 0;
  const now = deps.now();
  const soon = await db.collection("events")
    .where("status", "==", "active")
    .where("startTime", ">", admin.firestore.Timestamp.fromMillis(now))
    .where("startTime", "<=",
      admin.firestore.Timestamp.fromMillis(now + LOOK_AHEAD_MILLIS))
    .limit(MAX_EVENTS).get();
  let reminded = 0;
  for (const doc of soon.docs) {
    const event = doc.data() as EventDocument;
    const startsAt = event.startTime.toMillis();
    if (!event.organizerId || !isEventPubliclyAccessible(event) ||
        now < startsAt + (await offsetMillis(db, doc.id) ?? Infinity)) {
      continue;
    }
    const people = await peopleWithPlaces(db, doc.id, event);
    const missed = await Promise.all(people.map((person) =>
      missedByTheApp(db, doc.id, person)));
    reminded += await tellPeople(db, {eventId: doc.id, event,
      kind: "reminder", occurrence: `reminder:${startsAt}`},
    people.filter((_, index) => missed[index]), deps);
  }
  return reminded;
}

/** How long before the start the app reminds, or null when it doesn't. */
async function offsetMillis(db: FirebaseFirestore.Firestore,
  eventId: string): Promise<number | null> {
  const {momentId} = eventStartReminder({eventId});
  const stored = (await db.collection(MOMENTS_COLLECTION).doc(momentId).get())
    .data();
  const moment = stored ? momentFromDocument(stored) : null;
  return moment && (moment.status === "armed" || moment.status === "done") &&
    moment.initiation.kind === "anchored" ?
    moment.initiation.offsetMinutes * 60_000 : null;
}

/** Holds a place, and the app's reminder doesn't ring for them. */
async function missedByTheApp(db: FirebaseFirestore.Firestore,
  eventId: string, {uid, attendeeId}: Person): Promise<boolean> {
  const [row, booking] = await Promise.all([
    attendeeId === null ? null :
      db.collection("eventAttendees").doc(attendeeId).get(),
    uid === null ? null : db.collection("eventBookings")
      .doc(eventParticipationId(eventId, uid)).get(),
  ]);
  const booked = booking?.data()?.status === "signedUp";
  const attendee = row?.data() as EventAttendeeDocument | undefined;
  // Someone already inside knows it is starting.
  if (attendee?.status === "checkedIn" || !booked &&
      (!attendee || rowPlace(attendee) !== "held")) return false;
  return !booked || !await messageReachesApp(db,
    {type: "eventReminder", uid: uid!});
}

/**
 * The five-minute sweep: the moments, which include the app's own reminders,
 * and the reminders for guests they can't reach. Neither waits for the other.
 */
export async function sweepMomentsAndReminders(runner: MomentRunnerDeps):
  Promise<void> {
  const work = await Promise.allSettled([
    runOrganizerMomentSweep(runner), remindGuestsWithoutTheApp()]);
  for (const result of work) {
    if (result.status === "rejected") throw result.reason;
  }
}
