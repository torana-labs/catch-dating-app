import {logger} from "firebase-functions";
import type {Channel} from "./channels";

/**
 * The stop control: the channels staff have stopped, for every message we
 * send, programs included. One server-only document; absent means nothing is
 * stopped.
 */
export const MESSAGING_STOPS = "messagingStops";
export const MESSAGING_STOP_ID = "platform";

const EVERY_CHANNEL: readonly Channel[] =
  ["app", "whatsapp", "rcs", "sms", "email"];

/** How long one server may go on sending after a stop. */
const FRESH_MILLIS = 10_000;

type Stopped = ReadonlySet<Channel>;
const cache = new WeakMap<FirebaseFirestore.Firestore,
  {readAt: number; stopped: Promise<Stopped>}>();

/**
 * The channels stopped now, at most ten seconds old, so a busy chat doesn't
 * read the document for every message.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {number} now The current time.
 * @return {Promise<ReadonlySet<Channel>>} The stopped channels.
 */
export function stoppedChannels(db: FirebaseFirestore.Firestore,
  now = Date.now()): Promise<Stopped> {
  const held = cache.get(db);
  if (held && now >= held.readAt && now - held.readAt < FRESH_MILLIS) {
    return held.stopped;
  }
  const stopped = db.collection(MESSAGING_STOPS).doc(MESSAGING_STOP_ID).get()
    .then((snap) => parseStop(snap.exists ? snap.data() : null));
  cache.set(db, {readAt: now, stopped});
  // A failed read is tried again by the next message, not remembered.
  stopped.catch(() => cache.delete(db));
  return stopped;
}

/** A stop we can't read stops everything: a broken stop must not send. */
export function parseStop(value: unknown): Stopped {
  if (value === null) return new Set();
  const channels = (value as {channels?: unknown} | undefined)?.channels;
  if (Array.isArray(channels) && channels.every((channel) =>
    EVERY_CHANNEL.includes(channel))) return new Set(channels);
  logger.error("The messaging stop is not valid, so nothing is sent.");
  return new Set(EVERY_CHANNEL);
}
