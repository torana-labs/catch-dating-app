import {getFirestore} from "firebase-admin/firestore";
import {CallableRequest} from "firebase-functions/v2/https";
import {requireAuth} from "../../../../platform/access/auth";
import {checkRateLimit} from "../../../../platform/callables/rateLimit";
import {CheckpointCloseoutStore} from "./checkpointCloseoutStore";
import {eventTeam} from "../../../../platform/callables/policies";
import {validateSetEventAssistanceCheckpointCloseoutCallablePayload} from
  "../../../../platform/generated/validators/setEventAssistanceCheckpointCloseoutInput";
import {callable} from "../../../../platform/callables/callable";

interface Dependencies {
  db: typeof getFirestore;
  rateLimit: typeof checkRateLimit;
  store: (db: ReturnType<typeof getFirestore>) =>
    Pick<CheckpointCloseoutStore, "set">;
}
const defaults: Dependencies = {db: getFirestore, rateLimit: checkRateLimit,
  store: (db) => new CheckpointCloseoutStore(db)};

export async function setEventAssistanceCheckpointCloseoutHandler(
  request: CallableRequest<unknown>, deps: Dependencies = defaults
) {
  const uid = requireAuth(request);
  const db = deps.db();
  await deps.rateLimit(db, uid, "setEventAssistanceCheckpointCloseout", {
    maxRequests: 30, windowMs: 60_000,
  });
  return deps.store(db).set(uid, request.data);
}
export const setEventAssistanceCheckpointCloseout = callable({
  name: "setEventAssistanceCheckpointCloseout",
  policy: eventTeam,
  input: validateSetEventAssistanceCheckpointCloseoutCallablePayload,
  handler: (request) => setEventAssistanceCheckpointCloseoutHandler(request),
});
