import * as admin from "firebase-admin";
import {onSchedule} from "firebase-functions/v2/scheduler";
import {isDailySettleRun, settleWaitingCharges} from
  "../messageCharges/chargeAcceptedSends";
import {TransactionalMessageWorker} from "./worker";

/**
 * Sends every transactional message that is due: one whose wake was lost,
 * and one waiting to retry after a send the provider never received. Once a
 * day it also prices messages whose delivery report was missed.
 */
export const retryTransactionalMessages = onSchedule(
  {schedule: "every 5 minutes", timeoutSeconds: 120, maxInstances: 1},
  async () => {
    const db = admin.firestore();
    const now = Date.now();
    const work = await Promise.allSettled([
      new TransactionalMessageWorker(db).processDue(),
      ...(isDailySettleRun(now) ? [settleWaitingCharges(db, now)] : []),
    ]);
    for (const result of work) {
      if (result.status === "rejected") throw result.reason;
    }
  },
);
