import {getFirestore} from "firebase-admin/firestore";
import {CallableRequest} from "firebase-functions/v2/https";
import {requireAuth} from "../../../../platform/access/auth";
import {checkRateLimit} from "../../../../platform/callables/rateLimit";
import {EventCheckpointStore} from "./checkpointStore";
import {eventTeam} from "../../../../platform/callables/policies";
import {validateRecordEventAssistanceCheckpointCallablePayload} from
  "../../../../platform/generated/validators/recordEventAssistanceCheckpointInput";
import {callable} from "../../../../platform/callables/callable";

interface Dependencies {
  db: typeof getFirestore;
  rateLimit: typeof checkRateLimit;
  store: (db: ReturnType<typeof getFirestore>) =>
    Pick<EventCheckpointStore, "record">;
}
const defaults: Dependencies = {db: getFirestore, rateLimit: checkRateLimit,
  store: (db) => new EventCheckpointStore(db)};

export async function recordEventAssistanceCheckpointHandler(
  request: CallableRequest<unknown>, deps: Dependencies = defaults
) {
  const uid = requireAuth(request);
  const db = deps.db();
  await deps.rateLimit(db, uid, "recordEventAssistanceCheckpoint", {
    maxRequests: 30, windowMs: 60_000,
  });
  return deps.store(db).record(uid, request.data);
}
export const recordEventAssistanceCheckpoint = callable({
  name: "recordEventAssistanceCheckpoint",
  policy: eventTeam,
  input: validateRecordEventAssistanceCheckpointCallablePayload,
  handler: (request) => recordEventAssistanceCheckpointHandler(request),
});
