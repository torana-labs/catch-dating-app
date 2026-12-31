import * as admin from "firebase-admin";
import * as logger from "firebase-functions/logger";
import {onSchedule} from "firebase-functions/v2/scheduler";
import {
  prepaidExpiryEnabled,
  runPrepaidRenewals,
} from "../../payments/hostMemberships/renewals";
import {bridgeConfig} from "../transactional/config";
import {TransactionalMessageWorker} from "../transactional/worker";
import {renewalReminderPort} from "./renewalReminderPort";

/**
 * The daily prepaid membership renewal job (domain/payments/hostMemberships/renewals.ts).
 * It runs at the top of every UTC hour and acts only for the markets whose
 * 10:00 local hour the scheduled time falls in, so each market runs once a
 * day. It lives here because the payments context may not import
 * messaging; the job itself is payments code and takes the reminder port.
 */
export const processHostMembershipRenewals = onSchedule({
  schedule: "0 * * * *", timeZone: "UTC", timeoutSeconds: 540,
  maxInstances: 1,
}, async (event) => {
  const db = admin.firestore();
  const nowMillis = Date.now();
  const scheduled = Date.parse(event.scheduleTime);
  const worker = new TransactionalMessageWorker(db);
  const summary = await runPrepaidRenewals({db, nowMillis,
    scheduledAtMillis: Number.isFinite(scheduled) ? scheduled : nowMillis,
    expiryEnabled: prepaidExpiryEnabled(),
    remind: renewalReminderPort(db, bridgeConfig(), async (messageIds) => {
      for (const messageId of messageIds) await worker.process(messageId);
    })});
  // Counts only: no member, organizer or membership is named.
  if (summary.timeZones.length > 0) {
    logger.info("Prepaid membership renewals", summary);
  }
});
