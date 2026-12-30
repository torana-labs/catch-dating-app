import {getFirestore} from "firebase-admin/firestore";
import {CallableRequest} from "firebase-functions/v2/https";
import {requireAuth} from "../../../../platform/access/auth";
import {checkRateLimit} from "../../../../platform/callables/rateLimit";
import {EventDepartureRosterStore} from "./departureRosterStore";
import {eventTeam} from "../../../../platform/callables/policies";
import {validateGetEventAssistanceDepartureRosterCallablePayload} from
  "../../../../platform/generated/validators/getEventAssistanceDepartureRosterInput";
import {callable} from "../../../../platform/callables/callable";

interface Dependencies {
  db: typeof getFirestore;
  rateLimit: typeof checkRateLimit;
  store: (db: ReturnType<typeof getFirestore>) =>
    Pick<EventDepartureRosterStore, "get">;
}
const defaults: Dependencies = {db: getFirestore, rateLimit: checkRateLimit,
  store: (db) => new EventDepartureRosterStore(db)};

export async function getEventAssistanceDepartureRosterHandler(
  request: CallableRequest<unknown>, deps: Dependencies = defaults
) {
  const uid = requireAuth(request);
  const db = deps.db();
  await deps.rateLimit(db, uid, "getEventAssistanceDepartureRoster", {
    maxRequests: 60, windowMs: 60_000,
  });
  return deps.store(db).get(uid, request.data);
}

export const getEventAssistanceDepartureRoster = callable({
  name: "getEventAssistanceDepartureRoster",
  policy: eventTeam,
  input: validateGetEventAssistanceDepartureRosterCallablePayload,
  handler: (request) => getEventAssistanceDepartureRosterHandler(request),
});
