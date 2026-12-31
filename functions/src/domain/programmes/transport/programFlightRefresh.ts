import {setTimeout as delay} from "node:timers/promises";
import * as admin from "firebase-admin";
import * as logger from "firebase-functions/logger";
import {onSchedule} from "firebase-functions/v2/scheduler";

import type {ProgramTravelLegDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {
  fetchFlightStatus,
} from "./aeroDataBox";
import {flightCompanions} from "./flightAlerts";
import {defaultAlertBaseUrl, flightProviderConfigVersion,
  loadFlightCleanupConfig, loadFlightProviderConfig,
  type FlightProviderConfig} from "./flightProviderConfig";
import {alertsLeft, loadFlightProviderPolicy, pilotAllowsProgram,
  reserveFlightPoll, runFlightPoll,
  type FlightAlertsPolicy, type FlightProviderPolicy} from
  "./flightProviderPolicy";
import {
  refreshDueFlightLegs,
  FlightRefreshDeps,
} from "./flightRefresh";
import {createFlightSubscription, deleteFlightSubscription,
  listFlightSubscriptions, syncLegAlertSubscription, wantsAlerts,
  type FlightAlertDeps} from "./flightSubscriptions";

const LIVE_SWEEP_LIMIT = 200;
const CLEANUP_LIMIT = 50;

function alertDeps(config: FlightProviderConfig): FlightAlertDeps {
  return {
    now: () => new Date(),
    apiKey: () => config.apiKey,
    secret: () => config.webhookSecret,
    baseUrl: defaultAlertBaseUrl,
    createSubscription: createFlightSubscription,
    deleteSubscription: deleteFlightSubscription,
    listSubscriptions: listFlightSubscriptions,
  };
}

/**
 * Keeps one subscription per flight and wedding: twenty guests on one plane
 * must not pay for twenty copies of the same alert. The first leg that still
 * wants alerts holds it; when that guest is on the way, the next takes over.
 */
export async function syncSharedAlert(
  ref: FirebaseFirestore.DocumentReference, alerts: FlightAlertDeps,
  allows: (programId: string) => Promise<boolean>): Promise<void> {
  const leg = (await ref.get()).data() as ProgramTravelLegDocument | undefined;
  if (!leg) return;
  const now = alerts.now().getTime();
  const held = !!leg.flightAlertSubscriptionId || !!leg.flightAlertFlightNumber;
  const wanted = wantsAlerts(leg, now) && await allows(leg.programId);
  if (!wanted && !held) return;
  const leader = !wanted ? null :
    (await flightCompanions(ref.firestore, leg, ref))
      .filter((other) => wantsAlerts(other.leg, now))
      .map((other) => other.ref.id).sort()[0];
  if (leader !== ref.id && !held) return;
  await syncLegAlertSubscription(ref,
    {...alerts, allowed: leader === ref.id});
}

// The scheduled sweep is the only flight-status refresh. The manual
// refreshProgramTravelLeg callable was retired in Nov 2026: no screen ever
// called it, and the sweep already refreshes every due leg.
function configuredRefreshDeps(db: FirebaseFirestore.Firestore,
  config: FlightProviderConfig,
  policy: FlightProviderPolicy): FlightRefreshDeps {
  // Guests on one flight share one paid status call within a sweep.
  const seen = new Map<string, ReturnType<typeof fetchFlightStatus>>();
  const deps: FlightRefreshDeps = {
    now: () => new Date(),
    apiKey: () => config.apiKey,
    allowsLeg: (programId, legId) => (policy.mode === "alerts" ||
      policy.legIds.includes(legId)) &&
      pilotAllowsProgram(policy, programId, Date.now()),
    fetchStatus: (input) => {
      const key = JSON.stringify([input.flightNumber, input.dateLocal,
        input.originIata, input.destinationIata,
        input.scheduledArrivalMillis]);
      const status = seen.get(key) ?? (async () => {
        await delay(1100);
        return runFlightPoll(policy, Date.now,
          (now) => reserveFlightPoll(db, policy, now),
          () => fetchFlightStatus(input));
      })();
      seen.set(key, status);
      return status;
    },
  };
  if (policy.mode !== "alerts") return {...deps, pilotLegIds: policy.legIds};
  return {...deps, deferUntracked: true, syncAlert: (ref) => syncSharedAlert(ref, alertDeps(config),
    (programId) => alertsAllowed(db, policy, programId))};
}

async function alertsAllowed(db: FirebaseFirestore.Firestore,
  policy: FlightAlertsPolicy, programId: string): Promise<boolean> {
  return pilotAllowsProgram(policy, programId, Date.now()) &&
    alertsLeft(db, policy, Date.now());
}

/**
 * Deletes subscriptions left on record once alerts are off. The credentials
 * are read only when there is one, so stored credentials alone still cause
 * no secret access and no provider call.
 */
export async function releaseFlightAlerts(db: FirebaseFirestore.Firestore,
  loadConfig: () => Promise<FlightProviderConfig | null>,
  deps: (config: FlightProviderConfig) => FlightAlertDeps = alertDeps):
  Promise<number> {
  const left = await db.collection("programTravelLegs")
    .where("flightAlertFlightNumber", ">", "").limit(CLEANUP_LIMIT).get();
  if (left.empty) return 0;
  const config = await loadConfig();
  if (!config) return 0;
  for (const doc of left.docs) {
    await syncLegAlertSubscription(doc.ref, {...deps(config), allowed: false});
  }
  return left.size;
}

/** One sweep. A blank credential reference reads nothing at all. */
export async function sweepFlightStatuses(
  firestore: () => FirebaseFirestore.Firestore): Promise<void> {
  if (!flightProviderConfigVersion.value().trim()) return;
  const db = firestore();
  const policy = loadFlightProviderPolicy();
  if (policy?.mode !== "alerts") {
    const released = await releaseFlightAlerts(db, loadFlightCleanupConfig);
    if (released) logger.info("Released flight alerts", {released});
  }
  if (!policy) return;
  const config = await loadFlightProviderConfig();
  if (!config) return;
  const summary = await refreshDueFlightLegs(db,
    configuredRefreshDeps(db, config, policy),
    policy.mode === "alerts" ? LIVE_SWEEP_LIMIT : undefined);
  if (summary.updated + summary.failed > 0) {
    logger.info("Program flight refresh sweep completed", summary);
  }
}

export const refreshProgramFlightStatuses = onSchedule(
  {
    schedule: "every 15 minutes",
    timeoutSeconds: 540,
    maxInstances: 1,
    timeZone: "Asia/Kolkata",
  },
  async () => {
    await sweepFlightStatuses(() => admin.firestore());
  },
);
