import {FieldValue, Timestamp} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import {HttpsError} from "firebase-functions/v2/https";

const minuteMs = 60 * 1000;

/**
 * What many people together may do in a minute. One counter is one Firestore
 * document, which takes about one lasting write a second. So a limit is spread
 * over `parts` counters that a call picks from at random, and holds only
 * roughly.
 */
export interface CrowdLimit {
  maxPerMinute: number;
  parts: number;
  /** What a person who is turned away reads. */
  refusal: string;
}

/**
 * Counts one call of a crowd, in the records `checkRateLimit` keeps. That one
 * reads and writes its counter in a transaction, so calls for the same
 * counter wait for each other and some give up. A crowd arrives all at once:
 * here a call adds itself without waiting and then reads how many came. In a
 * burst each call still sees itself counted, so the limit holds.
 */
export async function countCrowd(db: FirebaseFirestore.Firestore, key: string,
  action: string, limit: CrowdLimit): Promise<void> {
  const uid = `${key}-${Math.floor(Math.random() * limit.parts)}`;
  const now = Date.now();
  const windowKey = Math.floor(now / minuteMs);
  const ref = db.collection("rateLimits").doc(`${uid}_${action}_${windowKey}`);
  const most = limit.maxPerMinute / limit.parts;
  const counted = async () => Number((await ref.get()).data()?.count ?? 0);
  // Reading first keeps a flood from writing once its counter is full.
  if (await counted() >= most) throw crowded(limit);
  try {
    await ref.set({uid, action, windowKey, count: FieldValue.increment(1),
      expiresAt: Timestamp.fromMillis(now + minuteMs)}, {merge: true});
  } catch (error) {
    logger.warn("A call of a crowd wasn't counted.",
      {action, reason: String(error)});
    return;
  }
  if (await counted() > most) throw crowded(limit);
}

const crowded = ({refusal}: CrowdLimit) =>
  new HttpsError("resource-exhausted", refusal);
