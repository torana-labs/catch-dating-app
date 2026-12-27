
import * as admin from "firebase-admin";
import {CallableRequest} from "firebase-functions/v2/https";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {currentSalesEmployee} from "../callables";
import {listFitQueue, refreshFitQueue, refreshFitQueueBatch,
  type FitQueueDeps} from "./service";
import {salesManagers} from "../../../platform/callables/policies";
import {callableWithLimits, checkedByHandler} from
  "../../../platform/callables/callable";

const limits = {concurrency: 10,
  maxInstances: 5, memory: "256MiB" as const, timeoutSeconds: 30};

async function context(request: CallableRequest<unknown>, action: string) {
  const principal = await currentSalesEmployee(request);
  const db = admin.firestore();
  await checkRateLimit(db, principal.uid, `sales-fit-queue:${action}`,
    {maxRequests: action === "refresh.batch" ? 3 :
      action === "refresh" ? 15 : 40, windowMs: 60_000});
  const deps: FitQueueDeps = {db, now: () => new Date(),
    authorize: async () => {
      await currentSalesEmployee(request);
    }};
  return {principal, deps};
}

export const adminListSalesFitQueue = callableWithLimits(limits, {
  name: "adminListSalesFitQueue",
  policy: salesManagers,
  input: checkedByHandler,
  handler: async (request) => {
    const {principal, deps} = await context(request, "list");
    return listFitQueue(deps, principal, request.data);
  },
});
export const adminRefreshSalesFitQueue = callableWithLimits(limits, {
  name: "adminRefreshSalesFitQueue",
  policy: salesManagers,
  input: checkedByHandler,
  handler: async (request) => {
    const {principal, deps} = await context(request, "refresh");
    return refreshFitQueue(deps, principal, request.data);
  },
});
export const adminRefreshSalesFitQueueBatch = callableWithLimits(limits, {
  name: "adminRefreshSalesFitQueueBatch",
  policy: salesManagers,
  input: checkedByHandler,
  handler: async (request) => {
    const {principal, deps} = await context(request, "refresh.batch");
    return refreshFitQueueBatch(deps, principal, request.data);
  },
});
