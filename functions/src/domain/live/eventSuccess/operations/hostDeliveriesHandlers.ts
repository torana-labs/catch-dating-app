import {getFirestore} from "firebase-admin/firestore";
import {CallableRequest} from "firebase-functions/v2/https";
import {requireAuth} from "../../../../platform/access/auth";
import {checkRateLimit} from "../../../../platform/callables/rateLimit";
import {EventAssistanceDeliveriesStore} from "./hostDeliveriesStore";
import {eventManagers} from "../../../../platform/callables/policies";
import {validateRepairEventAssistanceDeliveryCallablePayload} from
  "../../../../platform/generated/validators/repairEventAssistanceDeliveryInput";
import {callable} from "../../../../platform/callables/callable";

interface Dependencies {
  db: typeof getFirestore;
  rateLimit: typeof checkRateLimit;
  store: (db: ReturnType<typeof getFirestore>) =>
    Pick<EventAssistanceDeliveriesStore, "repair">;
}
const defaults: Dependencies = {db: getFirestore, rateLimit: checkRateLimit,
  store: (db) => new EventAssistanceDeliveriesStore(db)};

export async function repairEventAssistanceDeliveryHandler(
  request: CallableRequest<unknown>, deps: Dependencies = defaults
) {
  const uid = requireAuth(request);
  const db = deps.db();
  await deps.rateLimit(db, uid, "repairEventAssistanceDelivery", {
    maxRequests: 30, windowMs: 60_000,
  });
  return deps.store(db).repair(uid, request.data);
}

export const repairEventAssistanceDelivery = callable({
  name: "repairEventAssistanceDelivery",
  policy: eventManagers,
  input: validateRepairEventAssistanceDeliveryCallablePayload,
  handler: (request) => repairEventAssistanceDeliveryHandler(request),
});
