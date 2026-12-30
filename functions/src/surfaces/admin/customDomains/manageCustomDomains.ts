// @feature organizer-web-address
import * as admin from "firebase-admin";
import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import {
  BLOCKING_STATUSES, parseCustomDomain, parseServedHostname,
  type CustomDomainRecord,
} from "../../../domain/organizers/customDomains/domainPolicy";
import {
  approveCustomDomainReview, CustomDomainRefusal, suspendCustomDomain,
  unsuspendCustomDomain, type DecisionAudit,
} from "../../../domain/organizers/customDomains/domainRegistry";
import {setAdminAuditLogInTransaction} from
  "../../../platform/access/adminAudit";
import type {AdminContext} from "../../../platform/access/adminAuth";
import {
  callable, type CallableContext, type CallableSpec, runCallable,
} from "../../../platform/callables/callable";
import {adminRoles} from "../../../platform/callables/policies";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import type {AdminManageCustomDomainsCallablePayload as Payload} from
  "../../../platform/generated/adminManageCustomDomainsCallablePayload";
import type {AdminManageCustomDomainsCallableResponse as Result} from
  "../../../platform/generated/adminManageCustomDomainsCallableResponse";
import {validateAdminManageCustomDomainsCallablePayload} from
  "../../../platform/generated/validators/adminManageCustomDomainsInput";
import {validateAdminManageCustomDomainsCallableResponse} from
  "../../../platform/generated/validators/adminManageCustomDomainsOutput";

/**
 * Staff's side of organizers' own web addresses (#1110): the ones held
 * because they resemble another brand, and stopping one that is misused. A
 * stopped address leaves the organizer's page record within seconds, through
 * that page's own trigger, and only staff can bring it back.
 */
type Row = Result["domains"][number];

const roles = ["admin", "adminOwner", "support"] as const;
const listLimit = 500;

interface Dependencies {
  db: () => FirebaseFirestore.Firestore;
  now: () => number;
  serverTimestamp: () => FirebaseFirestore.FieldValue;
  checkRateLimit: typeof checkRateLimit;
}

const defaults: Dependencies = {
  db: () => admin.firestore(),
  now: Date.now,
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
  checkRateLimit,
};

/** Lower comes first: held, then failed, then suspended, then the rest. */
function urgency(record: CustomDomainRecord): number {
  if (record.status === "suspended") return 2;
  if (record.review.state === "held") return 0;
  return record.status === "failed" ? 1 : 3;
}

function row(record: CustomDomainRecord, organizerName: unknown): Row {
  return {hostname: record.hostname, generation: record.generation,
    organizerId: record.target.organizerId,
    organizerName: typeof organizerName === "string" ?
      organizerName.slice(0, 160) : null,
    status: record.status, reviewState: record.review.state,
    reviewReason: record.review.reason,
    suspensionReason: record.suspension?.reason ?? null,
    providerErrors: record.providerStatus?.errors ?? [],
    reservedAtMillis: record.reservedAtMillis,
    activatedAtMillis: record.activatedAtMillis,
    lastCheckedAtMillis: record.lastCheckedAtMillis};
}

async function list(db: FirebaseFirestore.Firestore): Promise<Result> {
  const found = await db.collection("customDomains")
    .where("status", "in", [...BLOCKING_STATUSES]).limit(listLimit).get();
  const records = found.docs
    .flatMap((doc) => parseCustomDomain(doc.data()) ?? [])
    .filter((record) => record.target.kind === "organizerPage")
    .sort((a, b) => urgency(a) - urgency(b) ||
      b.reservedAtMillis - a.reservedAtMillis);
  const ids = [...new Set(records.map((record) => record.target.organizerId))];
  const organizers = ids.length === 0 ? [] : await db.getAll(
    ...ids.map((id) => db.collection("organizers").doc(id)));
  const names = new Map(organizers.map((doc) => [doc.id, doc.get("name")]));
  return {domains: records.map((record) =>
    row(record, names.get(record.target.organizerId)))};
}

/**
 * Lists the addresses that hold, or decides about one and lists them again.
 * Policy: roles (STR-10).
 * @param {Dependencies} deps Dependencies.
 * @return {CallableSpec} The callable.
 */
export function adminManageCustomDomainsSpec(deps: Dependencies = defaults):
  CallableSpec<Payload, AdminContext, Result> {
  return {
    name: "adminManageCustomDomains",
    policy: adminRoles(roles),
    input: validateAdminManageCustomDomainsCallablePayload,
    handle: (context) => work(context, deps),
  };
}

/** The deployed path of adminManageCustomDomains, for tests. */
export function adminManageCustomDomainsHandler(
  request: CallableRequest<unknown>, deps: Dependencies = defaults
): Promise<Result> {
  return runCallable(adminManageCustomDomainsSpec(deps), request);
}

async function work({request, data, actor}:
  CallableContext<Payload, AdminContext>, deps: Dependencies):
  Promise<Result> {
  const db = deps.db();
  await deps.checkRateLimit(db, actor.uid, "adminManageCustomDomains",
    {maxRequests: 60, windowMs: 60 * 1000});
  if (data.action !== "list") {
    const {action, hostname, generation} = data;
    const note = data.note?.trim() || null;
    if (!hostname || !generation) {
      throw new HttpsError("invalid-argument", "Choose an address first.");
    }
    if (parseServedHostname(hostname)?.hostname !== hostname) {
      throw new HttpsError("invalid-argument",
        "Choose an address from the list. This one can't be used for a page.");
    }
    if (action !== "approve" && !note) {
      throw new HttpsError("invalid-argument", "Say why, in a few words.");
    }
    const audit: DecisionAudit = (tx, before, after) =>
      setAdminAuditLogInTransaction(tx, db, actor, {
        action: "adminManageCustomDomains", request, note,
        targetPath: `customDomains/${hostname}`,
        before: {status: before.status, reviewState: before.review.state},
        after: {status: after.status, reviewState: after.review.state},
        serverTimestamp: deps.serverTimestamp});
    const decision = {fence: {hostname, generation}, byUid: actor.uid, audit};
    try {
      if (action === "approve") {
        await approveCustomDomainReview(db, decision, deps.now);
      } else {
        await (action === "suspend" ? suspendCustomDomain :
          unsuspendCustomDomain)(db, {...decision, reason: note!}, deps.now);
      }
    } catch (error) {
      if (!(error instanceof CustomDomainRefusal)) throw error;
      throw new HttpsError("aborted",
        "This address changed since you opened it. Reload the list.");
    }
  }
  const result = await list(db);
  if (!validateAdminManageCustomDomainsCallableResponse(result)) {
    throw new HttpsError("internal", "Invalid web address list.");
  }
  return result;
}

export const adminManageCustomDomains =
  callable(adminManageCustomDomainsSpec());
