import {getFirestore} from "firebase-admin/firestore";
import {CallableRequest} from "firebase-functions/v2/https";
import {requireAuth} from "../../../../platform/access/auth";
import {checkRateLimit} from "../../../../platform/callables/rateLimit";
import {EventParticipationStore} from "./participationStore";
import {eventGuestsAndTeam} from "../../../../platform/callables/policies";
import {validateGetEventAssistanceParticipationCallablePayload} from
  "../../../../platform/generated/validators/getEventAssistanceParticipationInput";
import {callable} from "../../../../platform/callables/callable";
import {validateSetEventAssistanceParticipationCallablePayload} from
  "../../../../platform/generated/validators/setEventAssistanceParticipationInput";

interface Dependencies {
  db: typeof getFirestore;
  rateLimit: typeof checkRateLimit;
  store: (db: ReturnType<typeof getFirestore>) =>
    Pick<EventParticipationStore, "get" | "set">;
}
const defaults: Dependencies = {db: getFirestore, rateLimit: checkRateLimit,
  store: (db) => new EventParticipationStore(db)};

export async function getEventAssistanceParticipationHandler(
  request: CallableRequest<unknown>, deps: Dependencies = defaults
) {
  const uid = requireAuth(request);
  const db = deps.db();
  await deps.rateLimit(db, uid, "getEventAssistanceParticipation", {
    maxRequests: 60, windowMs: 60_000,
  });
  return deps.store(db).get(uid, request.data);
}

export async function setEventAssistanceParticipationHandler(
  request: CallableRequest<unknown>, deps: Dependencies = defaults
) {
  const uid = requireAuth(request);
  const db = deps.db();
  await deps.rateLimit(db, uid, "setEventAssistanceParticipation", {
    maxRequests: 30, windowMs: 60_000,
  });
  return deps.store(db).set(uid, request.data);
}

export const getEventAssistanceParticipation = callable({
  name: "getEventAssistanceParticipation",
  policy: eventGuestsAndTeam,
  input: validateGetEventAssistanceParticipationCallablePayload,
  handler: (request) => getEventAssistanceParticipationHandler(request),
});
export const setEventAssistanceParticipation = callable({
  name: "setEventAssistanceParticipation",
  policy: eventGuestsAndTeam,
  input: validateSetEventAssistanceParticipationCallablePayload,
  handler: (request) => setEventAssistanceParticipationHandler(request),
});
