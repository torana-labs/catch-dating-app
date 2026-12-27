import {getFirestore} from "firebase-admin/firestore";
import {CallableRequest} from "firebase-functions/v2/https";
import {requireAuth} from "../../../../platform/access/auth";
import {checkRateLimit} from "../../../../platform/callables/rateLimit";
import {CheckpointReporterStore} from "./checkpointReporterStore";
import {eventTeam} from "../../../../platform/callables/policies";
import {
  validateReassignEventAssistanceCheckpointReporterCallablePayload,
} from
  "../../../../platform/generated/validators/reassignEventAssistanceCheckpointReporterInput";
import {callable} from "../../../../platform/callables/callable";

interface Dependencies {
  db: typeof getFirestore;
  rateLimit: typeof checkRateLimit;
  store: (db: ReturnType<typeof getFirestore>) =>
    Pick<CheckpointReporterStore, "reassign">;
}
const defaults: Dependencies = {db: getFirestore, rateLimit: checkRateLimit,
  store: (db) => new CheckpointReporterStore(db)};

export async function reassignEventAssistanceCheckpointReporterHandler(
  request: CallableRequest<unknown>, deps: Dependencies = defaults
) {
  const uid = requireAuth(request);
  const db = deps.db();
  await deps.rateLimit(db, uid, "reassignEventAssistanceCheckpointReporter", {
    maxRequests: 30, windowMs: 60_000,
  });
  return deps.store(db).reassign(uid, request.data);
}
export const reassignEventAssistanceCheckpointReporter = callable({
  name: "reassignEventAssistanceCheckpointReporter",
  policy: eventTeam,
  input: validateReassignEventAssistanceCheckpointReporterCallablePayload,
  handler: (request) =>
    reassignEventAssistanceCheckpointReporterHandler(request),
});
