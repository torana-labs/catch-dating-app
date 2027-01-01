import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import {requireAuth} from "../../../platform/access/auth";
import {requireOrganizerManager} from "../../../platform/access/organizerManagerAuthority";
import {checkRateLimit as defaultCheckRateLimit} from "../../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import type {GetOrganizerEntitlementCallablePayload} from
  "../../../platform/generated/getOrganizerEntitlementCallablePayload";
import type {OrganizerEntitlementCallableResponse} from
  "../../../platform/generated/organizerEntitlementCallableResponse";
import type {OrganizerEntitlementsDocument} from
  "../../../platform/generated/organizerEntitlementsDocument";
import {organizerEntitlementSkuCatalog} from
  "../../../platform/generated/catalogs/organizerEntitlementSkuCatalog";
import {
  validateGetOrganizerEntitlementCallablePayload,
} from "../../../platform/generated/validators/getOrganizerEntitlementInput";
import {
  validateOrganizerEntitlementCallableResponse,
} from "../../../platform/generated/validators/organizerEntitlementOutput";
import {validateOrganizerEntitlementsDocument} from
  "../../../platform/generated/validators/organizerEntitlementsDocument";
import {grantIsActive, grantRemaining} from "./entitlementPolicy";
import {adminRolesFromToken} from "../../../platform/access/adminAuth";
import {confirmedPeople} from "../../../platform/callables/policies";
import {callable} from "../../../platform/callables/callable";

const entitlementCollection = "organizerEntitlements";

interface OrganizerEntitlementReadDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => number;
  checkRateLimit?: typeof defaultCheckRateLimit;
}

const defaultDeps: OrganizerEntitlementReadDeps = {
  firestore: () => admin.firestore(),
  now: Date.now,
  checkRateLimit: defaultCheckRateLimit,
};

type SkuCatalog = OrganizerEntitlementCallableResponse["skuCatalog"];
type ResponseGrant = OrganizerEntitlementCallableResponse["grants"][number];

/**
 * Returns the bounded entitlement projection for one managed organizer.
 * Admin internals (grantedBy, receiptRef, note) never leave the server.
 * @param {CallableRequest<unknown>} request Callable request.
 * @param {OrganizerEntitlementReadDeps} deps Injectable dependencies.
 * @return {Promise<OrganizerEntitlementCallableResponse>} Projection.
 */
export async function getOrganizerEntitlementHandler(
  request: CallableRequest<unknown>,
  deps: OrganizerEntitlementReadDeps = defaultDeps
): Promise<OrganizerEntitlementCallableResponse> {
  const uid = requireAuth(request);
  const data = validateCallableWithAjv<
    GetOrganizerEntitlementCallablePayload
  >(
    request,
    validateGetOrganizerEntitlementCallablePayload,
    normalizePayload
  );
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, uid, "getOrganizerEntitlement", {
    maxRequests: 30, windowMs: 60 * 1000,
  });
  const adminRoles = adminRolesFromToken(
    request.auth?.token as Record<string, unknown> | undefined);
  if (!adminRoles.includes("adminOwner")) {
    await requireOrganizerManager({
      db,
      organizerId: data.organizerId,
      actorUid: uid,
      need: "member",
    });
  }
  const snap = await db.collection(entitlementCollection)
    .doc(data.organizerId).get();
  const doc = snap.exists ? parseEntitlements(snap.data()) : null;
  const now = deps.now();
  const response: OrganizerEntitlementCallableResponse = {
    schemaVersion: 1,
    organizerId: data.organizerId,
    catalogVersion: organizerEntitlementSkuCatalog.catalogVersion,
    revision: doc?.revision ?? 0,
    grants: (doc?.grants ?? []).map((grant) => projectGrant(grant, now)),
    meters: {
      flightDaysUsed: doc?.meters.flightDaysUsed ?? 0,
      waConversationsUsed: doc?.meters.waConversationsUsed ?? 0,
    },
    skuCatalog: organizerEntitlementSkuCatalog.skus as unknown as SkuCatalog,
  };
  if (!validateOrganizerEntitlementCallableResponse(response)) {
    throw new Error("Invalid organizer entitlement response");
  }
  return response;
}

function projectGrant(
  grant: OrganizerEntitlementsDocument["grants"][number],
  nowMillis: number
): ResponseGrant {
  const catalogEntry = organizerEntitlementSkuCatalog.skus[grant.sku];
  const like = {
    grantId: grant.grantId,
    sku: grant.sku,
    unit: grant.unit,
    quantityTotal: grant.quantityTotal,
    quantityConsumed: grant.quantityConsumed,
    validFromMillis: toMillis(grant.validFrom),
    validUntilMillis: grant.validUntil === null ?
      null : toMillis(grant.validUntil),
    grantedAtMillis: toMillis(grant.grantedAt),
    revokedAtMillis: grant.revokedAt === null ?
      null : toMillis(grant.revokedAt),
  };
  return {
    grantId: grant.grantId,
    sku: grant.sku,
    skuLabel: catalogEntry?.label ?? grant.sku,
    unit: grant.unit,
    quantityTotal: grant.quantityTotal,
    quantityConsumed: grant.quantityConsumed,
    quantityRemaining: grantRemaining(like),
    validFromMillis: like.validFromMillis,
    validUntilMillis: like.validUntilMillis,
    source: grant.source,
    active: grantIsActive(like, nowMillis),
    revoked: grant.revokedAt !== null,
  };
}

function toMillis(value: {_seconds: number; _nanoseconds: number}): number {
  return value._seconds * 1000 + Math.floor(value._nanoseconds / 1_000_000);
}

function parseEntitlements(value: unknown): OrganizerEntitlementsDocument {
  if (!validateOrganizerEntitlementsDocument(value)) {
    throw new HttpsError(
      "failed-precondition",
      "This organizer’s plan couldn’t be read. Contact support."
    );
  }
  return value;
}

function normalizePayload(value: unknown): unknown {
  if (!value || typeof value !== "object" || Array.isArray(value)) {
    return value;
  }
  const data = value as Record<string, unknown>;
  return {
    ...data,
    organizerId: typeof data.organizerId === "string" ?
      data.organizerId.trim() : data.organizerId,
  };
}

export const getOrganizerEntitlement = callable({
  name: "getOrganizerEntitlement",
  policy: confirmedPeople("the organizer's managers, and admin staff"),
  input: validateGetOrganizerEntitlementCallablePayload,
  handler: (request) => getOrganizerEntitlementHandler(request),
});
