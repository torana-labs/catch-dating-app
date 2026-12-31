// @feature organizer-web-address
import * as logger from "firebase-functions/logger";
import type {firestore} from "firebase-admin";
import {CustomHostnameProviderError, providerStatusOf,
  type ProviderHostname} from "./cloudflareSaas";
import type {CustomDomainSetup} from "./domainConfig";
import {
  LAPSE_GRACE_MS, hasCurrentDomainOwnership, isLeaseExpired,
  type CustomDomainRecord, type DomainProbe, type ProviderEvidence,
} from "./domainPolicy";
import {
  activateCustomDomain, expireCustomDomainLease, failCustomDomain,
  lapseCustomDomain, markCustomDomainProvisioning, noteCustomDomainCheck,
  removeLapsedCustomDomain, restoreCustomDomain, verifyCustomDomain,
  type RegistryActor,
} from "./domainRegistry";

/**
 * Moves one address as far as the evidence allows: the owner's "Check now"
 * and the scheduled check run the same steps, so they can't disagree. Every
 * lookup happens first and is handed to the registry, which decides.
 */
export interface AdvanceDeps {
  db: firestore.Firestore;
  setup: CustomDomainSetup;
  probe: (hostname: string) => Promise<DomainProbe | null>;
  now: () => number;
}

export interface Advanced {
  record: CustomDomainRecord;
  probe: DomainProbe | null;
}

/** Failed checks in a row before a live address stops serving. */
export const FAILED_CHECKS_BEFORE_LAPSE = 3;

/** Hostname states Cloudflare doesn't leave by itself. */
const LOST_HOSTNAME = new Set(["moved", "deleted", "pending_deletion",
  "blocked", "pending_blocked"]);
const LOST_CERTIFICATE = /^(?:.*_timed_out|expired|deleted|inactive)$/u;

function evidenceOf(seen: ProviderHostname | null,
  observedAtMillis: number): ProviderEvidence | null {
  return seen && {providerHostnameId: seen.id,
    hostnameStatus: seen.hostnameStatus ?? "",
    sslStatus: seen.sslStatus ?? "", observedAtMillis};
}

function isLive(seen: ProviderHostname | null): boolean {
  return seen?.hostnameStatus === "active" && seen.sslStatus === "active";
}

export async function advanceCustomDomain(deps: AdvanceDeps,
  start: CustomDomainRecord, actor: RegistryActor): Promise<Advanced> {
  if (["suspended", "failed", "removed", "expired"].includes(start.status)) {
    return {record: start, probe: null};
  }
  const {db, now, setup} = deps;
  let record = start;
  const fence = () => ({hostname: record.hostname,
    generation: record.generation});
  if (isLeaseExpired(record, now())) {
    record = await expireCustomDomainLease(db, {fence: fence(), actor}, now);
    return {record, probe: null};
  }
  const probe = await deps.probe(record.hostname);
  const proven = () => hasCurrentDomainOwnership(record, probe, now());

  if (record.status === "active" || record.status === "lapsed") {
    return {probe, record: await checkLiveDomain(deps, record, probe, actor)};
  }
  if (record.status === "pendingDns") {
    record = proven() ?
      await verifyCustomDomain(db, {fence: fence(), probe, actor}, now) :
      await noteCustomDomainCheck(db, {fence: fence(), actor,
        healthy: false}, now);
    if (record.status === "pendingDns") return {record, probe};
  }
  // A held address never reaches the provider before a person approves it.
  if (record.review.state === "held" || !proven()) return {record, probe};
  try {
    let seen: ProviderHostname | null;
    if (record.status === "verified") {
      seen = await setup.provider.ensure(record.hostname);
      record = await markCustomDomainProvisioning(db, {fence: fence(),
        providerHostnameId: seen.id, actor}, now);
    } else {
      seen = record.providerHostnameId === null ? null :
        await setup.provider.read(record.providerHostnameId);
    }
    const providerStatus = seen && providerStatusOf(seen, now());
    if (!seen || LOST_HOSTNAME.has(seen.hostnameStatus ?? "") ||
        LOST_CERTIFICATE.test(seen.sslStatus ?? "")) {
      record = await failCustomDomain(db, {fence: fence(), actor,
        reason: "The provider dropped the address or its certificate",
        providerStatus}, now);
    } else if (isLive(seen)) {
      record = await activateCustomDomain(db, {fence: fence(), probe, actor,
        evidence: evidenceOf(seen, now())}, now);
    } else {
      record = await noteCustomDomainCheck(db, {fence: fence(), actor,
        healthy: false, providerStatus}, now);
    }
  } catch (error) {
    record = await providerFailure(deps, record, error, actor);
  }
  return {record, probe};
}

/** An outage changes nothing; a refusal stops until someone retries. */
async function providerFailure(deps: AdvanceDeps, record: CustomDomainRecord,
  error: unknown, actor: RegistryActor): Promise<CustomDomainRecord> {
  if (!(error instanceof CustomHostnameProviderError)) throw error;
  if (error.kind === "unavailable") {
    logger.warn("custom_domain_provider_unavailable",
      {generation: record.generation, message: error.message});
    return record;
  }
  // An error, so the "Functions errors" alert tells staff.
  logger.error("custom_domain_provider_refused",
    {generation: record.generation, message: error.message});
  return failCustomDomain(deps.db, {fence: {hostname: record.hostname,
    generation: record.generation}, actor, reason: error.message}, deps.now);
}

/**
 * A live address must keep proving itself. It stops after several failed
 * checks in a row, comes back by itself while the grace lasts, and is removed
 * after that. A provider outage is never held against it.
 */
async function checkLiveDomain(deps: AdvanceDeps, record: CustomDomainRecord,
  probe: DomainProbe | null, actor: RegistryActor):
  Promise<CustomDomainRecord> {
  const {db, now, setup} = deps;
  const fence = {hostname: record.hostname, generation: record.generation};
  let seen: ProviderHostname | null = null;
  try {
    seen = record.providerHostnameId === null ? null :
      await setup.provider.read(record.providerHostnameId);
  } catch (error) {
    if (!(error instanceof CustomHostnameProviderError)) throw error;
    logger.warn("custom_domain_provider_unavailable",
      {generation: record.generation, message: error.message});
    return record;
  }
  // Our resolver failing says nothing about the organizer's records.
  if (!probe) return record;
  const providerStatus = seen && providerStatusOf(seen, now());
  const healthy = isLive(seen) &&
    hasCurrentDomainOwnership(record, probe, now());
  if (record.status === "lapsed") {
    const graceEnded = record.lapsedAtMillis === null ||
      now() >= record.lapsedAtMillis + LAPSE_GRACE_MS;
    if (graceEnded) {
      return removeLapsedCustomDomain(db, {fence, actor}, now);
    }
    return healthy ? restoreCustomDomain(db, {fence, probe, actor,
      evidence: evidenceOf(seen, now())}, now) :
      noteCustomDomainCheck(db, {fence, actor, healthy: false,
        providerStatus}, now);
  }
  if (healthy) {
    return noteCustomDomainCheck(db, {fence, actor, healthy: true,
      providerStatus}, now);
  }
  if (record.consecutiveProbeFailures + 1 >= FAILED_CHECKS_BEFORE_LAPSE) {
    return lapseCustomDomain(db, {fence, actor,
      reason: "DNS or the certificate stopped proving the address"}, now);
  }
  // The stored status stays "active": one failed check isn't a lapse.
  return noteCustomDomainCheck(db, {fence, actor, healthy: false}, now);
}
