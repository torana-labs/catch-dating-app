import {getFirestore} from "firebase-admin/firestore";
import {CallableRequest} from "firebase-functions/v2/https";
import {requireAuth} from "../../../../platform/access/auth";
import {checkRateLimit} from "../../../../platform/callables/rateLimit";
import {EventAssistanceSettingsStore} from "./policySettingsStore";
import {eventManagers} from "../../../../platform/callables/policies";
import {validateSetEventAssistanceSettingCallablePayload} from
  "../../../../platform/generated/validators/setEventAssistanceSettingInput";
import {callable} from "../../../../platform/callables/callable";

interface Dependencies {
  db: typeof getFirestore;
  rateLimit: typeof checkRateLimit;
  store: (db: ReturnType<typeof getFirestore>) =>
    Pick<EventAssistanceSettingsStore, "set">;
}
const defaults: Dependencies = {db: getFirestore, rateLimit: checkRateLimit,
  store: (db) => new EventAssistanceSettingsStore(db)};

export async function setEventAssistanceSettingHandler(
  request: CallableRequest<unknown>, deps: Dependencies = defaults
) {
  const uid = requireAuth(request);
  const db = deps.db();
  await deps.rateLimit(db, uid, "setEventAssistanceSetting", {
    maxRequests: 30, windowMs: 60_000,
  });
  return deps.store(db).set(uid, request.data);
}

export const setEventAssistanceSetting = callable({
  name: "setEventAssistanceSetting",
  policy: eventManagers,
  input: validateSetEventAssistanceSettingCallablePayload,
  handler: (request) => setEventAssistanceSettingHandler(request),
});
