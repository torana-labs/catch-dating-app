import {getFirestore} from "firebase-admin/firestore";
import {CallableRequest} from "firebase-functions/v2/https";
import {requireAuth} from "../../../../platform/access/auth";
import {checkRateLimit} from "../../../../platform/callables/rateLimit";
import {EventAssistanceHostGuestsStore} from "./hostGuestsStore";
import {eventManagers} from "../../../../platform/callables/policies";
import {validateGetEventAssistanceHostGuestsCallablePayload} from
  "../../../../platform/generated/validators/getEventAssistanceHostGuestsInput";
import {callable} from "../../../../platform/callables/callable";

interface Dependencies {
  db: typeof getFirestore;
  rateLimit: typeof checkRateLimit;
  store: (db: ReturnType<typeof getFirestore>) =>
    Pick<EventAssistanceHostGuestsStore, "get">;
}
const defaults: Dependencies = {db: getFirestore, rateLimit: checkRateLimit,
  store: (db) => new EventAssistanceHostGuestsStore(db)};

export async function getEventAssistanceHostGuestsHandler(
  request: CallableRequest<unknown>, deps: Dependencies = defaults
) {
  const uid = requireAuth(request);
  const db = deps.db();
  await deps.rateLimit(db, uid, "getEventAssistanceHostGuests", {
    maxRequests: 30, windowMs: 60_000,
  });
  return deps.store(db).get(uid, request.data);
}

export const getEventAssistanceHostGuests = callable({
  name: "getEventAssistanceHostGuests",
  policy: eventManagers,
  input: validateGetEventAssistanceHostGuestsCallablePayload,
  handler: (request) => getEventAssistanceHostGuestsHandler(request),
});
