import {createHash} from "node:crypto";
import * as admin from "firebase-admin";
import {HttpsError, type CallableRequest} from
  "firebase-functions/v2/https";
import {Timestamp} from "firebase-admin/firestore";
import {setAdminAuditLogInTransaction} from "../../platform/access/adminAudit";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import type {ManagePaymentRoutingPolicyCallablePayload as Payload} from
  "../../platform/generated/managePaymentRoutingPolicyCallablePayload";
import type {ManagePaymentRoutingPolicyCallableResponse as Result} from
  "../../platform/generated/managePaymentRoutingPolicyCallableResponse";
import type {PaymentRoutingPolicyDocument as Policy} from
  "../../platform/generated/firestoreAdminTypes";
import {validateManagePaymentRoutingPolicyCallablePayload} from
  "../../platform/generated/validators/managePaymentRoutingPolicyInput";
import {marketPaymentPolicyId, organizerPaymentPolicyId,
  parsePaymentRoutingPolicy} from "./paymentRouting";
import {canonicalMarkets} from "../../platform/locations/marketConfig";
import {builtRouteOptions} from "../../platform/payments/paymentRoutes";
import {
  callableWithLimits,
  type CallableContext,
  type CallableSpec,
  runCallable,
} from "../../platform/callables/callable";
import {adminRoles} from "../../platform/callables/policies";
import type {AdminContext} from "../../platform/access/adminAuth";

interface Dependencies {
  db: () => FirebaseFirestore.Firestore;
  rateLimit: typeof checkRateLimit;
  now: () => number;
}
const defaults: Dependencies = {db: () => admin.firestore(),
  rateLimit: checkRateLimit, now: Date.now};

/** Route selection does not establish account or payment eligibility. */
/**
 * managePaymentRoutingPolicy: ["adminOwner"] only (STR-10 policy).
 * @param {Dependencies} deps Dependencies.
 * @return {CallableSpec} The callable.
 */
export function managePaymentRoutingPolicySpec(deps: Dependencies = defaults):
  CallableSpec<Payload, AdminContext, Result> {
  return {
    name: "managePaymentRoutingPolicy",
    policy: adminRoles(["adminOwner"]),
    input: validateManagePaymentRoutingPolicyCallablePayload,
    handle: (context) => managePaymentRoutingPolicyWork(context, deps),
  };
}

/** The deployed path of managePaymentRoutingPolicy, for tests. */
export function managePaymentRoutingPolicyHandler(
  request: CallableRequest<unknown>, deps: Dependencies = defaults):
  Promise<Result> {
  return runCallable(managePaymentRoutingPolicySpec(deps), request);
}

async function managePaymentRoutingPolicyWork(
  {data, actor}: CallableContext<Payload, AdminContext>, deps: Dependencies):
  Promise<Result> {
  if (data.action === "read" ? data.expectedRevision !== null ||
      data.formFee !== null || data.eventAdmission !== null ||
      (data.hostMembership ?? null) !== null :
    data.expectedRevision === null) {
    throw new HttpsError("invalid-argument", "Invalid payment policy action.");
  }
  const db = deps.db();
  await deps.rateLimit(db, actor.uid, "managePaymentRoutingPolicy", {
    maxRequests: 20, windowMs: 60 * 1000,
  });
  const countryIsoCode = data.countryIsoCode ?? null;
  if (countryIsoCode !== null && (data.organizerId !== null ||
      !canonicalMarkets.some((market) =>
        market.countryIsoCode === countryIsoCode))) {
    throw new HttpsError("invalid-argument", "Invalid payment policy market.");
  }
  const scope: Policy["scope"] = data.organizerId !== null ? "organizer" :
    countryIsoCode !== null ? "market" : "app";
  const policyId = scope === "organizer" ?
    organizerPaymentPolicyId(data.organizerId!) : scope === "market" ?
      marketPaymentPolicyId(countryIsoCode!) : "app";
  const ref = db.collection("paymentRoutingPolicies").doc(policyId);
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const before = snap.exists ? parsePaymentRoutingPolicy(snap.data()) : null;
    if (before && (before.organizerId !== data.organizerId ||
        before.scope !== scope ||
        (before.countryIsoCode ?? null) !== countryIsoCode)) {
      throw new HttpsError("failed-precondition",
        "Payment settings for this country couldn’t be read. Contact " +
          "support.");
    }
    if (data.action === "read") {
      return project(policyId, data.organizerId, countryIsoCode, before);
    }
    if (data.organizerId !== null && !(await tx.get(
      db.collection("organizers").doc(data.organizerId))).exists) {
      throw new HttpsError("not-found",
        "We couldn't find that organizer. It may have been removed.");
    }
    // An operator client that predates memberships omits the field; that
    // keeps the stored membership route instead of clearing it.
    const hostMembership = data.hostMembership === undefined ?
      before?.hostMembership ?? null : data.hostMembership;
    // A changed selection must be a built route serving this scope's market,
    // in that market's currency. An unchanged one is kept as stored.
    const options = builtRouteOptions(countryIsoCode);
    for (const [next, stored] of [[data.formFee, before?.formFee],
      [data.eventAdmission, before?.eventAdmission],
      [hostMembership, before?.hostMembership]] as const) {
      if (!next || next.route === "disabled" ||
          JSON.stringify(selectionKey(next)) ===
            JSON.stringify(selectionKey(stored ?? null))) continue;
      if (!options.some((option) => option.route === next.route &&
          option.currency === next.currency &&
          option.merchantCountry === next.merchantCountry)) {
        throw new HttpsError("invalid-argument",
          "That payment route is not built for this market.");
      }
    }
    const mutationHash = createHash("sha256").update(JSON.stringify([
      actor.uid, data.organizerId,
      ...(countryIsoCode === null ? [] : [countryIsoCode]),
      data.expectedRevision,
      selectionKey(data.formFee), selectionKey(data.eventAdmission),
      ...(hostMembership === null ? [] : [selectionKey(hostMembership)]),
    ])).digest("hex");
    // Only the most recent exact command replays. An intervening change must
    // cause a fresh review, even when it eventually restores the same values.
    if (before?.lastMutationHash === mutationHash) {
      return project(policyId, data.organizerId, countryIsoCode, before);
    }
    if ((before?.revision ?? 0) !== data.expectedRevision) {
      throw new HttpsError("aborted",
        "Payment settings changed. Review them again.");
    }
    const next: Policy = {
      scope, organizerId: data.organizerId,
      ...(countryIsoCode === null ? {} : {countryIsoCode}),
      revision: (before?.revision ?? 0) + 1,
      formFee: data.formFee, eventAdmission: data.eventAdmission,
      ...(hostMembership === null ? {} : {hostMembership}),
      updatedAt: Timestamp.fromMillis(deps.now()),
      lastMutationHash: mutationHash};
    parsePaymentRoutingPolicy(next);
    tx.set(ref, next);
    setAdminAuditLogInTransaction(tx, db, actor, {
      action: "managePaymentRoutingPolicy", targetPath: ref.path,
      before: {revision: before?.revision ?? 0,
        formFee: before?.formFee ?? null,
        eventAdmission: before?.eventAdmission ?? null,
        hostMembership: before?.hostMembership ?? null},
      after: {revision: next.revision, formFee: next.formFee,
        eventAdmission: next.eventAdmission,
        hostMembership: next.hostMembership ?? null},
      serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
    });
    return project(policyId, data.organizerId, countryIsoCode, next);
  });
}

function project(policyId: string, organizerId: string | null,
  countryIsoCode: string | null, policy: Policy | null): Result {
  return {policyId, organizerId, countryIsoCode,
    revision: policy?.revision ?? 0,
    formFee: policy?.formFee ?? null,
    eventAdmission: policy?.eventAdmission ?? null,
    hostMembership: policy?.hostMembership ?? null,
    updatedAtMillis: policy?.updatedAt.toMillis() ?? null,
    routeOptions: builtRouteOptions(countryIsoCode)};
}

function selectionKey(value: Payload["formFee"]): unknown {
  if (!value || value.route === "disabled") return value?.route ?? null;
  return [value.route, value.mode, value.currency, value.merchantCountry];
}

export const managePaymentRoutingPolicy = callableWithLimits(
  {timeoutSeconds: 30, maxInstances: 10},
  managePaymentRoutingPolicySpec());
