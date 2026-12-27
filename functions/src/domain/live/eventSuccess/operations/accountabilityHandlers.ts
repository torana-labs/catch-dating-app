import {getFirestore} from "firebase-admin/firestore";
import {CallableRequest} from "firebase-functions/v2/https";
import {requireAuth} from "../../../../platform/access/auth";
import {checkRateLimit} from "../../../../platform/callables/rateLimit";
import {EventAccountabilityStore} from "./accountabilityStore";
import {eventTeam} from "../../../../platform/callables/policies";
import {validateResolveEventAssistanceAccountabilityCallablePayload} from
  "../../../../platform/generated/validators/resolveEventAssistanceAccountabilityInput";
import {callable} from "../../../../platform/callables/callable";

interface Dependencies {
  db: typeof getFirestore;
  rateLimit: typeof checkRateLimit;
  store: (db: ReturnType<typeof getFirestore>) =>
    Pick<EventAccountabilityStore, "resolve">;
}
const defaults: Dependencies = {db: getFirestore, rateLimit: checkRateLimit,
  store: (db) => new EventAccountabilityStore(db)};

export async function resolveEventAssistanceAccountabilityHandler(
  request: CallableRequest<unknown>, deps: Dependencies = defaults
) {
  const uid = requireAuth(request);
  const db = deps.db();
  await deps.rateLimit(db, uid, "resolveEventAssistanceAccountability", {
    maxRequests: 30, windowMs: 60_000,
  });
  return deps.store(db).resolve(uid, request.data);
}

export const resolveEventAssistanceAccountability = callable({
  name: "resolveEventAssistanceAccountability",
  policy: eventTeam,
  input: validateResolveEventAssistanceAccountabilityCallablePayload,
  handler: (request) => resolveEventAssistanceAccountabilityHandler(request),
});
