import {createHash} from "node:crypto";
import * as admin from "firebase-admin";
import {HttpsError, type CallableRequest} from
  "firebase-functions/v2/https";
import {setAdminAuditLogInTransaction} from "../../../platform/access/adminAudit";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import type {CommercialTermsDocument} from
  "../../../platform/generated/commercialTermsDocument";
import type {CommercialTermsRevisionDocument} from
  "../../../platform/generated/commercialTermsRevisionDocument";
import type {ManageCommercialTermsCallablePayload as Payload} from
  "../../../platform/generated/manageCommercialTermsCallablePayload";
import type {ManageCommercialTermsCallableResponse as Result} from
  "../../../platform/generated/manageCommercialTermsCallableResponse";
import {validateCommercialTerms} from
  "../../../platform/generated/validators/commercialTerms";
import {validateCommercialTermsDocument} from
  "../../../platform/generated/validators/commercialTermsDocument";
import {validateCommercialTermsOverride} from
  "../../../platform/generated/validators/commercialTermsOverride";
import {validateManageCommercialTermsCallablePayload} from
  "../../../platform/generated/validators/manageCommercialTermsInput";
import {validateManageCommercialTermsCallableResponse} from
  "../../../platform/generated/validators/manageCommercialTermsOutput";
import {effectiveCommercialTerms, readCommercialTerms} from "./resolver";
import {
  commercialTermsCollection,
  commercialTermsRevisionId,
  commercialTermsRevisionsCollection,
  mergeCommercialTerms,
  organizerCommercialTermsId,
  platformCommercialTermsId,
  type CommercialTerms,
  type CommercialTermsOverride,
} from "./terms";
import {
  callableWithLimits,
  type CallableContext,
  type CallableSpec,
  runCallable,
} from "../../../platform/callables/callable";
import {adminRoles} from "../../../platform/callables/policies";
import type {AdminContext} from "../../../platform/access/adminAuth";

interface Dependencies {
  db: () => FirebaseFirestore.Firestore;
  rateLimit: typeof checkRateLimit;
  now: () => number;
}
const defaults: Dependencies = {db: () => admin.firestore(),
  rateLimit: checkRateLimit, now: Date.now};

function invalid(message: string): never {
  throw new HttpsError("invalid-argument", message);
}

/**
 * Finance and Admin Owner read or replace commercial terms. Terms change
 * only what new payments freeze; existing payments keep their snapshots.
 * Policy: ["adminOwner"] (STR-10).
 * @param {Dependencies} deps Dependencies.
 * @return {CallableSpec} The callable.
 */
export function manageCommercialTermsSpec(deps: Dependencies = defaults):
  CallableSpec<Payload, AdminContext, Result> {
  return {
    name: "manageCommercialTerms",
    policy: adminRoles(["adminOwner"]),
    input: validateManageCommercialTermsCallablePayload,
    handle: (context) => manageCommercialTermsWork(context, deps),
  };
}

/** The deployed path of manageCommercialTerms, for tests. */
export function manageCommercialTermsHandler(
  request: CallableRequest<unknown>, deps: Dependencies = defaults):
  Promise<Result> {
  return runCallable(manageCommercialTermsSpec(deps), request);
}

async function manageCommercialTermsWork(
  {request, data, actor}: CallableContext<Payload, AdminContext>,
  deps: Dependencies):
  Promise<Result> {
  if (data.action === "read" ? data.expectedRevision !== null ||
      data.terms !== null || data.reason !== null :
    data.expectedRevision === null || data.terms === null ||
      data.reason === null || data.reason.trim().length < 3) {
    invalid("Invalid commercial terms action.");
  }
  const platformScope = data.organizerId === null;
  if (data.terms !== null && (platformScope ?
    !validateCommercialTerms(data.terms) :
    !validateCommercialTermsOverride(data.terms))) {
    invalid(platformScope ?
      "Platform terms must set every commercial term." :
      "Organizer overrides may only set known commercial terms.");
  }
  const db = deps.db();
  await deps.rateLimit(db, actor.uid, "manageCommercialTerms", {
    maxRequests: 20, windowMs: 60 * 1000,
  });
  const termsId = platformScope ? platformCommercialTermsId :
    organizerCommercialTermsId(data.organizerId!);
  const ref = db.collection(commercialTermsCollection).doc(termsId);
  return db.runTransaction(async (tx) => {
    const stored = await readCommercialTerms({db, tx,
      organizerId: data.organizerId});
    const before = platformScope ? stored.platform : stored.organizer;
    if (data.action === "read") {
      return project(termsId, data.organizerId, before, stored.platform,
        platformScope ? null : stored.organizer);
    }
    if (!platformScope && !(await tx.get(
      db.collection("organizers").doc(data.organizerId!))).exists) {
      throw new HttpsError("not-found",
        "We couldn't find that organizer. It may have been removed.");
    }
    const reason = data.reason!.trim();
    const mutationHash = createHash("sha256").update(JSON.stringify([
      actor.uid, data.organizerId, data.expectedRevision, data.terms, reason,
    ])).digest("hex");
    // Only the most recent exact command replays. An intervening change must
    // be reviewed again, even when it would restore the same values.
    if (before?.lastMutationHash === mutationHash) {
      return project(termsId, data.organizerId, before, stored.platform,
        platformScope ? null : before);
    }
    if ((before?.revision ?? 0) !== data.expectedRevision) {
      throw new HttpsError("aborted",
        "Commercial terms changed. Review them again.");
    }
    const nowMillis = deps.now();
    const next: CommercialTermsDocument = {
      schemaVersion: 1, scope: platformScope ? "platform" : "organizer",
      organizerId: data.organizerId, revision: (before?.revision ?? 0) + 1,
      terms: data.terms!, reason, updatedByUid: actor.uid,
      updatedAtMillis: nowMillis, lastMutationHash: mutationHash,
    };
    if (!validateCommercialTermsDocument(next)) {
      invalid("These commercial terms are not valid.");
    }
    // An override must still merge into valid terms with today's defaults.
    if (!platformScope && stored.platform && !mergeCommercialTerms(
      stored.platform.terms as CommercialTerms,
      next.terms as CommercialTermsOverride)) {
      invalid("This override does not combine with the platform terms.");
    }
    const history: CommercialTermsRevisionDocument = {
      schemaVersion: 1, termsId, scope: next.scope,
      organizerId: next.organizerId, revision: next.revision,
      terms: next.terms, reason, actorUid: actor.uid,
      createdAtMillis: nowMillis,
    };
    tx.set(ref, next);
    tx.create(db.collection(commercialTermsRevisionsCollection)
      .doc(commercialTermsRevisionId(termsId, next.revision)), history);
    setAdminAuditLogInTransaction(tx, db, actor, {
      action: "manageCommercialTerms", targetPath: ref.path, request,
      before: {revision: before?.revision ?? 0, terms: before?.terms ?? null},
      after: {revision: next.revision, terms: next.terms},
      note: reason,
      serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
    });
    return project(termsId, data.organizerId, next,
      platformScope ? next : stored.platform, platformScope ? null : next);
  });
}

function project(termsId: string, organizerId: string | null,
  record: CommercialTermsDocument | null,
  platform: CommercialTermsDocument | null,
  organizer: CommercialTermsDocument | null): Result {
  let effectiveTerms: CommercialTerms | null = null;
  try {
    effectiveTerms = effectiveCommercialTerms({platform, organizer});
  } catch {
    effectiveTerms = null;
  }
  const result: Result = {termsId, organizerId,
    revision: record?.revision ?? 0, terms: record?.terms ?? null,
    reason: record?.reason ?? null,
    updatedAtMillis: record?.updatedAtMillis ?? null,
    effectiveTerms, platformRevision: platform?.revision ?? 0};
  if (!validateManageCommercialTermsCallableResponse(result)) {
    throw new HttpsError("internal", "Invalid commercial terms.");
  }
  return result;
}

export const manageCommercialTerms = callableWithLimits(
  {timeoutSeconds: 30, maxInstances: 10},
  manageCommercialTermsSpec());
