import {FieldValue, Timestamp} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import type {checkRateLimit, RateLimitConfig} from
  "../../platform/callables/rateLimit";
import {limiterKey, observedAddress} from
  "../../platform/callables/requestLimits";

const minuteMs = 60 * 1000;

/**
 * What everyone who isn't signed in may do in a minute. A venue's guests
 * often share one network address, so an address allows a whole crowd; the
 * form's own limit is the ceiling for all of them together.
 *
 * One counter is one Firestore document, which takes about one lasting write
 * a second. So each limit is spread over `parts` counters that a call picks
 * from at random, and holds only roughly.
 */
const perAddress = {maxCalls: 300, parts: 5};
const perForm = {maxCalls: 1000, parts: 20};

/** Limits one call to a public form: by account, or by crowd. */
export async function limitPublicFormCall(params: {
  db: FirebaseFirestore.Firestore;
  request: CallableRequest<unknown>;
  publicFormId: string;
  action: string;
  perAccount: RateLimitConfig;
  check: typeof checkRateLimit;
}): Promise<void> {
  const {db, request, publicFormId, action, perAccount, check} = params;
  if (request.auth) {
    return check(db, request.auth.uid, action, perAccount);
  }
  // The address first: one that is refused must not use up the form's limit.
  await countCrowd(db, limiterKey("ip", observedAddress(request)), action,
    perAddress);
  await countCrowd(db, `public-form:${publicFormId}`, action, perForm);
}

/**
 * Counts one call of a crowd, in the records `checkRateLimit` keeps. That one
 * reads and writes its counter in a transaction, so calls for the same
 * counter wait for each other and some give up. A crowd arrives all at once:
 * here a call adds itself without waiting and then reads how many came. In a
 * burst each call still sees itself counted, so the limit holds.
 */
async function countCrowd(db: FirebaseFirestore.Firestore, key: string,
  action: string, limit: {maxCalls: number; parts: number}): Promise<void> {
  const uid = `${key}-${Math.floor(Math.random() * limit.parts)}`;
  const now = Date.now();
  const windowKey = Math.floor(now / minuteMs);
  const ref = db.collection("rateLimits").doc(`${uid}_${action}_${windowKey}`);
  const most = limit.maxCalls / limit.parts;
  const counted = async () => Number((await ref.get()).data()?.count ?? 0);
  // Reading first keeps a flood from writing once its counter is full.
  if (await counted() >= most) throw crowded();
  try {
    await ref.set({uid, action, windowKey, count: FieldValue.increment(1),
      expiresAt: Timestamp.fromMillis(now + minuteMs)}, {merge: true});
  } catch (error) {
    logger.warn("A call to a public form wasn't counted.",
      {action, reason: String(error)});
    return;
  }
  if (await counted() > most) throw crowded();
}

const crowded = () => new HttpsError("resource-exhausted",
  "Many people are opening this form right now. Wait a minute and try again.");
