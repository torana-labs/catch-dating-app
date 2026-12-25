import {getFirestore} from "firebase-admin/firestore";
import {CallableRequest} from "firebase-functions/v2/https";
import {requireAuth} from "../../shared/auth";
import {checkRateLimit} from "../../shared/rateLimit";
import {EventGroupProgressStore} from "./groupProgressStore";
import {eventTeam} from "../../platform/callables/policies";
import {validateConfirmEventAssistanceDepartureCallablePayload} from
  "../../shared/generated/validators/confirmEventAssistanceDepartureInput";
import {callable} from "../../platform/callables/callable";
import {validateChangeEventAssistanceRouteCallablePayload} from
  "../../shared/generated/validators/changeEventAssistanceRouteInput";

interface Dependencies {
  db: typeof getFirestore;
  rateLimit: typeof checkRateLimit;
  store: (db: ReturnType<typeof getFirestore>) =>
    Pick<EventGroupProgressStore, "confirmDeparture" | "changeRoute">;
}
const defaults: Dependencies = {db: getFirestore, rateLimit: checkRateLimit,
  store: (db) => new EventGroupProgressStore(db)};

export async function confirmEventAssistanceDepartureHandler(
  request: CallableRequest<unknown>, deps: Dependencies = defaults
) {
  const uid = requireAuth(request);
  const db = deps.db();
  await deps.rateLimit(db, uid, "confirmEventAssistanceDeparture", {
    maxRequests: 30, windowMs: 60_000,
  });
  return deps.store(db).confirmDeparture(uid, request.data);
}

export async function changeEventAssistanceRouteHandler(
  request: CallableRequest<unknown>, deps: Dependencies = defaults
) {
  const uid = requireAuth(request);
  const db = deps.db();
  await deps.rateLimit(db, uid, "changeEventAssistanceRoute", {
    maxRequests: 30, windowMs: 60_000,
  });
  return deps.store(db).changeRoute(uid, request.data);
}

export const confirmEventAssistanceDeparture = callable({
  name: "confirmEventAssistanceDeparture",
  policy: eventTeam,
  input: validateConfirmEventAssistanceDepartureCallablePayload,
  handler: (request) => confirmEventAssistanceDepartureHandler(request),
});
export const changeEventAssistanceRoute = callable({
  name: "changeEventAssistanceRoute",
  policy: eventTeam,
  input: validateChangeEventAssistanceRouteCallablePayload,
  handler: (request) => changeEventAssistanceRouteHandler(request),
});
