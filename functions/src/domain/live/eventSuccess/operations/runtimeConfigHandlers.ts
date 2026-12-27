import {getFirestore} from "firebase-admin/firestore";
import {CallableRequest} from "firebase-functions/v2/https";
import {requireAuth} from "../../../../platform/access/auth";
import {checkRateLimit} from "../../../../platform/callables/rateLimit";
import {EventAssistanceRuntimeConfigStore} from "./runtimeConfigStore";
import {eventManagers} from "../../../../platform/callables/policies";
import {validateGetEventAssistanceRuntimeConfigCallablePayload} from
  "../../../../platform/generated/validators/getEventAssistanceRuntimeConfigInput";
import {callable} from "../../../../platform/callables/callable";
import {validateSetEventAssistanceRuntimeConfigCallablePayload} from
  "../../../../platform/generated/validators/setEventAssistanceRuntimeConfigInput";

interface Dependencies {
  db: typeof getFirestore;
  rateLimit: typeof checkRateLimit;
  store: (db: ReturnType<typeof getFirestore>) =>
    Pick<EventAssistanceRuntimeConfigStore, "get" | "set">;
}
const defaults: Dependencies = {db: getFirestore, rateLimit: checkRateLimit,
  store: (db) => new EventAssistanceRuntimeConfigStore(db)};

export async function getEventAssistanceRuntimeConfigHandler(
  request: CallableRequest<unknown>, deps: Dependencies = defaults
) {
  const uid = requireAuth(request);
  const db = deps.db();
  await deps.rateLimit(db, uid, "getEventAssistanceRuntimeConfig", {
    maxRequests: 60, windowMs: 60_000,
  });
  return deps.store(db).get(uid, request.data);
}

export async function setEventAssistanceRuntimeConfigHandler(
  request: CallableRequest<unknown>, deps: Dependencies = defaults
) {
  const uid = requireAuth(request);
  const db = deps.db();
  await deps.rateLimit(db, uid, "setEventAssistanceRuntimeConfig", {
    maxRequests: 30, windowMs: 60_000,
  });
  return deps.store(db).set(uid, request.data);
}

export const getEventAssistanceRuntimeConfig = callable({
  name: "getEventAssistanceRuntimeConfig",
  policy: eventManagers,
  input: validateGetEventAssistanceRuntimeConfigCallablePayload,
  handler: (request) => getEventAssistanceRuntimeConfigHandler(request),
});
export const setEventAssistanceRuntimeConfig = callable({
  name: "setEventAssistanceRuntimeConfig",
  policy: eventManagers,
  input: validateSetEventAssistanceRuntimeConfigCallablePayload,
  handler: (request) => setEventAssistanceRuntimeConfigHandler(request),
});
