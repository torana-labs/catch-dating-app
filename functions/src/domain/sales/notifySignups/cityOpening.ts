import {operationContentHash as hash} from
  "../../../platform/operations/durableActions";
import {marketForIdOrAlias} from "../../../platform/locations/marketConfig";
import {quietUntil} from "../../../platform/messaging/quietHours";
import {stoppedChannels} from "../../../platform/messaging/stop";
import {CATCH_ENDPOINT_STOPS} from
  "../../messaging/catchMessaging/whatsappEndpointStops";
import {catchEndpointHash, catchStopId} from
  "../../messaging/catchMessaging/whatsappReply";
import {cityOpeningSubject, LAUNCH_WAITLIST, type LaunchNotice,
  renderCityOpening} from "../../messaging/cityOpeningMessage";
import {type BridgeConfig, lanesFor} from
  "../../messaging/transactional/config";
import {prepareTransactionalMessages} from
  "../../messaging/transactional/enqueue";
import type {Signup} from "./signups";

// "We're open in your city", to the people who asked for exactly that. A
// person approves each city after seeing the words and how many get them.

/** People looked up or queued at once. */
const AT_ONCE = 50;

export interface Opening {
  cityId: string;
  label: string;
  people: number;
  messaged: number;
  stopped: number;
  message: string | null;
  blockedBy: "cityNotOpen" | "switchedOff" | "paused" | "nobody" | null;
  reviewHash: string;
}

async function inBatches<T, R>(items: readonly T[],
  work: (item: T) => Promise<R>): Promise<R[]> {
  const results: R[] = [];
  for (let index = 0; index < items.length; index += AT_ONCE) {
    results.push(...await Promise.all(
      items.slice(index, index + AT_ONCE).map(work)));
  }
  return results;
}

/**
 * What telling a city's people would do now, and who would get it. Someone
 * who asked twice, or spelt the city two ways, counts once; someone already
 * told is never told again.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {Signup[]} signups Every sign-up, newest first.
 * @param {string} cityId The city.
 * @param {BridgeConfig} config What can be sent in this environment.
 * @return {Promise<object>} The review, and one sign-up for each person.
 */
export async function reviewOpening(db: FirebaseFirestore.Firestore,
  signups: readonly Signup[], cityId: string, config: BridgeConfig):
  Promise<{opening: Opening; recipients: Signup[]}> {
  const asked = signups.filter((signup) => signup.cityId === cityId &&
    signup.notice === "cityLaunch" && signup.mayMessage);
  const told = new Set(asked.filter((row) => row.messagedAtMillis !== null)
    .map(({phoneE164}) => phoneE164));
  const waiting = new Map<string, Signup>();
  for (const row of asked) {
    if (!told.has(row.phoneE164) && !waiting.has(row.phoneE164)) {
      waiting.set(row.phoneE164, row);
    }
  }
  const scope = config.catchWhatsapp;
  const checked = await inBatches([...waiting.values()], async (row) => ({row,
    stopped: scope !== null && (await db.collection(CATCH_ENDPOINT_STOPS)
      .doc(catchStopId(scope, catchEndpointHash(row.phoneE164))).get())
      .exists}));
  const recipients = checked.filter(({stopped}) => !stopped)
    .map(({row}) => row);
  const message = renderCityOpening(cityId)?.text ?? null;
  const blockedBy = message === null ? "cityNotOpen" :
    !lanesFor(config, "cityOpening").includes("whatsapp") ? "switchedOff" :
      (await stoppedChannels(db)).has("whatsapp") ? "paused" :
        recipients.length === 0 ? "nobody" : null;
  return {recipients, opening: {
    cityId, label: marketForIdOrAlias(cityId)?.label ?? cityId,
    people: recipients.length, messaged: told.size,
    stopped: checked.length - recipients.length, message, blockedBy,
    reviewHash: hash(["cityOpening/v1", cityId, message,
      recipients.map(({phoneE164}) => phoneE164).sort()]),
  }};
}

/**
 * Queues the approved message for each person: their notice is marked and
 * their message made in one transaction, so running this again after a crash
 * tells only those it missed. At night it waits for their morning.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {object} input The city, the people and who approved it.
 * @return {Promise<number>} How many were newly queued.
 */
export async function queueOpening(db: FirebaseFirestore.Firestore,
  {cityId, recipients, approvedByUid, now}: {cityId: string;
    recipients: readonly Signup[]; approvedByUid: string; now: number}):
  Promise<number> {
  const queued = await inBatches(recipients, ({noticeId, phoneE164}) =>
    db.runTransaction(async (tx) => {
      const ref = db.collection(LAUNCH_WAITLIST).doc(noticeId);
      const notice = (await tx.get(ref)).data() as LaunchNotice | undefined;
      if (!notice || notice.opening || notice.phone !== phoneE164) {
        return false;
      }
      const subject = cityOpeningSubject(cityId, phoneE164);
      const message = await prepareTransactionalMessages(db, tx, {
        context: {mode: "live", messageType: "cityOpening",
          subjectId: subject, uid: null},
        lanes: ["whatsapp"], createdAt: now, now,
        notBefore: quietUntil("cityOpening", {city: cityId, phoneE164}, now) ??
          now});
      tx.update(ref, {opening: {subject, approvedByUid, queuedAtMillis: now}});
      message.commit();
      return true;
    }));
  return queued.filter(Boolean).length;
}
