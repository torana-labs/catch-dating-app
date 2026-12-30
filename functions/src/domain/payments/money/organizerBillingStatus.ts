import * as admin from "firebase-admin";
import {HttpsError, type CallableRequest} from
  "firebase-functions/v2/https";
import {effectiveCommercialTerms, readCommercialTerms} from
  "../commercialTerms/resolver";
import {growthFactsCollection} from "../growth/organizerGrowthFacts";
import {requireAuth} from "../../../platform/access/auth";
import {isOrganizerOwner} from "../../../platform/access/organizerHosts";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import type {GetOrganizerBillingStatusCallablePayload as Payload} from
  "../../../platform/generated/getOrganizerBillingStatusCallablePayload";
import type {GetOrganizerBillingStatusCallableResponse as Result} from
  "../../../platform/generated/getOrganizerBillingStatusCallableResponse";
import {validateGetOrganizerBillingStatusCallablePayload} from
  "../../../platform/generated/validators/getOrganizerBillingStatusInput";
import {validateGetOrganizerBillingStatusCallableResponse} from
  "../../../platform/generated/validators/getOrganizerBillingStatusOutput";
import {planStatusView, readBillingPlan} from "./organizerBillingPlan";
import {
  computeTrialStatus,
  trialAnchorsFromFacts,
  type TrialStatus,
} from "./hostTrial";
import {readRecordIfAny} from
  "../../../platform/records/checkedReads";
import {validateOrganizerDocument} from
  "../../../platform/generated/validators/organizerDocument";
import {validateOrganizerGrowthFactsDocument} from
  "../../../platform/generated/validators/organizerGrowthFactsDocument";

type Db = FirebaseFirestore.Firestore;

export interface BillingStatusDeps {
  db: () => Db;
  now: () => number;
  checkRateLimit: typeof checkRateLimit;
}

const defaultDeps: BillingStatusDeps = {
  db: () => admin.firestore(),
  now: Date.now,
  checkRateLimit,
};

/**
 * One organizer's trial from its effective terms and growth facts. Terms that
 * cannot be read report the trial as unconfigured instead of failing.
 * @param {Db} db Firestore.
 * @param {string} organizerId Organizer.
 * @param {number} nowMillis Now.
 * @return {Promise<TrialStatus>} Trial status.
 */
export async function readOrganizerTrialStatus(db: Db, organizerId: string,
  nowMillis: number): Promise<TrialStatus> {
  const [stored, factsSnap] = await Promise.all([
    readCommercialTerms({db, organizerId}).catch(() => null),
    db.collection(growthFactsCollection).doc(organizerId).get()]);
  let terms = null;
  try {
    terms = stored ? effectiveCommercialTerms(stored) : null;
  } catch {
    terms = null;
  }
  return computeTrialStatus({
    anchors: trialAnchorsFromFacts(readRecordIfAny(factsSnap,
      validateOrganizerGrowthFactsDocument)),
    terms, nowMillis});
}

/**
 * The organizer's owner reads where it stands with Catch's billing.
 * @param {CallableRequest<unknown>} request Callable request.
 * @param {BillingStatusDeps} deps Dependencies.
 * @return {Promise<Result>} Status, with no prices.
 */
export async function getOrganizerBillingStatusHandler(
  request: CallableRequest<unknown>, deps: BillingStatusDeps = defaultDeps):
  Promise<Result> {
  const uid = requireAuth(request);
  const {organizerId} = validateCallableWithAjv<Payload>(request,
    validateGetOrganizerBillingStatusCallablePayload);
  const db = deps.db();
  await deps.checkRateLimit(db, uid, "getOrganizerBillingStatus",
    {maxRequests: 60, windowMs: 60 * 1000});
  const organizer = readRecordIfAny((await db.collection("organizers").doc(organizerId).get()),
    validateOrganizerDocument);
  if (!organizer || !isOrganizerOwner(organizer, uid)) {
    throw new HttpsError("permission-denied",
      "Only the organizer's owner can see its billing.");
  }
  const [trial, plan] = await Promise.all([
    readOrganizerTrialStatus(db, organizerId, deps.now()),
    readBillingPlan(db, organizerId)]);
  const result: Result = {organizerId, trial, plan: planStatusView(plan)};
  if (!validateGetOrganizerBillingStatusCallableResponse(result)) {
    throw new HttpsError("internal", "Invalid billing status.");
  }
  return result;
}

