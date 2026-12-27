import {isDeepStrictEqual} from "node:util";
import type {EventSuccessPlanDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {
  buildEventSuccessPlanDoc, newEventSuccessPlanDoc,
  type NewEventSuccessPlan, type NewEventSuccessPlanParams,
} from "./eventSuccessPlan";

/** A plan as Firestore keeps it, without the named fields. */
function without(plan: object, fields: string[]): Record<string, unknown> {
  return Object.fromEntries(Object.entries(plan).filter(([name, value]) =>
    value !== undefined && !fields.includes(name)));
}

/**
 * Whether a plan is what publishing made between 25 December 2026 and the
 * release that reads the saved guide: every default of the event's format,
 * without the order of play or the courts and tables. Any choice a host made
 * is a different value, so their plan never matches.
 * @param {object} stored The stored plan.
 * @param {object} params The event the plan belongs to.
 * @param {number} sinceMillis When the faulty release went live.
 * @return {boolean} True when nobody has touched the faulty plan.
 */
export function isBlankPublishedPlan(
  stored: EventSuccessPlanDocument,
  params: NewEventSuccessPlanParams,
  sinceMillis: number
): boolean {
  const createdAt = stored.createdAt?.toMillis();
  if (createdAt === undefined || createdAt < sinceMillis ||
      stored.updatedAt?.toMillis() !== createdAt) return false;
  const blank = buildEventSuccessPlanDoc({defaults: {enabled: true},
    eventId: params.eventId, event: params.event,
    organizerId: params.organizerId,
    targetAttendeeCount: stored.targetAttendeeCount});
  const structureConfig = without(blank.structureConfig as object,
    ["topology", "resourceCapacity"]);
  const times = ["createdAt", "updatedAt"];
  return isDeepStrictEqual(without(stored, times),
    without({...blank, structureConfig}, times));
}

/**
 * The event-plan backfill's builder when it also repairs: a faulty plan
 * nobody has touched counts as missing and is written again from the
 * organizer's guide. Every other plan is kept.
 * @param {number} sinceMillis When the faulty release went live.
 * @param {Function} onRepair Told each event whose plan is replaced.
 * @return {Function} A plan builder for backfillPublishedEventPlans.
 */
export function prepareNewOrRepairedPlan(
  sinceMillis: number,
  onRepair: (eventId: string) => void
) {
  return async (
    params: NewEventSuccessPlanParams
  ): Promise<NewEventSuccessPlan | null> => {
    const plan = newEventSuccessPlanDoc(params);
    if (!plan) return null;
    const ref = params.db.collection("eventSuccessPlans").doc(params.eventId);
    const snap = await params.tx.get(ref);
    if (!snap.exists) {
      return {exists: false, create: () => {
        params.tx.create(ref, plan);
      }};
    }
    const stored = snap.data() as EventSuccessPlanDocument;
    if (!isBlankPublishedPlan(stored, params, sinceMillis)) {
      return {exists: true, create: () => undefined};
    }
    onRepair(params.eventId);
    return {exists: false, create: () => {
      params.tx.set(ref, {...plan, createdAt: stored.createdAt});
    }};
  };
}
