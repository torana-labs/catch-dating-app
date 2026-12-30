import * as admin from "firebase-admin";
import * as logger from "firebase-functions/logger";
import type {EventDocument, NewEventNewsDocument, OrganizerDocument,
  OrganizerFollowDocument} from "../../platform/generated/firestoreAdminTypes";
import {quietUntil} from "../../platform/messaging/quietHours";
import {messageReachesApp, sendMessage, type Message, type SendToDevice}
  from "../../platform/messaging/sendMessage";
import {eventDistanceLabel, eventTitleLabel} from
  "../../platform/profiles/eventLabels";
import {activityNotificationId, createActivityForActiveUserIfAbsent,
  type NotificationPreferenceDocument} from
  "../../platform/push/notifications";
import {isEventPubliclyAccessible} from "../events/eventPublicationAccess";
import {hasBlockingRelationship} from "../safety/blocking";
import {errorFacts} from "../../platform/callables/hiddenCause";

/**
 * Tells an organizer's followers about a new event. A follower's phone stays
 * silent at night: the event waits in newEventNews, and the follower update
 * job tells them at 8 am where they live. Each follower's Activity entry is
 * made once per event, and only making it rings, so a repeated or interrupted
 * run tells nobody twice.
 */

const NEWS = "newEventNews";
/** Longer than any run may take; after it, a run counts as interrupted. */
const RUN_MILLIS = 10 * 60 * 1000;
/** Events the job takes up in one go. */
const PER_RUN = 10;
/** Followers told at once. */
const AT_ONCE = 20;

export interface NewEventNewsDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => FirebaseFirestore.Timestamp;
  serverTimestamp: () => FirebaseFirestore.FieldValue;
  sendNotification?: SendToDevice;
  hasBlockingRelationship: typeof hasBlockingRelationship;
  pageSize: number;
}

export interface NewEvent {
  eventId: string;
  organizerId: string;
  authorUid: string;
}

export const newEventNewsDeps: NewEventNewsDeps = {
  firestore: () => admin.firestore(),
  now: () => admin.firestore.Timestamp.now(),
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
  hasBlockingRelationship,
  pageSize: 100,
};

const later = (deps: NewEventNewsDeps, millis: number) =>
  admin.firestore.Timestamp.fromMillis(deps.now().toMillis() + millis);

/**
 * Tells everyone who is awake, and leaves the rest for the morning. The event
 * is already saved, so a failure is logged and the job carries on from here.
 */
export async function announceNewEvent({eventId, organizerId,
  authorUid}: NewEvent, deps: NewEventNewsDeps = newEventNewsDeps):
  Promise<void> {
  try {
    const ref = deps.firestore().collection(NEWS).doc(eventId);
    const news: NewEventNewsDocument = {organizerId, authorUid,
      createdAt: deps.now(), dueAt: later(deps, RUN_MILLIS)};
    await ref.create(news);
    await tellFollowers(ref, news, deps);
  } catch (error) {
    logger.error("Failed to tell followers about a new event", {
      eventId, organizerId, error: errorFacts(error)});
  }
}

/** The events with followers whose morning has come, or an interrupted run. */
export async function sendDueNewEventNews(
  deps: NewEventNewsDeps = newEventNewsDeps): Promise<void> {
  const due = await deps.firestore().collection(NEWS)
    .where("dueAt", "<=", deps.now()).orderBy("dueAt").limit(PER_RUN).get();
  for (const {ref} of due.docs) {
    try {
      const news = await claim(ref, deps);
      if (news) await tellFollowers(ref, news, deps);
    } catch (error) {
      logger.error("News of an event will be tried again", {
        eventId: ref.id, error: errorFacts(error)});
    }
  }
}

/** Takes an event up for one run, or null when another run has it. */
async function claim(ref: FirebaseFirestore.DocumentReference,
  deps: NewEventNewsDeps): Promise<NewEventNewsDocument | null> {
  return deps.firestore().runTransaction(async (tx) => {
    const news = (await tx.get(ref)).data() as
      NewEventNewsDocument | undefined;
    if (!news || news.dueAt.toMillis() > deps.now().toMillis()) return null;
    tx.update(ref, {dueAt: later(deps, RUN_MILLIS)});
    return news;
  });
}

async function tellFollowers(ref: FirebaseFirestore.DocumentReference,
  news: NewEventNewsDocument, deps: NewEventNewsDeps): Promise<void> {
  const db = deps.firestore();
  const [eventSnap, organizerSnap] = await Promise.all([
    db.collection("events").doc(ref.id).get(),
    db.collection("organizers").doc(news.organizerId).get(),
  ]);
  const event = eventSnap.data() as EventDocument | undefined;
  const organizer = organizerSnap.data() as OrganizerDocument | undefined;
  let next: number | null = null;
  let after: string | null = null;
  // Read again on every run: by morning the event may have changed.
  while (event && organizer && isStillNews(event, news, deps)) {
    let query = db.collection("organizerFollows")
      .where("organizerId", "==", news.organizerId)
      .where("status", "==", "active")
      .orderBy(admin.firestore.FieldPath.documentId())
      .limit(deps.pageSize);
    if (after) query = query.startAfter(after);
    const page = (await query.get()).docs;
    for (let i = 0; i < page.length; i += AT_ONCE) {
      const waits = await Promise.all(page.slice(i, i + AT_ONCE)
        .map((doc) => tellFollower({eventId: ref.id, news, event, organizer,
          follow: doc.data() as OrganizerFollowDocument}, deps)));
      for (const until of waits) {
        if (until !== null) next = Math.min(until, next ?? until);
      }
    }
    if (page.length < deps.pageSize) break;
    after = page[page.length - 1].id;
  }
  if (next === null) await ref.delete();
  else await ref.update({dueAt: admin.firestore.Timestamp.fromMillis(next)});
}

function isStillNews(event: EventDocument, news: NewEventNewsDocument,
  deps: NewEventNewsDeps): boolean {
  return isEventPubliclyAccessible(event) && event.status !== "cancelled" &&
    event.organizerId === news.organizerId &&
    event.startTime.toMillis() > deps.now().toMillis();
}

/** Tells one follower, or returns when to try them again. */
async function tellFollower({eventId, news, event, organizer, follow}: {
  eventId: string;
  news: NewEventNewsDocument;
  event: EventDocument;
  organizer: OrganizerDocument;
  follow: OrganizerFollowDocument;
}, deps: NewEventNewsDeps): Promise<number | null> {
  const {uid} = follow;
  // Someone who followed after the event was made has seen it on the page.
  if (uid === news.authorUid ||
      follow.followedAt.toMillis() > news.createdAt.toMillis()) return null;
  try {
    const db = deps.firestore();
    const [userSnap, blocked] = await Promise.all([
      db.collection("users").doc(uid).get(),
      deps.hasBlockingRelationship(db, news.authorUid, [uid]),
    ]);
    if (!userSnap.exists || blocked) return null;
    const settings = userSnap.data() as NotificationPreferenceDocument &
      {city?: string | null};
    const content = {...newEventCopy(organizer.name, event),
      type: "organizerUpdate" as const, eventId,
      organizerId: news.organizerId};
    const message: Message = {type: "organizerNews", uid, person: {settings},
      muted: follow.pushNotificationsEnabled !== true, content};
    // A phone that wouldn't ring needs no wait. An event that starts before
    // the morning goes in Activity now, silently, or they would never see it.
    const until = quietUntil("organizerNews", settings,
      deps.now().toMillis());
    if (until !== null && until < event.startTime.toMillis() &&
        await messageReachesApp(db, message)) return until;
    const made = await createActivityForActiveUserIfAbsent(db, {...content,
      id: activityNotificationId("organizerUpdate", eventId), uid,
      createdAt: deps.serverTimestamp()});
    if (made === "created" && until === null) {
      await sendMessage(db, message, deps.sendNotification);
    }
    return null;
  } catch (error) {
    logger.error("A follower will be told about a new event later", {
      eventId, organizerId: news.organizerId, error: errorFacts(error)});
    return deps.now().toMillis() + RUN_MILLIS;
  }
}

function newEventCopy(organizerName: string, event: EventDocument):
  {title: string; body: string} {
  const distance = eventDistanceLabel(event);
  const place = event.meetingLocation?.name ?? event.meetingPoint ??
    "Location to be confirmed";
  return {
    title: `${organizerName} posted an event`,
    body: distance ? `${distance} from ${place}.` :
      `${eventTitleLabel(event)} at ${place}.`,
  };
}
