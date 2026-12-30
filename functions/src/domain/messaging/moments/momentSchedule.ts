import type {Change, DocumentSnapshot, FirestoreEvent} from
  "firebase-functions/v2/firestore";
import * as logger from "firebase-functions/logger";
import type {TravelLegEvent} from "./momentConditions";
import {ensureEventDefaultMoments} from "./momentDefaults";
import {ingestTravelLegEvent, runMomentSweep, type MomentRunnerDeps} from
  "./momentRunner";
import {errorFacts} from "../../../platform/callables/hiddenCause";

/**
 * What the moments engine's scheduled sweep and travel trigger do; the
 * endpoints are declared in wiring/moments.ts, which hands them programmes'
 * sends. All behavior lives in the testable runner.
 */

/** Replans armed anchored/scheduled moments and fires due runs. */
export async function runOrganizerMomentSweep(
  runner: MomentRunnerDeps
): Promise<void> {
  try {
    // Provision system-default moments (the T-15m event reminder that
    // replaced the legacy sendEventReminders cron), then plan/fire.
    await ensureEventDefaultMoments();
    const summary = await runMomentSweep(runner);
    if (summary.momentsFailed + summary.runsFailed > 0) {
      logger.warn("Moment sweep completed with isolated failures",
        {...summary});
    } else if (summary.runsFired + summary.runsCreated +
        summary.runsSuperseded + summary.runsSkipped +
        summary.runsDeferred > 0) {
      logger.info("Moment sweep completed", {...summary});
    }
  } catch (error) {
    logger.error("Moment sweep failed", {error: errorFacts(error)});
    throw error;
  }
}

/** Turns a travel-leg write into readiness/flight-status facts. */
export function travelLegChangeEvents(
  legId: string,
  before: Record<string, unknown> | undefined,
  after: Record<string, unknown> | undefined,
  observedAtMillis: number,
  identity: {source: string; eventId: string},
): TravelLegEvent[] {
  if (!after || typeof after.programId !== "string") return [];
  const programId = after.programId;
  const events: TravelLegEvent[] = [];
  const readiness = typeof after.readiness === "string" ?
    after.readiness : "";
  const previousReadiness = typeof before?.readiness === "string" ?
    before.readiness : "";
  if (readiness !== previousReadiness) {
    events.push({
      ...identity, kind: "travelLegReadinessChanged",
      legId, programId, previousReadiness, readiness, observedAtMillis,
    });
  }
  const flightStatus = typeof after.flightStatus === "string" ?
    after.flightStatus : "";
  const previousFlightStatus = typeof before?.flightStatus === "string" ?
    before.flightStatus : "";
  if (flightStatus !== previousFlightStatus) {
    events.push({
      ...identity, kind: "travelLegFlightStatusChanged",
      legId, programId, previousFlightStatus, flightStatus,
      observedAtMillis,
    });
  }
  return events;
}

/** Feeds triggered moments from programTravelLegs writes. */
export async function ingestTravelLegWrite(
  event: FirestoreEvent<Change<DocumentSnapshot> | undefined, {legId: string}>,
  runner: () => MomentRunnerDeps
): Promise<void> {
  const before = event.data?.before.data() as
    Record<string, unknown> | undefined;
  const after = event.data?.after.data() as
    Record<string, unknown> | undefined;
  const facts = travelLegChangeEvents(
    event.params.legId, before, after, Date.parse(event.time),
    {source: event.source, eventId: event.id});
  if (facts.length === 0) return;
  const deps = runner();
  await ingestTravelFacts(facts, (fact) => ingestTravelLegEvent(deps, fact));
}

/** Attempt every independent fact, then reject incomplete ingestion. */
export async function ingestTravelFacts(
  facts: readonly TravelLegEvent[],
  ingest: (fact: TravelLegEvent) => Promise<unknown>,
): Promise<void> {
  const failures: unknown[] = [];
  for (const fact of facts) {
    try {
      await ingest(fact);
    } catch (error) {
      failures.push(error);
      logger.error("Moment trigger ingestion failed", {kind: fact.kind});
    }
  }
  if (failures.length > 0) {
    throw new AggregateError(failures, "Travel fact ingestion incomplete");
  }
}
