import {getFirestore} from "firebase-admin/firestore";
import {CallableRequest} from "firebase-functions/v2/https";
import {requireAuth} from "../../../../platform/access/auth";
import {checkRateLimit} from "../../../../platform/callables/rateLimit";
import {EventAssistanceCasesStore} from "./hostCasesStore";
import {eventManagers} from "../../../../platform/callables/policies";
import {validateResolveEventAssistanceCaseCallablePayload} from
  "../../../../platform/generated/validators/resolveEventAssistanceCaseInput";
import {callable} from "../../../../platform/callables/callable";

interface Dependencies {
  db: typeof getFirestore;
  rateLimit: typeof checkRateLimit;
  store: (db: ReturnType<typeof getFirestore>) =>
    Pick<EventAssistanceCasesStore, "resolve">;
}
const defaults: Dependencies = {db: getFirestore, rateLimit: checkRateLimit,
  store: (db) => new EventAssistanceCasesStore(db)};

export async function resolveEventAssistanceCaseHandler(
  request: CallableRequest<unknown>, deps: Dependencies = defaults
) {
  const uid = requireAuth(request);
  const db = deps.db();
  await deps.rateLimit(db, uid, "resolveEventAssistanceCase", {
    maxRequests: 30, windowMs: 60_000,
  });
  return deps.store(db).resolve(uid, request.data);
}

export const resolveEventAssistanceCase = callable({
  name: "resolveEventAssistanceCase",
  policy: eventManagers,
  input: validateResolveEventAssistanceCaseCallablePayload,
  handler: (request) => resolveEventAssistanceCaseHandler(request),
});
