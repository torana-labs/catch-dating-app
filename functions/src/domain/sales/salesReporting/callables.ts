
import * as admin from "firebase-admin";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {currentSalesEmployee} from "../callables";
import {getSalesFunnel} from "./service";
import {salesManagers} from "../../../platform/callables/policies";
import {callableWithLimits, checkedByHandler} from
  "../../../platform/callables/callable";

export const adminGetSalesFunnelReport = callableWithLimits(
  {concurrency: 5, maxInstances: 3,
    memory: "256MiB", timeoutSeconds: 60},
  {
    name: "adminGetSalesFunnelReport",
    policy: salesManagers,
    input: checkedByHandler,
    handler: async (request) => {
      const principal = await currentSalesEmployee(request);
      const db = admin.firestore();
      await checkRateLimit(db, principal.uid, "adminGetSalesFunnelReport",
        {maxRequests: 4, windowMs: 60000});
      return getSalesFunnel({db, now: () => new Date(), authorize: async () => {
        await currentSalesEmployee(request);
      }}, principal, request.data);
    },
  },
);
