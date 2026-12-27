import type {Firestore} from "firebase-admin/firestore";
import {
  readMembership,
  readProgram,
  recordRenewalReminded,
} from "../../payments/hostMemberships/membershipStore";
import {
  renewalReminderDue,
  renewalReminderSubject,
  type RenewalReminderPort,
} from "../../payments/hostMemberships/renewals";
import {lanesFor, type BridgeConfig} from "../transactional/config";
import {
  prepareTransactionalMessages,
  transactionalMessageIds,
} from "../transactional/enqueue";
import {messages, type Context} from "../transactional/model";
import {
  hostPausedOf,
  renewalReminderMessageType as messageType,
} from "./renewalReminderMessage";

/**
 * The renewal job's reminder port. While every lane is switched off it
 * enqueues nothing (held). Otherwise it rechecks the membership in one
 * transaction, enqueues each lane once on the messaging bridge and records
 * prepaid.remindedPeriodEndMillis, then hands the new messages to deliver.
 * The reminder's time is when it fell due, so a repeat run builds the same
 * messages and enqueues nothing new.
 * @param {Firestore} db Firestore.
 * @param {BridgeConfig} config Lane switches.
 * @param {Function} deliver Sends enqueued messages now; the sweep retries.
 * @return {RenewalReminderPort} The port.
 */
export function renewalReminderPort(db: Firestore, config: BridgeConfig,
  deliver: (messageIds: string[]) => Promise<void> = async () => undefined):
  RenewalReminderPort {
  return async (reminder, nowMillis) => {
    const lanes = lanesFor(config, messageType);
    if (lanes.length === 0) return "held";
    const queued = await db.runTransaction(async (tx) => {
      const membership = await readMembership(db, tx, reminder.membershipId);
      if (!membership) return null;
      const program = await readProgram(db, tx, membership.organizerId);
      const due = renewalReminderDue(membership, {
        hostPaused: hostPausedOf(program), nowMillis});
      if (!due || due.kind !== reminder.kind ||
          due.periodEndMillis !== reminder.periodEndMillis) return null;
      const context: Context = {mode: "live", messageType,
        subjectId: renewalReminderSubject(reminder), uid: membership.uid};
      const ids = transactionalMessageIds(context, lanes,
        due.createdAtMillis);
      const existing = await Promise.all(ids.map((id) =>
        tx.get(db.collection(messages).doc(id))));
      if (existing.every((snap) => snap.exists)) return null;
      const prepared = await prepareTransactionalMessages(db, tx, {context,
        lanes, createdAt: due.createdAtMillis, now: nowMillis});
      prepared.commit();
      recordRenewalReminded(db, tx, {membershipId: reminder.membershipId,
        membership, periodEndMillis: due.periodEndMillis});
      return ids.filter((_, index) => !existing[index].exists);
    });
    if (!queued) return "skipped";
    try {
      await deliver(queued);
    } catch {
      // Enqueued is enough: the transactional sweep sends what is due.
    }
    return "queued";
  };
}
