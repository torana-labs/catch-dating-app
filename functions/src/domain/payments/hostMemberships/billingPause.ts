import {FieldPath} from "firebase-admin/firestore";
import {onSchedule} from "firebase-functions/v2/scheduler";
import {validateHostMembershipDocument} from
  "../../../platform/generated/validators/hostMembershipDocument";
import {validateHostMembershipProgramDocument} from
  "../../../platform/generated/validators/hostMembershipProgramDocument";
import {
  applyPrepaidIntent,
  applySubscriptionSnapshot,
  collections,
  readProgram,
  subscriptionIdOf,
} from "./membershipStore";
import {
  bindingOf,
  defaultHostMembershipRuntime,
  providerFor,
  type HostMembershipRuntime,
} from "./runtime";
import {eachRecord} from "../../../platform/records/eachRecord";

export const billingPauseBatchSize = 50;

/**
 * Advances one organizer's host-wide billing pause or resume by one page.
 * Pausing touches active, trialing and past-due members; resuming touches
 * only members the host paused, never those who paused themselves.
 * Prepaid members never reach the provider: pausing stops their renewal
 * reminders and pauses them when their paid period ends (past-due ones at
 * once), and resuming makes host-paused ones due with a fresh reminder.
 */
export async function advanceHostBillingPause(organizerId: string,
  runtime: HostMembershipRuntime = defaultHostMembershipRuntime,
  pageSize = billingPauseBatchSize): Promise<"done" | "more" | "idle"> {
  const db = runtime.db();
  const programRef = db.collection(collections.programs).doc(organizerId);
  const program = (await programRef.get()).data();
  if (!validateHostMembershipProgramDocument(program)) return "idle";
  const {state, cursor} = program.billingPause;
  if (state !== "pausing" && state !== "resuming") return "idle";
  const pausing = state === "pausing";
  let query = db.collection(collections.memberships)
    .where("organizerId", "==", organizerId)
    .orderBy(FieldPath.documentId()).limit(pageSize);
  if (cursor) query = query.startAfter(cursor);
  const page = await query.get();
  // Each membership's subscription stays on the account it was bought on.
  const providers = new Map<string,
    ReturnType<typeof providerFor>>();
  let processed = 0;
  for (const doc of page.docs) {
    const membership = doc.data();
    if (!validateHostMembershipDocument(membership)) continue;
    if (membership.billing === "prepaid") {
      try {
        const applied = await applyPrepaidIntent({db, membershipId: doc.id,
          intent: pausing ? "hostPause" : "hostResume",
          nowMillis: runtime.nowMillis()});
        if (applied.changed) processed++;
      } catch {
        // One membership's failure must not stall the program.
      }
      continue;
    }
    const eligible = pausing ?
      ["active", "trialing", "past_due"].includes(membership.status) :
      membership.status === "paused" &&
        membership.pause?.initiator === "host";
    if (!eligible) continue;
    try {
      const binding = bindingOf(membership.payment ?? program.payment);
      const key = `${binding.moneyFlow}:${binding.bindingId}`;
      if (!providers.has(key)) {
        providers.set(key, providerFor(runtime, organizerId, binding));
      }
      const provider = await providers.get(key)!;
      const id = subscriptionIdOf(membership);
      const snapshot = pausing ? await provider.pause(id) :
        await provider.resume(id);
      const nowMillis = runtime.nowMillis();
      await applySubscriptionSnapshot({db, snapshot,
        observedAtMillis: nowMillis, nowMillis,
        intent: pausing ? "hostPause" : "hostResume",
        catchProject: runtime.catchProject(), expectedMembershipId: doc.id,
        deliveredBy: binding});
      processed++;
    } catch {
      // One provider refusal (for example a trial not yet started) must not
      // stall the program; the member keeps their current status.
    }
  }
  const last = page.docs.at(-1)?.id ?? null;
  const done = page.size < pageSize;
  await db.runTransaction(async (tx) => {
    const current = await readProgram(db, tx, organizerId);
    if (!current || current.billingPause.state !== state ||
        current.billingPause.cursor !== cursor) return;
    tx.update(programRef, {
      "billingPause.state": done ? (pausing ? "paused" : "active") : state,
      "billingPause.cursor": done ? null : last,
      "billingPause.processedCount":
        current.billingPause.processedCount + processed,
      "revision": current.revision + 1,
      "updatedAtMillis": runtime.nowMillis(),
    });
  });
  return done ? "done" : "more";
}

export async function processHostMembershipBillingPauseOnce(
  runtime: HostMembershipRuntime = defaultHostMembershipRuntime):
  Promise<number> {
  const programs = await runtime.db().collection(collections.programs)
    .where("billingPause.state", "in", ["pausing", "resuming"]).limit(10)
    .get();
  await eachRecord("Membership billing pauses", programs.docs, (doc) =>
    advanceHostBillingPause(doc.id, runtime));
  return programs.size;
}

export const processHostMembershipBillingPause = onSchedule({
  schedule: "every 10 minutes", timeZone: "Asia/Kolkata",
  timeoutSeconds: 540, maxInstances: 1,
}, async () => {
  await processHostMembershipBillingPauseOnce();
});
