// @feature organizer-web-address
import * as admin from "firebase-admin";
import * as logger from "firebase-functions/logger";
import {onSchedule} from "firebase-functions/v2/scheduler";
import {advanceCustomDomain, type AdvanceDeps} from "./advanceDomain";
import {customDomainSetup} from "./domainConfig";
import {
  BLOCKING_STATUSES, isTerminalStatus, parseCustomDomain,
  type CustomDomainRecord,
} from "./domainPolicy";
import {clearProviderHostname, probeCustomDomain, removeCustomDomain,
  type RegistryActor} from "./domainRegistry";
import {mayHaveOwnAddress} from "./ownerDomainContract";
import {readRecordIfAny} from
  "../../../platform/records/checkedReads";
import {validateOrganizerDocument} from
  "../../../platform/generated/validators/organizerDocument";


/** A live address is checked this often; one still waiting, every run. */
const LIVE_CHECK_MS = 55 * 60 * 1000;
/** Far above the 100 addresses the plan includes. */
const READ_LIMIT = 500;
const RUN_BUDGET_MS = 4 * 60 * 1000;
const reconciler: RegistryActor = {kind: "reconciler", uid: null};
const lifecycle: RegistryActor = {kind: "lifecycle", uid: null};

export interface ReconcileSummary {
  checked: number;
  removed: number;
  cleaned: number;
  failed: number;
}

function due(record: CustomDomainRecord, nowMillis: number): boolean {
  if (record.status === "failed") return false;
  return record.status !== "active" || record.lastCheckedAtMillis === null ||
    nowMillis - record.lastCheckedAtMillis >= LIVE_CHECK_MS;
}

/**
 * One pass over every address of an organizer page: moves waiting ones on,
 * rechecks live ones, removes those whose organizer is gone, and deletes the
 * provider's entries of ended ones. One bad address never stops the rest.
 */
export async function reconcileCustomDomainsOnce(
  deps: AdvanceDeps): Promise<ReconcileSummary> {
  const {db, now, setup} = deps;
  const summary = {checked: 0, removed: 0, cleaned: 0, failed: 0};
  const deadline = now() + RUN_BUDGET_MS;
  const domains = db.collection("customDomains");
  const attempt = async (step: () => Promise<void>) => {
    if (now() >= deadline) return;
    try {
      await step();
    } catch (error) {
      summary.failed++;
      logger.error("custom_domain_check_failed",
        {message: error instanceof Error ? error.message : "unknown"});
    }
  };
  const live = (await domains.where("status", "in", [...BLOCKING_STATUSES])
    .limit(READ_LIMIT).get()).docs
    .flatMap((doc) => parseCustomDomain(doc.data()) ?? [])
    .filter((record) => record.target.kind === "organizerPage")
    .sort((a, b) => (a.lastCheckedAtMillis ?? 0) -
      (b.lastCheckedAtMillis ?? 0));
  for (const record of live) {
    // Staff decide what happens to a suspended address, and nothing else.
    if (record.status === "suspended") continue;
    await attempt(async () => {
      const organizer = await db.collection("organizers")
        .doc(record.target.organizerId).get();
      const data = readRecordIfAny(organizer,
        validateOrganizerDocument);
      if (!data || !mayHaveOwnAddress(data)) {
        await removeCustomDomain(db, {fence: record, actor: lifecycle,
          reason: "The organizer is gone, archived or unclaimed"}, now);
        summary.removed++;
      } else if (due(record, now())) {
        await advanceCustomDomain(deps, record, reconciler);
        summary.checked++;
      }
    });
  }
  // Read after the pass, so an address it ended is cleaned up at once.
  const atProvider = (await domains.where("providerHostnameId", ">", "")
    .limit(READ_LIMIT).get()).docs
    .flatMap((doc) => parseCustomDomain(doc.data()) ?? [])
    .filter((record) => record.provider === "cloudflareSaas" &&
      isTerminalStatus(record.status));
  for (const record of atProvider) {
    await attempt(async () => {
      await setup.provider.remove(record.providerHostnameId!);
      await clearProviderHostname(db, {fence: record, actor: reconciler}, now);
      summary.cleaned++;
    });
  }
  return summary;
}

export const reconcileCustomDomains = onSchedule({
  schedule: "every 15 minutes", region: "asia-south1", maxInstances: 1,
  timeoutSeconds: 300, memory: "256MiB",
}, async () => {
  const setup = customDomainSetup();
  if (!setup) return;
  const summary = await reconcileCustomDomainsOnce({db: admin.firestore(),
    setup, probe: probeCustomDomain, now: Date.now});
  logger.info("Custom domains checked.", {...summary});
});
