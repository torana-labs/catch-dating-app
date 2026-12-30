import {HOME_CURRENCY} from "../../../platform/locations/marketConfig";
import * as admin from "firebase-admin";
import {AggregateField} from "firebase-admin/firestore";
import {HttpsError, type CallableRequest} from
  "firebase-functions/v2/https";
import {setAdminAuditLogInTransaction} from "../../../platform/access/adminAudit";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import type {PlatformCostDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import type {AdminManagePlatformCostsCallablePayload as Payload} from
  "../../../platform/generated/adminManagePlatformCostsCallablePayload";
import type {AdminManagePlatformCostsCallableResponse as Result} from
  "../../../platform/generated/adminManagePlatformCostsCallableResponse";
import {validateAdminManagePlatformCostsCallablePayload} from
  "../../../platform/generated/validators/adminManagePlatformCostsInput";
import {validateAdminManagePlatformCostsCallableResponse} from
  "../../../platform/generated/validators/adminManagePlatformCostsOutput";
import {validatePlatformCostDocument} from
  "../../../platform/generated/validators/platformCostDocument";
import {monthWindow} from "./billComputation";
import {organizerMessageChargesCollection} from "./messageCharges";
import {chargesMinor} from "./messageChargeTotals";
import {moneyRoles} from "./moneySettings";
import {
  callableWithLimits,
  type CallableContext,
  type CallableSpec,
  runCallable,
} from "../../../platform/callables/callable";
import {adminRoles} from "../../../platform/callables/policies";
import type {AdminContext} from "../../../platform/access/adminAuth";
import {readRecord, readRecordIfAny} from
  "../../../platform/records/checkedReads";

export const platformCostsCollection = "platformCosts";
type Db = FirebaseFirestore.Firestore;

// Collections whose rows are one WhatsApp message each, by createdAt millis.
const whatsappDispatchCollections = ["eventAssistanceWhatsappDispatches",
  "whatsappDispatches"];

/**
 * WhatsApp in one month: messages dispatched, and the cost reserved for the
 * dispatches that carry one (an upper bound, not Meta's invoice).
 * @param {Db} db Firestore.
 * @param {string} month YYYY-MM.
 * @return {Promise<object>} Estimate in minor units and message count.
 */
export async function whatsappMonth(db: Db, month: string):
  Promise<{estimateMinor: number; messageCount: number}> {
  const {startMillis, endMillis} = monthWindow(month);
  const inMonth = (name: string) => db.collection(name)
    .where("createdAt", ">=", startMillis).where("createdAt", "<", endMillis);
  const counts = await Promise.all(whatsappDispatchCollections.map(
    async (name) => (await inMonth(name).count().get()).data().count));
  let micros = 0;
  const reserved = await inMonth("eventAssistanceWhatsappDispatches")
    .select("maxCostMicros", "currency").limit(20_000).get();
  for (const doc of reserved.docs) {
    if (doc.get("currency") === HOME_CURRENCY) {
      micros += Number(doc.get("maxCostMicros")) || 0;
    }
  }
  return {estimateMinor: Math.round(micros / 10_000),
    messageCount: counts.reduce((sum, count) => sum + count, 0)};
}

/**
 * What WhatsApp charged for the messages the platform's own number sent and
 * recorded in one month (organizerMessageCharges).
 * @param {Db} db Firestore.
 * @param {string} month YYYY-MM.
 * @return {Promise<object>} Amount in minor units and message count.
 */
async function recordedMessages(db: Db, month: string):
  Promise<{recordedMinor: number; recordedCount: number}> {
  const {startMillis, endMillis} = monthWindow(month);
  /* firestore-index: organizerMessageCharges (
    chargedAtMillis:ASCENDING, amountMicros:ASCENDING) */
  const totals = (await db.collection(organizerMessageChargesCollection)
    .where("chargedAtMillis", ">=", startMillis)
    .where("chargedAtMillis", "<", endMillis)
    .aggregate({count: AggregateField.count(),
      micros: AggregateField.sum("amountMicros")}).get()).data();
  return {recordedMinor: chargesMinor(totals.micros),
    recordedCount: totals.count};
}

/**
 * The WhatsApp cost from recorded charges, or null when the month has an
 * invoice entered or no charge recorded.
 * @param {Result} costs The month's costs.
 * @return {object|null} Amount and message count.
 */
export function recordedWhatsappCost(costs: Pick<Result, "costs" |
  "whatsapp">): {amountMinor: number; messageCount: number} | null {
  const {recordedMinor = 0, recordedCount = 0} = costs.whatsapp;
  return recordedCount > 0 &&
    !costs.costs.some((cost) => cost.category === "whatsapp") ?
    {amountMinor: recordedMinor, messageCount: recordedCount} : null;
}

/**
 * A month's costs. For WhatsApp, the invoice total once it is entered; until
 * then what was recorded message by message, or an estimate for a month with
 * none recorded.
 * @param {Db} db Firestore.
 * @param {string} month YYYY-MM.
 * @return {Promise<Result>} The month's costs.
 */
export async function listMonthCosts(db: Db, month: string): Promise<Result> {
  const [snap, estimated, recorded] = await Promise.all([
    db.collection(platformCostsCollection).where("month", "==", month)
      .limit(20).get(),
    whatsappMonth(db, month), recordedMessages(db, month)]);
  const costs = snap.docs.map((doc) => readRecord(doc,
    validatePlatformCostDocument))
    .sort((a, b) => a.category.localeCompare(b.category));
  const usesEstimate = recorded.recordedCount === 0 &&
    !costs.some((cost) => cost.category === "whatsapp");
  const whatsapp = {...estimated, ...recorded, usesEstimate};
  const totalMinor = costs.reduce((sum, cost) => sum + cost.amountMinor, 0) +
    (usesEstimate ? whatsapp.estimateMinor : 0) +
    (recordedWhatsappCost({costs, whatsapp})?.amountMinor ?? 0);
  return {month, costs, whatsapp, totalMinor,
    adSpend: {metaConnected: costs.some((cost) => cost.source === "meta_api"),
      googleConnected: costs.some((cost) =>
        cost.source === "google_ads_api")}};
}

interface Dependencies {
  db: () => Db;
  rateLimit: typeof checkRateLimit;
  now: () => number;
}
const defaults: Dependencies = {db: () => admin.firestore(),
  rateLimit: checkRateLimit, now: Date.now};

/**
 * The owner reads a month's costs, enters one by hand, or clears one.
 * @param {CallableRequest<unknown>} request Callable request.
 * @param {Dependencies} deps Injectable dependencies.
 * @return {Promise<Result>} The month after the action.
 */
/**
 * adminManagePlatformCosts: moneyRoles only (STR-10 policy).
 * @param {Dependencies} deps Dependencies.
 * @return {CallableSpec} The callable.
 */
export function adminManagePlatformCostsSpec(deps: Dependencies = defaults):
  CallableSpec<Payload, AdminContext, Result> {
  return {
    name: "adminManagePlatformCosts",
    policy: adminRoles(moneyRoles),
    input: validateAdminManagePlatformCostsCallablePayload,
    handle: (context) => adminManagePlatformCostsWork(context, deps),
  };
}

/** The deployed path of adminManagePlatformCosts, for tests. */
export function adminManagePlatformCostsHandler(
  request: CallableRequest<unknown>, deps: Dependencies = defaults):
  Promise<Result> {
  return runCallable(adminManagePlatformCostsSpec(deps), request);
}

async function adminManagePlatformCostsWork(
  {request, data, actor}: CallableContext<Payload, AdminContext>,
  deps: Dependencies):
  Promise<Result> {
  if (data.action === "list" ? data.category !== null ||
      data.amountMinor !== null : data.category === null ||
      (data.action === "set") !== (data.amountMinor !== null)) {
    throw new HttpsError("invalid-argument", "Invalid cost action.");
  }
  const db = deps.db();
  await deps.rateLimit(db, actor.uid, "adminManagePlatformCosts", {
    maxRequests: 60, windowMs: 60 * 1000});
  if (data.action !== "list") {
    const costId = `${data.month}_${data.category}`;
    const ref = db.collection(platformCostsCollection).doc(costId);
    await db.runTransaction(async (tx) => {
      const before = readRecordIfAny((await tx.get(ref)),
        validatePlatformCostDocument);
      if (before && before.source !== "manual") {
        throw new HttpsError("failed-precondition",
          "This cost comes from the ad platform and cannot be edited here.");
      }
      if (data.action === "clear") {
        if (before) tx.delete(ref);
      } else {
        const cost: PlatformCostDocument = {schemaVersion: 1, costId,
          month: data.month, category: data.category!,
          amountMinor: data.amountMinor!, source: "manual",
          note: data.note?.trim() || null, updatedAtMillis: deps.now(),
          updatedByUid: actor.uid};
        if (!validatePlatformCostDocument(cost)) {
          throw new HttpsError("invalid-argument", "Invalid cost.");
        }
        tx.set(ref, cost);
      }
      setAdminAuditLogInTransaction(tx, db, actor, {
        action: `adminManagePlatformCosts.${data.action}`,
        targetPath: ref.path, request,
        before: {amountMinor: before?.amountMinor ?? null},
        after: {amountMinor: data.amountMinor}, note: data.note,
        serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
      });
    });
  }
  const result = await listMonthCosts(db, data.month);
  if (!validateAdminManagePlatformCostsCallableResponse(result)) {
    throw new HttpsError("internal", "Invalid costs.");
  }
  return result;
}

export const adminManagePlatformCosts = callableWithLimits(
  {timeoutSeconds: 60, maxInstances: 5},
  adminManagePlatformCostsSpec());
