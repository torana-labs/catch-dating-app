import {getFirestore} from "firebase-admin/firestore";
import {CallableRequest} from "firebase-functions/v2/https";
import {requireAuth} from "../../../../platform/access/auth";
import {checkRateLimit} from "../../../../platform/callables/rateLimit";
import {EventMembershipStore} from "./membershipStore";
import {eventTeam} from "../../../../platform/callables/policies";
import {validateTransferEventAssistanceGroupCallablePayload} from
  "../../../../platform/generated/validators/transferEventAssistanceGroupInput";
import {callable} from "../../../../platform/callables/callable";
interface Dependencies {
  db: typeof getFirestore;
  rateLimit: typeof checkRateLimit;
  store: (db: ReturnType<typeof getFirestore>) =>
    Pick<EventMembershipStore, "transfer">;
}
const defaults: Dependencies = {db: getFirestore, rateLimit: checkRateLimit,
  store: (db) => new EventMembershipStore(db)};
export async function transferEventAssistanceGroupHandler(
  request: CallableRequest<unknown>, deps: Dependencies = defaults
) {
  const actor = requireAuth(request);
  const db = deps.db();
  await deps.rateLimit(db, actor, "transferEventAssistanceGroup", {
    maxRequests: 30, windowMs: 60_000,
  });
  return deps.store(db).transfer(actor, request.data);
}
export const transferEventAssistanceGroup = callable({
  name: "transferEventAssistanceGroup",
  policy: eventTeam,
  input: validateTransferEventAssistanceGroupCallablePayload,
  handler: (request) => transferEventAssistanceGroupHandler(request),
});
