/* firestore-index: programTravelLegs (
  programId:ASCENDING,
  scheduledArrivalAt:ASCENDING
) */
import * as admin from "firebase-admin";
import {timingSafeEqual} from "node:crypto";
import {flightInstanceKey, resolveFlightRecords, snapshotMatchesLeg} from
  "./flightIdentity";
import * as logger from "firebase-functions/logger";
import {onRequest} from "firebase-functions/v2/https";

import type {ProgramTravelLegDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {
  FlightStatusSnapshot,
  normalizeAeroFlight,
} from "./aeroDataBox";
import {
  writeFlightSnapshot,
} from "./flightRefresh";
import {flightProviderConfigVersion, loadFlightProviderConfig} from
  "./flightProviderConfig";
import {countFlightAlert, loadFlightProviderPolicy, pilotAllowsProgram} from
  "./flightProviderPolicy";

interface PushedFlight {
  snapshot: FlightStatusSnapshot;
  flightNumber: string | null;
}

/**
 * Extracts the flight records from an AeroDataBox push. The documented
 * FlightNotificationContract wraps flights, but older and marketplace
 * payloads have shipped as a bare flight or array — accept all three.
 */
export function pushedFlights(body: unknown): PushedFlight[] {
  const candidates: unknown[] = [];
  if (Array.isArray(body)) {
    candidates.push(...body);
  } else if (body && typeof body === "object") {
    const record = body as {
      flights?: unknown;
      flight?: unknown;
      arrival?: unknown;
      departure?: unknown;
      number?: unknown;
      status?: unknown;
    };
    if (Array.isArray(record.flights)) {
      candidates.push(...record.flights);
    } else if (record.flight) {
      candidates.push(record.flight);
    } else if (
      record.arrival != null || record.departure != null ||
      record.number != null || record.status != null
    ) {
      candidates.push(body);
    }
  }
  const parsed: PushedFlight[] = [];
  for (const candidate of candidates) {
    const snapshot = normalizeAeroFlight(
      candidate as Parameters<typeof normalizeAeroFlight>[0]);
    if (snapshot) {
      parsed.push({snapshot, flightNumber: snapshot.flightNumber});
    }
  }
  return parsed;
}

export interface FlightAlertWebhookDeps {
  firestore: () => FirebaseFirestore.Firestore;
  secret: () => string | Promise<string>;
  now: () => Date;
  /** Absent allows every wedding. */
  allowsProgram?: (programId: string) => boolean;
}

/** One secret read per pinned version and instance, not one per request. */
let cachedSecret: {version: string; secret: string} | null = null;

/** Blank, which refuses every request, unless the policy is on alerts. */
async function webhookSecret(): Promise<string> {
  if (loadFlightProviderPolicy()?.mode !== "alerts") return "";
  const version = flightProviderConfigVersion.value();
  if (cachedSecret?.version !== version) {
    const config = await loadFlightProviderConfig();
    if (!config) return "";
    cachedSecret = {version, secret: config.webhookSecret};
  }
  return cachedSecret.secret;
}

function sameSecret(given: unknown, secret: string): boolean {
  if (typeof given !== "string" || !secret) return false;
  const [a, b] = [Buffer.from(given), Buffer.from(secret)];
  return a.length === b.length && timingSafeEqual(a, b);
}

export const defaultFlightAlertWebhookDeps: FlightAlertWebhookDeps = {
  firestore: () => admin.firestore(),
  secret: webhookSecret,
  now: () => new Date(),
  allowsProgram: (programId) => {
    const policy = loadFlightProviderPolicy();
    return !!policy && pilotAllowsProgram(policy, programId, Date.now());
  },
};

export type FlightAlertOutcome =
  | "applied" | "skipped" | "no-match" | "missing-leg";

/**
 * Applies a pushed flight update to the leg named by `?leg=` and to every
 * guest of the same wedding on that flight, who share its one paid
 * subscription. The URL
 * secret is the only authentication — the path is unguessable and
 * revocation is a redeploy. A pushed flight whose flight number or
 * arrival date does not match the leg is ignored: the same flight
 * number runs daily and subscriptions outlive the day they were made.
 */
export async function flightAlertWebhookHandler(
  query: Record<string, unknown>,
  body: unknown,
  deps: FlightAlertWebhookDeps = defaultFlightAlertWebhookDeps,
): Promise<FlightAlertOutcome> {
  const secret = await deps.secret();
  if (!sameSecret(query["key"], secret)) {
    throw new FlightAlertAuthError();
  }
  const legId = typeof query["leg"] === "string" ? query["leg"] : null;
  const db = deps.firestore();
  const nowMillis = deps.now().getTime();
  await countFlightAlert(db);
  if (!legId || legId.includes("/") || legId.length > 180) return "no-match";
  const flights = pushedFlights(body);
  if (flights.length === 0) return "no-match";

  const legRef = db.collection("programTravelLegs").doc(legId);
  const legSnap = await legRef.get();
  const leg = legSnap.data() as ProgramTravelLegDocument | undefined;
  if (!leg) return "missing-leg";
  if (deps.allowsProgram?.(leg.programId) === false) return "skipped";

  const matching = flights.filter((flight) =>
    snapshotMatchesLeg(leg, flight.snapshot));
  if (matching.length === 0) return "no-match";

  // A diversion wins over its onward leg; otherwise the latest observation
  // within one delivery does.
  matching.sort((a, b) =>
    (a.snapshot.providerUpdatedAtMillis ?? 0) -
    (b.snapshot.providerUpdatedAtMillis ?? 0));
  const snapshot = resolveFlightRecords(
    matching.map((flight) => flight.snapshot)) ??
    matching[matching.length - 1].snapshot;
  let applied = false;
  for (const same of await flightCompanions(db, leg, legRef)) {
    applied = await writeFlightSnapshot(same.ref, same.leg, snapshot,
      nowMillis) !== null || applied;
  }
  return applied ? "applied" : "skipped";
}

/** More guests than one wedding lands in the same minute. */
const MAX_COMPANIONS = 400;

/** Every leg of this wedding on exactly this flight, itself included. */
export async function flightCompanions(db: FirebaseFirestore.Firestore,
  leg: ProgramTravelLegDocument, ref: FirebaseFirestore.DocumentReference):
  Promise<Array<{ref: FirebaseFirestore.DocumentReference;
    leg: ProgramTravelLegDocument}>> {
  const snap = await db.collection("programTravelLegs")
    .where("programId", "==", leg.programId)
    .where("scheduledArrivalAt", "==", leg.scheduledArrivalAt)
    .limit(MAX_COMPANIONS).get();
  const same = snap.docs.map((doc) => ({ref: doc.ref,
    leg: doc.data() as ProgramTravelLegDocument}))
    .filter((other) => other.ref.id !== ref.id && other.leg.kind === leg.kind &&
      flightInstanceKey(other.leg) === flightInstanceKey(leg));
  return [{ref, leg}, ...same];
}

export class FlightAlertAuthError extends Error {
  constructor() {
    super("Invalid flight alert webhook key.");
    this.name = "FlightAlertAuthError";
  }
}

export const flightAlertWebhook = onRequest(
  {},
  async (request, response) => {
    if (request.method !== "POST") {
      response.status(405).send("POST only.");
      return;
    }
    try {
      const outcome = await flightAlertWebhookHandler(
        request.query as Record<string, unknown>, request.body);
      // 204 even when nothing matched: pushes are best-effort and a
      // non-2xx would trigger provider retries we cannot satisfy.
      response.status(204).send();
      if (outcome === "applied") {
        logger.info("Flight alert applied", {outcome});
      }
    } catch (error) {
      if (error instanceof FlightAlertAuthError) {
        response.status(403).send("Forbidden.");
        return;
      }
      logger.error("Flight alert webhook failed", error);
      response.status(500).send("Flight update could not be stored.");
    }
  },
);
