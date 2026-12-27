import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../../platform/access/auth";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import {validateUpdateOrganizerEventSetupDefaultsCallablePayload} from
  "../../../platform/generated/validators/updateOrganizerEventSetupDefaultsInput";
import {validateUpdateOrganizerEventSetupDefaultsCallableResponse} from
  "../../../platform/generated/validators/updateOrganizerEventSetupDefaultsOutput";
import {appManagerEventSetupDefaults} from "./appDefaultsView";
import {eventSetupDefaultsDependencies} from "./dependencies";
import {updateManagerEventSetupDefaults} from "./service";
import {organizerManagers} from "../../../platform/callables/policies";
import {callable} from "../../../platform/callables/callable";

export interface DefaultsCallableDependencies {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
}

const defaultDeps: DefaultsCallableDependencies = {
  firestore: () => admin.firestore(), checkRateLimit,
};

/** Stores private suggestions without activating event or payment features. */
export async function updateOrganizerEventSetupDefaultsHandler(
  request: CallableRequest<unknown>, deps = defaultDeps
) {
  const actorUid = requireAuth(request);
  const command = validateCallableWithAjv(request,
    validateUpdateOrganizerEventSetupDefaultsCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "updateOrganizerEventSetupDefaults", {
    maxRequests: 10, windowMs: 60 * 1000,
  });
  const updated = await updateManagerEventSetupDefaults({actorUid, command,
    deps: eventSetupDefaultsDependencies(db)});
  // Published Host apps refuse preference keys they do not know.
  const result = {...updated,
    current: appManagerEventSetupDefaults(updated.current)};
  if (!validateUpdateOrganizerEventSetupDefaultsCallableResponse(result)) {
    throw new HttpsError("internal", "Organizer defaults need review.");
  }
  return result;
}

export const updateOrganizerEventSetupDefaults = callable({
  name: "updateOrganizerEventSetupDefaults",
  policy: organizerManagers,
  input: validateUpdateOrganizerEventSetupDefaultsCallablePayload,
  handler: (request) => updateOrganizerEventSetupDefaultsHandler(request),
});
