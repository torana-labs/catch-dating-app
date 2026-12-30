import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../../platform/access/auth";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {requireOrganizerManager} from "../../../platform/access/organizerManagerAuthority";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import {organizerTrackingPublicationPolicy,
  trackingConfigurationEligible} from "./organizerTrackingPublicationPolicy";
import type {OrganizerTrackingSettingsDocument} from
  "../../../platform/generated/organizerTrackingSettingsDocument";
import {validateSetOrganizerTrackingSettingsCallablePayload} from
  "../../../platform/generated/validators/setOrganizerTrackingSettingsInput";
import {validateOrganizerTrackingSettingsDocument} from
  "../../../platform/generated/validators/organizerTrackingSettingsDocument";
import {validateOrganizerTrackingSettingsCallableResponse} from
  "../../../platform/generated/validators/organizerTrackingSettingsOutput";
import {BRAND} from "../../../platform/generated/brand";
import {organizerManagers} from "../../../platform/callables/policies";
import {callable} from "../../../platform/callables/callable";
import {readRecord} from
  "../../../platform/records/checkedReads";
import {validateOrganizerDocument} from
  "../../../platform/generated/validators/organizerDocument";

export interface TrackingSettingsDependencies {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
  now: () => number;
}
const defaultDeps: TrackingSettingsDependencies = {
  firestore: () => admin.firestore(), checkRateLimit,
  now: () => Date.now(),
};

// The versioned, code-owned publication policy record. Neither organizer IDs,
// saved fields nor claim approval lift it.
const {publicationAllowed} = organizerTrackingPublicationPolicy;

function projection(organizerId: string, stored: unknown) {
  if (stored !== undefined && !validateOrganizerTrackingSettingsDocument(
    stored)) {
    throw new HttpsError("internal", "Tracking settings need review.");
  }
  const settings = stored as OrganizerTrackingSettingsDocument | undefined;
  if (settings && settings.organizerId !== organizerId) {
    throw new HttpsError("internal", "Tracking settings scope needs review.");
  }
  const result = {organizerId, revision: settings?.revision ?? 0,
    metaPixelId: settings?.metaPixelId ?? null,
    googleMeasurementId: settings?.googleMeasurementId ?? null,
    enabled: publicationAllowed, publicationAllowed,
    policyReason: organizerTrackingPublicationPolicy.blockedReason,
    canEdit: true, editBlockedReason: "none" as const};
  if (!validateOrganizerTrackingSettingsCallableResponse(result)) {
    throw new HttpsError("internal", "Tracking settings need review.");
  }
  return result;
}

export async function setOrganizerTrackingSettingsHandler(
  request: CallableRequest<unknown>, deps = defaultDeps
) {
  const actorUid = requireAuth(request);
  const command = validateCallableWithAjv(request,
    validateSetOrganizerTrackingSettingsCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "setOrganizerTrackingSettings", {
    maxRequests: 10, windowMs: 60 * 1000,
  });
  return db.runTransaction(async (transaction) => {
    await requireOrganizerManager({db, organizerId: command.organizerId,
      actorUid, transaction, need: "page"});
    const organizerSnapshot = await transaction.get(db.collection("organizers")
      .doc(command.organizerId));
    const organizer = readRecord(organizerSnapshot,
      validateOrganizerDocument);
    if (!trackingConfigurationEligible(organizer)) {
      throw new HttpsError("failed-precondition",
        "Tracking settings require a first-party " +
        "or verified claimed organizer.");
    }
    const ref = db.collection("organizerTrackingSettings").doc(
      command.organizerId);
    const snapshot = await transaction.get(ref);
    const current = projection(command.organizerId,
      snapshot.exists ? snapshot.data() : undefined);
    if (command.expectedRevision !== current.revision) {
      throw new HttpsError("aborted",
        "Tracking settings changed. Refresh before saving.");
    }
    if (command.enabled && !publicationAllowed) {
      throw new HttpsError("failed-precondition",
        `Advertising publication requires ${BRAND.name} policy ` +
        "and live integration review.");
    }
    if (current.revision === Number.MAX_SAFE_INTEGER) {
      throw new HttpsError("failed-precondition",
        "Tracking revision needs review.");
    }
    const next: OrganizerTrackingSettingsDocument = {
      organizerId: command.organizerId, revision: current.revision + 1,
      metaPixelId: command.metaPixelId,
      googleMeasurementId: command.googleMeasurementId,
      enabled: publicationAllowed,
      updatedByUid: actorUid, updatedAtMillis: deps.now(),
    };
    if (!validateOrganizerTrackingSettingsDocument(next)) {
      throw new HttpsError("internal", "Tracking settings need review.");
    }
    transaction.set(ref, next);
    return projection(command.organizerId, next);
  });
}

export const setOrganizerTrackingSettings = callable({
  name: "setOrganizerTrackingSettings",
  policy: organizerManagers,
  input: validateSetOrganizerTrackingSettingsCallablePayload,
  handler: (request) => setOrganizerTrackingSettingsHandler(request),
});
