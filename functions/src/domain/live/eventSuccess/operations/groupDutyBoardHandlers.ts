import {getFirestore} from "firebase-admin/firestore";
import {CallableRequest} from "firebase-functions/v2/https";
import {requireAuth} from "../../../../platform/access/auth";
import {callable} from "../../../../platform/callables/callable";
import {eventTeam} from "../../../../platform/callables/policies";
import {checkRateLimit} from "../../../../platform/callables/rateLimit";
import {validateGetEventGroupDutiesCallablePayload} from
  "../../../../platform/generated/validators/getEventGroupDutiesInput";
import {EventGroupDutyBoardStore} from "./groupDutyBoardStore";

interface Dependencies {
  db: typeof getFirestore;
  rateLimit: typeof checkRateLimit;
  store: (db: ReturnType<typeof getFirestore>) =>
    Pick<EventGroupDutyBoardStore, "get">;
}
const defaults: Dependencies = {db: getFirestore, rateLimit: checkRateLimit,
  store: (db) => new EventGroupDutyBoardStore(db)};

export async function getEventGroupDutiesHandler(
  request: CallableRequest<unknown>, deps: Dependencies = defaults
) {
  const uid = requireAuth(request);
  const db = deps.db();
  await deps.rateLimit(db, uid, "getEventGroupDuties", {
    maxRequests: 60, windowMs: 60_000,
  });
  return deps.store(db).get(uid, request.data);
}

/** The caller's own live group duties at one event. */
export const getEventGroupDuties = callable({
  name: "getEventGroupDuties",
  policy: eventTeam,
  input: validateGetEventGroupDutiesCallablePayload,
  handler: (request) => getEventGroupDutiesHandler(request),
});
