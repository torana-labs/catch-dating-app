import * as admin from "firebase-admin";
import {defineString} from "firebase-functions/params";
import {HttpsError} from "firebase-functions/v2/https";

// Nonsecret rollout intent is deliberately independent from credential storage.
export const flightProviderPolicy = defineString(
  "FLIGHT_PROVIDER_POLICY", {default: ""});

const POLL_SECOND_MILLIS = 1000;
const POLL_DAY_MILLIS = 86_400_000;

interface PolicyWindow {
  schema: "catch.flight-policy/v1";
  startsAt: string;
  expiresAt: string;
  maxRequestsPerDay: number;
}

/** A day's trial on named journeys: polling only, no alerts. */
export interface FlightPollingPilot extends PolicyWindow {
  mode: "polling-pilot";
  programIds: string[];
  legIds: string[];
}

/** Live flights with alerts, for named weddings or every wedding. */
export interface FlightAlertsPolicy extends PolicyWindow {
  mode: "alerts";
  programIds: string[] | "all";
  /** Deliveries counted here a day; past it, subscriptions are released. */
  maxAlertsPerDay: number;
}

export type FlightProviderPolicy = FlightPollingPilot | FlightAlertsPolicy;

const MODES = {
  "polling-pilot": {maxWindow: POLL_DAY_MILLIS, maxRequests: 100,
    keys: "expiresAt,legIds,maxRequestsPerDay,mode,programIds,schema,startsAt"},
  // A year at most, so somebody looks at the plan and its cost again.
  "alerts": {maxWindow: 366 * POLL_DAY_MILLIS, maxRequests: 20_000,
    keys: "expiresAt,maxAlertsPerDay,maxRequestsPerDay,mode,programIds," +
      "schema,startsAt"},
};

const idList = (value: unknown, max: number): boolean =>
  Array.isArray(value) && value.length > 0 && value.length <= max &&
  new Set(value).size === value.length && value.every((id) =>
    typeof id === "string" && /^[A-Za-z0-9_-]{1,180}$/u.test(id));

const dailyLimit = (value: unknown, max: number): boolean =>
  Number.isSafeInteger(value) && (value as number) >= 1 &&
  (value as number) <= max;

export function readFlightProviderPolicy(raw: string, now: number):
  FlightProviderPolicy | null {
  if (!raw.trim()) return null;
  try {
    const value = JSON.parse(raw) as FlightProviderPolicy;
    if (!value || !Object.hasOwn(MODES, value.mode)) return null;
    const mode = MODES[value.mode];
    if (Object.keys(value).sort().join(",") !== mode.keys ||
        value.schema !== "catch.flight-policy/v1" ||
        !dailyLimit(value.maxRequestsPerDay, mode.maxRequests) ||
        (value.mode === "alerts" ?
          !dailyLimit(value.maxAlertsPerDay, 20_000) ||
            value.programIds !== "all" && !idList(value.programIds, 50) :
          !idList(value.programIds, 5) || !idList(value.legIds, 5)) ||
        typeof value.startsAt !== "string" ||
        typeof value.expiresAt !== "string") return null;
    const start = Date.parse(value.startsAt);
    const end = Date.parse(value.expiresAt);
    if (!Number.isFinite(start) || !Number.isFinite(end) ||
        !Number.isFinite(now) || end <= start ||
        end - start > mode.maxWindow || now < start || now >= end) return null;
    return value;
  } catch {
    return null;
  }
}

export function loadFlightProviderPolicy(): FlightProviderPolicy | null {
  return readFlightProviderPolicy(flightProviderPolicy.value(), Date.now());
}

export function pilotAllowsProgram(policy: FlightProviderPolicy,
  programId: string, now: number): boolean {
  return readFlightProviderPolicy(JSON.stringify(policy), now) != null &&
    (policy.programIds === "all" || policy.programIds.includes(programId));
}

const alertDayRef = (db: FirebaseFirestore.Firestore, now: number) =>
  db.collection("rateLimits").doc(
    `flight-provider_flightAlertDay_${Math.floor(now / POLL_DAY_MILLIS)}`);

/** Counts one paid delivery. Every delivery is applied; see alertsLeft. */
export async function countFlightAlert(db: FirebaseFirestore.Firestore,
  now: number): Promise<void> {
  const windowKey = Math.floor(now / POLL_DAY_MILLIS);
  const ref = alertDayRef(db, now);
  await db.runTransaction(async (tx) => {
    const count = (await tx.get(ref)).data()?.count;
    tx.set(ref, {uid: "flight-provider", action: "flightAlertDay", windowKey,
      count: (Number.isSafeInteger(count) ? count : 0) + 1,
      expiresAt: admin.firestore.Timestamp.fromMillis(
        (windowKey + 2) * POLL_DAY_MILLIS)}, {merge: true});
  });
}

/** False once the day's deliveries are spent; polling carries on. */
export async function alertsLeft(db: FirebaseFirestore.Firestore,
  policy: FlightAlertsPolicy, now: number): Promise<boolean> {
  const count = (await alertDayRef(db, now).get()).data()?.count ?? 0;
  return Number.isSafeInteger(count) && count < policy.maxAlertsPerDay;
}

/**
 * Shared by scheduler and callable instances in this project. Reserve before
 * every HTTP attempt, including failures; never refund an uncertain request.
 * Counts attempts, not provider API units or account-wide monetary spend.
 */
export async function reserveFlightPoll(
  db: FirebaseFirestore.Firestore,
  policy: FlightProviderPolicy,
  now: number,
): Promise<void> {
  if (!readFlightProviderPolicy(JSON.stringify(policy), now)) {
    throw new HttpsError("failed-precondition", "Flight pilot is inactive.");
  }
  const windows = [
    {action: "flightPollSecond", millis: POLL_SECOND_MILLIS, limit: 1},
    {action: "flightPollDay", millis: POLL_DAY_MILLIS,
      limit: policy.maxRequestsPerDay},
  ].map((window) => ({...window,
    key: Math.floor(now / window.millis)}));
  const refs = windows.map((window) => db.collection("rateLimits")
    .doc(`flight-provider_${window.action}_${window.key}`));
  await db.runTransaction(async (tx) => {
    const snapshots = await tx.getAll(...refs);
    const counts = snapshots.map((snapshot) =>
      snapshot.exists ? snapshot.data()?.count : 0);
    if (counts.some((count, i) => !Number.isSafeInteger(count) || count < 0 ||
        count >= windows[i].limit)) {
      throw new HttpsError("resource-exhausted", "Flight pilot limit reached.");
    }
    windows.forEach((window, i) => tx.set(refs[i], {
      uid: "flight-provider", action: window.action, windowKey: window.key,
      count: counts[i] + 1,
      expiresAt: admin.firestore.Timestamp.fromMillis(
        (window.key + 2) * window.millis),
    }, {merge: true}));
  });
}

/** Recheck expiry and reserved windows immediately before provider I/O. */
export async function runFlightPoll<T>(
  policy: FlightProviderPolicy,
  now: () => number,
  reserve: (now: number) => Promise<void>,
  poll: () => Promise<T>,
): Promise<T> {
  const reservedAt = now();
  await reserve(reservedAt);
  const dispatchAt = now();
  if (!readFlightProviderPolicy(JSON.stringify(policy), dispatchAt)) {
    throw new HttpsError("failed-precondition", "Flight pilot is inactive.");
  }
  if ([POLL_SECOND_MILLIS, POLL_DAY_MILLIS].some((windowMillis) =>
    Math.floor(reservedAt / windowMillis) !==
      Math.floor(dispatchAt / windowMillis))) {
    // Keep the old debit. Retrying here would silently spend another token;
    // dispatching would charge work to a window that no longer applies.
    throw new HttpsError("resource-exhausted",
      "Flight pilot reservation window elapsed.");
  }
  return poll();
}
