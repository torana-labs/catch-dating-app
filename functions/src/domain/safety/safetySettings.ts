import * as admin from "firebase-admin";
import {Timestamp} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {requireAdminRole} from "../../platform/access/adminAuth";
import {setAdminAuditLogInTransaction} from "../../platform/access/adminAudit";
import {checkRateLimit as defaultCheckRateLimit} from "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import type {SafetySettingsDocument} from
  "../../platform/generated/firestoreAdminTypes";
import type {AdminGetSafetySettingsCallableResponse} from
  "../../platform/generated/adminGetSafetySettingsCallableResponse";
import type {AdminUpdateSafetySettingsCallablePayload} from
  "../../platform/generated/adminUpdateSafetySettingsCallablePayload";
import {validateAdminGetSafetySettingsCallablePayload} from
  "../../platform/generated/validators/adminGetSafetySettingsInput";
import {validateAdminUpdateSafetySettingsCallablePayload} from
  "../../platform/generated/validators/adminUpdateSafetySettingsInput";
import {
  SAFETY_DEADLINES,
  SAFETY_OPS_ROLES,
  SAFETY_OWNER_ROLES,
  SAFETY_RETENTION_DAYS_AFTER_DELETION,
  SAFETY_SETTINGS_PATH,
  SAFETY_STEP_ROLES,
  SafetySettings,
  readSafetySettings,
} from "./safetyPolicy";
import {
  callable,
  type CallableContext,
  type CallableSpec,
  runCallable,
} from "../../platform/callables/callable";
import {adminRoles} from "../../platform/callables/policies";
import type {AdminContext} from "../../platform/access/adminAuth";

export interface SafetySettingsDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => Timestamp;
  serverTimestamp: () => FirebaseFirestore.FieldValue;
  checkRateLimit?: typeof defaultCheckRateLimit;
}

const defaultDeps: SafetySettingsDeps = {
  firestore: () => admin.firestore(),
  now: () => Timestamp.now(),
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
  checkRateLimit: defaultCheckRateLimit,
};

function settingsResponse(settings: SafetySettings):
  AdminGetSafetySettingsCallableResponse {
  return {
    settings,
    deadlines: {...SAFETY_DEADLINES},
    stepRoles: {...SAFETY_STEP_ROLES},
    retentionDaysAfterDeletion: SAFETY_RETENTION_DAYS_AFTER_DELETION,
  };
}

/**
 * Reads Settings → Safety.
 * @param {CallableRequest<unknown>} request Callable request.
 * @param {SafetySettingsDeps} deps Dependencies.
 * @return {Promise<AdminGetSafetySettingsCallableResponse>} Settings.
 */
export async function adminGetSafetySettingsHandler(
  request: CallableRequest<unknown>,
  deps: SafetySettingsDeps = defaultDeps
): Promise<AdminGetSafetySettingsCallableResponse> {
  requireAdminRole(request, SAFETY_OPS_ROLES);
  validateCallableWithAjv(request,
    validateAdminGetSafetySettingsCallablePayload, (data) => data ?? {});
  return settingsResponse(await readSafetySettings(deps.firestore()));
}

/**
 * Owner-only: replaces the reasons and rules. Codes stay unique; a reason
 * already used on reports is switched off rather than removed.
 * Policy: SAFETY_OWNER_ROLES (STR-10).
 * @param {SafetySettingsDeps} deps Dependencies.
 * @return {CallableSpec} The callable.
 */
export function adminUpdateSafetySettingsSpec(
  deps: SafetySettingsDeps = defaultDeps):
  CallableSpec<
    AdminUpdateSafetySettingsCallablePayload,
    AdminContext,
    AdminGetSafetySettingsCallableResponse> {
  return {
    name: "adminUpdateSafetySettings",
    policy: adminRoles(SAFETY_OWNER_ROLES),
    input: validateAdminUpdateSafetySettingsCallablePayload,
    handle: (context) => adminUpdateSafetySettingsWork(context, deps),
  };
}

/** The deployed path of adminUpdateSafetySettings, for tests. */
export function adminUpdateSafetySettingsHandler(
  request: CallableRequest<unknown>, deps: SafetySettingsDeps = defaultDeps):
  Promise<AdminGetSafetySettingsCallableResponse> {
  return runCallable(adminUpdateSafetySettingsSpec(deps), request);
}

async function adminUpdateSafetySettingsWork(
  {request, data: payload, actor: context}:
    CallableContext<AdminUpdateSafetySettingsCallablePayload, AdminContext>,
  deps: SafetySettingsDeps):
  Promise<AdminGetSafetySettingsCallableResponse> {
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, context.uid, "adminUpdateSafetySettings",
    {maxRequests: 20, windowMs: 60_000});
  const codes = payload.reasons.map((reason) => reason.code);
  if (new Set(codes).size !== codes.length) {
    throw new HttpsError("invalid-argument", "Each reason needs its own code.");
  }
  if (!payload.reasons.some((reason) => reason.active)) {
    throw new HttpsError("invalid-argument",
      "Keep at least one reason people can choose.");
  }
  const now = deps.now();
  const ref = db.doc(SAFETY_SETTINGS_PATH);
  const document: SafetySettingsDocument = {
    schemaVersion: 1,
    reasons: payload.reasons.map((reason) => ({
      ...reason,
      label: reason.label.trim(),
    })),
    restrictOnSevereReport: payload.restrictOnSevereReport,
    organizerBlockLists: payload.organizerBlockLists,
    organizerReports: payload.organizerReports,
    updatedAt: now,
    updatedByUid: context.uid,
  };
  await db.runTransaction(async (tx) => {
    const before = await readSafetySettings(db, tx);
    const removed = before.reasons.map((reason) => reason.code)
      .filter((code) => !codes.includes(code));
    if (removed.length > 0) {
      throw new HttpsError("failed-precondition",
        `Switch reasons off instead of removing them: ${removed.join(", ")}.`);
    }
    tx.set(ref, document);
    setAdminAuditLogInTransaction(tx, db, context, {
      action: "adminUpdateSafetySettings",
      targetPath: SAFETY_SETTINGS_PATH,
      request,
      before: {
        reasons: before.reasons.length,
        restrictOnSevereReport: before.restrictOnSevereReport,
        organizerBlockLists: before.organizerBlockLists,
        organizerReports: before.organizerReports,
      },
      after: {
        reasons: document.reasons.length,
        restrictOnSevereReport: document.restrictOnSevereReport,
        organizerBlockLists: document.organizerBlockLists,
        organizerReports: document.organizerReports,
      },
      serverTimestamp: deps.serverTimestamp,
    });
  });
  return settingsResponse({
    reasons: document.reasons,
    restrictOnSevereReport: document.restrictOnSevereReport,
    organizerBlockLists: document.organizerBlockLists,
    organizerReports: document.organizerReports,
    updatedAtMillis: now.toMillis(),
    updatedByUid: context.uid,
  });
}

export const adminGetSafetySettings = callable({
  name: "adminGetSafetySettings",
  policy: adminRoles(SAFETY_OPS_ROLES),
  input: validateAdminGetSafetySettingsCallablePayload,
  handler: (request) => adminGetSafetySettingsHandler(request),
});

export const adminUpdateSafetySettings = callable(
  adminUpdateSafetySettingsSpec());
