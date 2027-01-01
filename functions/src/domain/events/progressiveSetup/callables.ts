import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../../platform/access/auth";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import {validateCreatePrivateEventSetupCallablePayload} from
  "../../../platform/generated/validators/createPrivateEventSetupInput";
import {validateUpdatePrivateEventBasicsCallablePayload} from
  "../../../platform/generated/validators/updatePrivateEventBasicsInput";
import {
  createPrivateEventSetup as createSetup,
  updatePrivateEventBasics as updateBasics,
  ProgressiveSetupDependencies,
} from "./service";
import {createPrivateEventSeries as createSeries} from "./series";
import {publishEventSeries as publishSeries} from "./seriesPublication";
import {validatePublishEventSeriesCallablePayload} from
  "../../../platform/generated/validators/publishEventSeriesInput";
import {validateCreatePrivateEventSeriesCallablePayload} from
  "../../../platform/generated/validators/createPrivateEventSeriesInput";
import {validatePrivateEventSeriesCallableResponse} from
  "../../../platform/generated/validators/privateEventSeriesOutput";
import {updatePrivateEventPreferences as updatePreferences} from
  "./preferences";
import {validateUpdatePrivateEventPreferencesCallablePayload} from
  "../../../platform/generated/validators/updatePrivateEventPreferencesInput";
import {assertPrivateEventBasicsEditable} from "./commitments";

import {updatePrivateEventDetails as updateDetails} from "./details";
import {validateUpdatePrivateEventDetailsCallablePayload} from
  "../../../platform/generated/validators/updatePrivateEventDetailsInput";
import {validatePrivateEventSetupMutationCallableResponse} from
  "../../../platform/generated/validators/privateEventSetupMutationOutput";

import {setEventPublication as setPublication} from "./publication";
import {validateSetEventPublicationCallablePayload} from
  "../../../platform/generated/validators/setEventPublicationInput";
import {validateEventPublicationCallableResponse} from
  "../../../platform/generated/validators/eventPublicationOutput";
import {eventManagers, organizerManagers} from
  "../../../platform/callables/policies";
import {callable} from "../../../platform/callables/callable";

export interface SetupCallableDependencies {
  nowMillis?: () => number;
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
  service: (db: FirebaseFirestore.Firestore) => ProgressiveSetupDependencies;
}

export interface PublicationCallableDependencies extends
  SetupCallableDependencies {
  /** Live: arms the messages the organizer's defaults ask for. */
  armDefaultMoments: (params: {
    db: FirebaseFirestore.Firestore;
    eventId: string;
    organizerId: string;
    actorUid: string;
    nowMillis: number;
  }) => Promise<unknown>;
}

export const setupCallableDependencies: SetupCallableDependencies = {
  firestore: () => admin.firestore(),
  checkRateLimit,
  service: (db) => ({
    db,
    timestampFromMillis: admin.firestore.Timestamp.fromMillis,
    serverTimestamp: admin.firestore.FieldValue.serverTimestamp,
    assertBasicsEditable: assertPrivateEventBasicsEditable,
  }),
};

/** Authenticated entry point; transaction owns final manager authority. */
export async function createPrivateEventSetupHandler(
  request: CallableRequest<unknown>, deps = setupCallableDependencies
) {
  const actorUid = requireAuth(request);
  const command = validateCallableWithAjv(request,
    validateCreatePrivateEventSetupCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "createPrivateEventSetup", {
    maxRequests: 10, windowMs: 60 * 1000,
  });
  return createSetup({actorUid, command, deps: deps.service(db)});
}

/** Keeps mutation request identity intact through the service receipt. */
export async function updatePrivateEventBasicsHandler(
  request: CallableRequest<unknown>, deps = setupCallableDependencies
) {
  const actorUid = requireAuth(request);
  const command = validateCallableWithAjv(request,
    validateUpdatePrivateEventBasicsCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "updatePrivateEventBasics", {
    maxRequests: 30, windowMs: 60 * 1000,
  });
  return updateBasics({actorUid, command, deps: deps.service(db)});
}

/** A weekly series has its own bucket: one request creates up to eight. */
export async function createPrivateEventSeriesHandler(
  request: CallableRequest<unknown>, deps = setupCallableDependencies
) {
  const actorUid = requireAuth(request);
  const command = validateCallableWithAjv(request,
    validateCreatePrivateEventSeriesCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "createPrivateEventSeries", {
    maxRequests: 5, windowMs: 10 * 60 * 1000,
  });
  const result = await createSeries({actorUid, command,
    deps: deps.service(db)});
  if (!validatePrivateEventSeriesCallableResponse(result)) {
    throw new HttpsError("internal", "Invalid event series result.");
  }
  return result;
}

export const createPrivateEventSeries = callable({
  name: "createPrivateEventSeries",
  policy: organizerManagers,
  input: validateCreatePrivateEventSeriesCallablePayload,
  handler: (request) => createPrivateEventSeriesHandler(request),
});

export const createPrivateEventSetup = callable({
  name: "createPrivateEventSetup",
  policy: organizerManagers,
  input: validateCreatePrivateEventSetupCallablePayload,
  handler: (request) => createPrivateEventSetupHandler(request),
});
export const updatePrivateEventBasics = callable({
  name: "updatePrivateEventBasics",
  policy: eventManagers,
  input: validateUpdatePrivateEventBasicsCallablePayload,
  handler: (request) => updatePrivateEventBasicsHandler(request),
});

/** Saves a reviewed event-local settings snapshot in private storage. */
export async function updatePrivateEventPreferencesHandler(
  request: CallableRequest<unknown>, deps = setupCallableDependencies
) {
  const actorUid = requireAuth(request);
  const command = validateCallableWithAjv(request,
    validateUpdatePrivateEventPreferencesCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "updatePrivateEventPreferences", {
    maxRequests: 30, windowMs: 60 * 1000,
  });
  return updatePreferences({actorUid, command, deps: deps.service(db)});
}

export const updatePrivateEventPreferences = callable({
  name: "updatePrivateEventPreferences",
  policy: eventManagers,
  input: validateUpdatePrivateEventPreferencesCallablePayload,
  handler: (request) => updatePrivateEventPreferencesHandler(request),
});

/** Adds optional details without publishing or activating paid admission. */
export async function updatePrivateEventDetailsHandler(
  request: CallableRequest<unknown>, deps = setupCallableDependencies
) {
  const actorUid = requireAuth(request);
  const command = validateCallableWithAjv(request,
    validateUpdatePrivateEventDetailsCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "updatePrivateEventDetails", {
    maxRequests: 30, windowMs: 60 * 1000,
  });
  const result = await updateDetails({actorUid, command,
    deps: deps.service(db)});
  if (!validatePrivateEventSetupMutationCallableResponse(result)) {
    throw new HttpsError("internal", "Invalid event setup result.");
  }
  return result;
}
export const updatePrivateEventDetails = callable({
  name: "updatePrivateEventDetails",
  policy: eventManagers,
  input: validateUpdatePrivateEventDetailsCallablePayload,
  handler: (request) => updatePrivateEventDetailsHandler(request),
});

/** Changes visibility; registration and guest state stay separate. */
export async function setEventPublicationHandler(
  request: CallableRequest<unknown>, deps: PublicationCallableDependencies
) {
  const actorUid = requireAuth(request);
  const command = validateCallableWithAjv(request,
    validateSetEventPublicationCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "setEventPublication", {
    maxRequests: 15, windowMs: 60 * 1000,
  });
  const result = await setPublication({actorUid, command,
    deps: deps.service(db)});
  if (!validateEventPublicationCallableResponse(result)) {
    throw new HttpsError("internal", "Invalid event publication result.");
  }
  // The organizer's automatic-message defaults arm their moments once the
  // event is public; each is create-only, so settings saves change nothing.
  if (!result.replayed && result.publicationState === "published") {
    await deps.armDefaultMoments({db, eventId: command.eventId,
      organizerId: command.organizerId, actorUid,
      nowMillis: (deps.nowMillis ?? Date.now)()});
  }
  return result;
}

/** Publishes several dates of a series, with each one's own outcome. */
export async function publishEventSeriesHandler(
  request: CallableRequest<unknown>, deps: PublicationCallableDependencies
) {
  const actorUid = requireAuth(request);
  const command = validateCallableWithAjv(request,
    validatePublishEventSeriesCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "publishEventSeries", {
    maxRequests: 6, windowMs: 60 * 1000,
  });
  const nowMillis = (deps.nowMillis ?? Date.now)();
  return publishSeries({actorUid, command,
    deps: deps.service(db), nowMillis,
    onPublished: (eventId) => deps.armDefaultMoments({db, eventId,
      organizerId: command.organizerId, actorUid, nowMillis})});
}
