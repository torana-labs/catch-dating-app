import {createHash} from "node:crypto";
import * as admin from "firebase-admin";
import {Timestamp} from "firebase-admin/firestore";
import {defineBoolean} from "firebase-functions/params";
import type {
  EventAttendeeDocument,
  EventDocument,
  EventRunUpdateDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {messageReachesApp, sendMessage, type SendToDevice} from
  "../../../platform/messaging/sendMessage";
import {eventTitleLabel} from "../../../platform/profiles/eventLabels";
import {loadAccountContact} from "../transactional/channels";
import {type BridgeConfig, bridgeConfig, lanesFor} from
  "../transactional/config";
import {prepareTransactionalMessages} from "../transactional/enqueue";
import type {LoadAccountContact} from "../transactional/registry";
import {TransactionalMessageWorker} from "../transactional/worker";
import {EVENT_RUN_UPDATES, type Get, hasPlace, readUpdateWords, type Update}
  from "./readUpdate";
import type {DueUpdate} from "./updatesDue";
import {readRecords} from
  "../../../platform/records/checkedReads";
import {validateEventAttendeeDocument} from
  "../../../platform/generated/validators/eventAttendeeDocument";

// Tells each guest one thing once: in the app when their phone can show it,
// else by email. A guest with neither hears nothing, and still sees it on the
// event page. The record is made before anything is sent, so a repeated run
// tells nobody twice.

const enabled = defineBoolean("EVENT_RUN_UPDATES_ENABLED", {default: false});
/** Whether events tell guests anything at all yet. */
export const eventRunUpdatesOn = (): boolean => enabled.value();
/** Guests told at once. */
const AT_ONCE = 20;
const RECORDS_KEPT_MILLIS = 90 * 24 * 60 * 60_000;

export interface Guest {
  attendeeId: string;
  row: EventAttendeeDocument;
}

export interface TellGuestsDeps {
  enabled: () => boolean;
  now: () => number;
  config: () => BridgeConfig;
  account: LoadAccountContact;
  sendNotification?: SendToDevice;
  /** Sends a queued email now; the transactional sweep sends what is left. */
  deliver: (db: FirebaseFirestore.Firestore, messageId: string) =>
    Promise<unknown>;
}

export const tellGuestsDeps: TellGuestsDeps = {
  enabled: eventRunUpdatesOn,
  now: Date.now,
  config: bridgeConfig,
  account: loadAccountContact,
  deliver: (db, messageId) =>
    new TransactionalMessageWorker(db).process(messageId),
};

export interface Telling {
  guest: Guest;
  due: Omit<DueUpdate, "kind"> & Pick<EventRunUpdateDocument, "kind">;
}

/** Tells every guest listed; returns how many were newly told. */
export async function tellGuests(
  db: FirebaseFirestore.Firestore,
  {eventId, event, tellings}: {
    eventId: string; event: EventDocument; tellings: readonly Telling[];
  },
  deps: TellGuestsDeps = tellGuestsDeps
): Promise<number> {
  if (!deps.enabled()) return 0;
  let told = 0;
  for (let index = 0; index < tellings.length; index += AT_ONCE) {
    const results = await Promise.all(tellings.slice(index, index + AT_ONCE)
      .map((telling) => tellGuest(db, eventId, event, telling, deps)));
    told += results.filter(Boolean).length;
  }
  return told;
}

/** Someone booked twice is one person, so their account names them. */
export function updateId(eventId: string, {row, attendeeId}: Guest,
  occurrence: string): string {
  return createHash("sha256").update(JSON.stringify(
    [eventId, row.linkedUid ?? `guest:${attendeeId}`, occurrence]))
    .digest("hex").slice(0, 40);
}

async function tellGuest(
  db: FirebaseFirestore.Firestore, eventId: string, event: EventDocument,
  {guest, due}: Telling, deps: TellGuestsDeps
): Promise<boolean> {
  const {row, attendeeId} = guest;
  if (!hasPlace(row) || !event.organizerId) return false;
  const uid = row.linkedUid ?? null;
  const now = deps.now();
  const {occurrence, ...what} = due;
  const update: Update = {eventId, organizerId: event.organizerId, ...what,
    uid, attendeeId, createdAtMillis: now};
  const read = ((target: {get: () => unknown}) => target.get()) as Get;
  const words = await readUpdateWords(db, read, update, event, now);
  const route = words && await routeFor(db, guest, deps);
  if (!words || !route) return false;

  const id = updateId(eventId, guest, occurrence);
  const ref = db.collection(EVENT_RUN_UPDATES).doc(id);
  const queued = await db.runTransaction(async (tx) => {
    if ((await tx.get(ref)).exists) return null;
    const email = route === "app" ? null :
      await prepareTransactionalMessages(db, tx, {
        context: {mode: "live", messageType: "eventRunUpdate", subjectId: id,
          uid},
        lanes: ["email"], createdAt: now, now});
    tx.create(ref, {...update, route,
      expireAt: Timestamp.fromMillis(now + RECORDS_KEPT_MILLIS),
    } satisfies EventRunUpdateDocument);
    email?.commit();
    return email?.messageIds ?? [];
  });
  if (queued === null) return false;
  if (route === "app") {
    await sendMessage(db, {type: "eventRunUpdate", uid: uid!, content: {
      title: eventTitleLabel(event), body: words.text,
      // The type every shipped guest app opens the live event from.
      type: "eventCompanionReady", eventId, organizerId: event.organizerId,
    }}, deps.sendNotification);
  } else {
    await Promise.all(queued.map((messageId) => deps.deliver(db, messageId)));
  }
  return true;
}

async function routeFor(db: FirebaseFirestore.Firestore, {row}: Guest,
  deps: TellGuestsDeps): Promise<EventRunUpdateDocument["route"] | null> {
  const uid = row.linkedUid ?? null;
  if (uid !== null && await messageReachesApp(db,
    {type: "eventRunUpdate", uid})) return "app";
  if (!lanesFor(deps.config(), "eventRunUpdate").includes("email")) {
    return null;
  }
  const contact = uid === null ? null : await deps.account(uid);
  return contact?.email || row.email ? "email" : null;
}

/** Everyone on an event's guest list who has a place. */
export async function guestsOf(db: FirebaseFirestore.Firestore,
  eventId: string): Promise<Guest[]> {
  const rows = await db.collection("eventAttendees")
    .where("eventId", "==", eventId).get();
  return readRecords(rows.docs, validateEventAttendeeDocument).map(({snap: doc, data}) => ({attendeeId: doc.id,
    row: data}))
    .filter(({row}) => hasPlace(row));
}

export const firestore = () => admin.firestore();
