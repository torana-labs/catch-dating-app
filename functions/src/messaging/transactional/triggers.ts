import * as admin from "firebase-admin";
import {onSchedule} from "firebase-functions/v2/scheduler";
import {TransactionalMessageWorker} from "./worker";

/**
 * Sends every transactional message that is due: one whose wake was lost,
 * and one waiting to retry after a send the provider never received.
 */
export const retryTransactionalMessages = onSchedule(
  {schedule: "every 5 minutes", timeoutSeconds: 120, maxInstances: 1},
  async () => {
    await new TransactionalMessageWorker(admin.firestore()).processDue();
  },
);
