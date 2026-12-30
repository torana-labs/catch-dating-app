import * as admin from "firebase-admin";
import {type CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../../platform/access/auth";
import {callable} from "../../../platform/callables/callable";
import {eventManagers} from "../../../platform/callables/policies";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import type {SaveEventGuestOptionsCallablePayload} from
  "../../../platform/generated/saveEventGuestOptionsCallablePayload";
import type {SaveEventGuestOptionsCallableResponse} from
  "../../../platform/generated/saveEventGuestOptionsCallableResponse";
import {validateSaveEventGuestOptionsCallablePayload} from
  "../../../platform/generated/validators/saveEventGuestOptionsInput";
import {eventRunSettingsFor, type EventRunSettingsPlan, guestMessageProblems}
  from "../../formats/eventRunSettings";
import {requireEventManager} from "./liveControl";
import {readRecordIfAny} from
  "../../../platform/records/checkedReads";
import {validateEventDocument} from
  "../../../platform/generated/validators/eventDocument";
import {validateEventSuccessPlanDocument} from
  "../../../platform/generated/validators/eventSuccessPlanDocument";

// What the event tells its guests by itself, and whether guests can add
// photos. Neither changes how the event runs, so unlike the rest of the setup
// (saveEventSuccessPlanSetup) the host can change them after guests booked,
// while the event runs and after it.

export interface GuestOptionsDeps {
  firestore: () => FirebaseFirestore.Firestore;
  serverTimestamp: () => FirebaseFirestore.FieldValue;
  checkRateLimit: typeof checkRateLimit;
}

const defaultDeps: GuestOptionsDeps = {
  firestore: () => admin.firestore(),
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
  checkRateLimit,
};

export async function saveEventGuestOptionsHandler(
  request: CallableRequest<unknown>, deps: GuestOptionsDeps = defaultDeps
): Promise<SaveEventGuestOptionsCallableResponse> {
  const uid = requireAuth(request);
  const {eventId, messages, guestPhotos} =
    validateCallableWithAjv<SaveEventGuestOptionsCallablePayload>(
      request, validateSaveEventGuestOptionsCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, uid, "saveEventGuestOptions",
    {maxRequests: 60, windowMs: 60 * 1000});
  await requireEventManager(db, eventId, uid);
  const planRef = db.collection("eventSuccessPlans").doc(eventId);
  await db.runTransaction(async (tx) => {
    const [eventSnap, planSnap] = await Promise.all([
      tx.get(db.collection("events").doc(eventId)), tx.get(planRef)]);
    const event = readRecordIfAny(eventSnap, validateEventDocument);
    const plan = readRecordIfAny(planSnap, validateEventSuccessPlanDocument);
    if (!event || !plan) {
      throw new HttpsError("failed-precondition",
        "The live event guide no longer exists.", {reason: "plan_missing"});
    }
    const settings = {
      ...eventRunSettingsFor(plan as EventRunSettingsPlan, event.eventFormat),
      messages, guestPhotos};
    const problems = guestMessageProblems(settings, plan.selectedModuleIds);
    if (problems.length > 0) {
      throw new HttpsError("failed-precondition", problems.join(" "));
    }
    // Saved run settings win over the plan's own fields when both exist.
    const at = plan.runSettings ? "runSettings." : "";
    tx.update(planRef, {
      [`${at}messages`]: messages,
      [`${at}guestPhotos`]: guestPhotos,
      updatedAt: deps.serverTimestamp(),
    });
  });
  return {eventId, saved: true};
}

export const saveEventGuestOptions = callable({
  name: "saveEventGuestOptions",
  policy: eventManagers,
  input: validateSaveEventGuestOptionsCallablePayload,
  handler: (request) => saveEventGuestOptionsHandler(request),
});
