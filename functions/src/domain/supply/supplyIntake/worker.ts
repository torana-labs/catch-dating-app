/* eslint-disable max-len */
import type {Firestore} from "firebase-admin/firestore";
import {logger} from "firebase-functions";
import type {InstagramDiscoveryConfig} from "./instagramDiscovery";
import {
  blockedIntakePatch,
  ListingSuppressedError,
  openSuppressionScreen,
  plainReader,
  type SuppressionScreen,
} from "../../../platform/listingSuppressions/registry";
import {importShadowProjection, type ProjectionImportWriter} from "../../../platform/operations/projectionImporter";
import {linkSearchFor, serpApiKeyVersion, type LinkSearchPort} from "./linkSearch";
import {loadOrganizerInventory, type OrganizerInventory} from "./organizerInventory";
import {
  packagedIntake,
  runSupplyIntake,
  type AcquisitionPolicy,
  type IntakeCaptureReceipt,
  type IntakeDuplicateCheck,
  type IntakePageSnapshot,
  type IntakePageSource,
  type SupplyIntakeRequest,
} from "./runtime";
import {readRecord, readRecordIfAny, readUncheckedRecord} from
  "../../../platform/records/checkedReads";
import {validateSupplyIntakeUsageDocument} from
  "../../../platform/generated/validators/supplyIntakeUsageDocument";
import type {SupplyIntakeRequestsDocument} from
  "../../../platform/generated/supplyIntakeRequestsDocument";

export const supplyIntakeCollections = {
  requests: "supplyIntakeRequests",
  usage: "supplyIntakeUsage",
  decisions: "organizerPolicyGapReviewDecisions",
} as const;

export const SUPPLY_INTAKE_LEASE_MS = 9 * 60_000;
export const SUPPLY_INTAKE_MAX_ATTEMPTS = 3;

export interface SupplyIntakeWorkerDeps {
  db: Firestore;
  now: () => Date;
  /** Writes one page snapshot to the server-only artifact store; returns its path. */
  putSnapshot: (requestId: string, snapshot: IntakePageSnapshot) => Promise<string>;
  projectionWriter: ProjectionImportWriter;
  /** Network transport for live page fetches; only tests replace it. */
  transport?: unknown;
  /** The handle search for one run, or null when it is off; defaults to SerpApi under the policy. */
  linkSearch?: (policy: AcquisitionPolicy) => Promise<LinkSearchPort | null>;
  /** Catch's Instagram account and token for Business Discovery, or null while it is off. */
  instagramDiscovery?: () => Promise<InstagramDiscoveryConfig | null>;
  /** Network transport for Business Discovery calls; only tests replace it. */
  discoveryTransport?: unknown;
}

export type SupplyIntakeOutcome = "completed" | "failed" | "retry" | "busy" | "skipped";

/**
 * Runs one intake request. A lease keeps concurrent triggers from running it
 * twice; the month's fetch allowance is reserved in a transaction before any
 * request leaves the process and settled afterwards; the projection import is
 * idempotent. A failure releases the lease for a retry, and the third failed
 * attempt (or a contract error) is terminal and recorded.
 */
export async function processSupplyIntakeRequest(deps: SupplyIntakeWorkerDeps, requestId: string): Promise<SupplyIntakeOutcome> {
  const ref = deps.db.collection(supplyIntakeCollections.requests).doc(requestId);
  const claim = await deps.db.runTransaction(async (tx) => {
    const snapshot = await tx.get(ref);
    // The run below checks the request and records a bad one as failed, so
    // it stops being picked up; refusing here would retry it for ever.
    const stored = readUncheckedRecord<SupplyIntakeRequestsDocument>(snapshot);
    if (!stored) return {outcome: "skipped" as const};
    const now = deps.now();
    if (stored.status === "completed" || stored.status === "failed") return {outcome: "skipped" as const};
    if (stored.status === "running" && stored.leaseUntil && Date.parse(stored.leaseUntil) > now.getTime()) {
      return {outcome: "busy" as const};
    }
    // A damaged count is treated as the last try, so the request can end.
    const attempts = Number.isInteger(stored.attempts ?? 0) ?
      (stored.attempts ?? 0) + 1 : SUPPLY_INTAKE_MAX_ATTEMPTS;
    tx.update(ref, {status: "running", attempts, leaseUntil: new Date(now.getTime() + SUPPLY_INTAKE_LEASE_MS).toISOString(),
      updatedAt: now.toISOString()});
    return {outcome: "claimed" as const,
      // The contract checks the seed's fields; its generated type leaves them out.
      request: stored.request as unknown as SupplyIntakeRequest, attempts};
  });
  if (claim.outcome !== "claimed") return claim.outcome;
  const {request, attempts} = claim;
  try {
    const runtime = await packagedIntake();
    const policy = await runtime.loadSupplyAcquisitionPolicy();
    // Read before any page fetch is reserved, so a failed read costs no budget.
    const inventory = await loadOrganizerInventory(deps.db, request, runtime.organizerReferenceFromDocument);
    const linkSearch = await (deps.linkSearch ?? ((current) => defaultLinkSearch(deps, current)))(policy);
    // Checked when it was queued, and again now: a case may have opened since.
    const screen = await openSuppressionScreen(plainReader, deps.db);
    const listed = screen.match({names: request.seed.name, urls: request.seed.urls,
      notes: [request.seed.name, request.seed.notes], organizerIds: request.target?.organizerId});
    if (listed) throw new ListingSuppressedError(listed);
    const {source, settle} = await pageSourceFor(deps, policy, pageAllowanceFor(request), screen);
    const discovery = await instagramDiscovery(deps);
    // Instagram profiles go to Business Discovery; every other URL to the
    // page source.
    const pageSource = discovery ? screenedPageSource(new runtime.InstagramDiscoveryPageSource({inner: source, policy,
      ...discovery, clock: deps.now, ...(deps.discoveryTransport ? {transport: deps.discoveryTransport} : {})}), screen,
    unreadPages(runtime, policy, deps.now)) : source;
    let result;
    try {
      result = await runSupplyIntake({request, pageSource, now: deps.now,
        existingOrganizers: inventory?.organizers ?? null, linkSearch, screen});
    } finally {
      await settle();
    }
    const snapshotRefs = [...new Set(await Promise.all(result.snapshots.map((snapshot) =>
      deps.putSnapshot(request.requestId, snapshot))))].sort();
    const imported = await importShadowProjection({input: result.projection, apply: true, writer: deps.projectionWriter});
    await deps.db.runTransaction(async (tx) => {
      tx.update(ref, {
        status: "completed",
        leaseUntil: null,
        result: {
          runId: result.runId,
          listingId: result.listing.listingId,
          listingWorkItemId: result.listingWorkItemId,
          eventWorkItemIds: result.eventWorkItemIds,
          listingContentHash: result.listing.contentHash,
          gaps: result.listing.gaps,
          researchNeeded: result.listing.researchNeeded,
          eventCount: result.listing.events.length,
          stoppedReason: result.stoppedReason,
          artifactHash: imported.artifactHash,
          snapshotRefs,
          captureReceipts: result.receipts.map(receiptRecord),
          duplicateCheck: duplicateCheckRecord(result.listing.duplicateCheck, inventory),
        },
        failure: null,
        updatedAt: deps.now().toISOString(),
      });
    });
    return "completed";
  } catch (error) {
    const terminal = attempts >= SUPPLY_INTAKE_MAX_ATTEMPTS || CONTRACT_ERRORS.has(errorCode(error));
    const suppressed = error instanceof ListingSuppressedError ? error.match : null;
    await deps.db.runTransaction(async (tx) => {
      // The case counts every refusal, so it is read again beside the write.
      const current = suppressed ? await tx.get(suppressed.ref) : null;
      const refused = suppressed && current?.exists ? {...suppressed, data: current.data() ?? {}} : null;
      tx.update(ref, {
        status: terminal ? "failed" : "queued",
        leaseUntil: null,
        failure: {code: errorCode(error), message: boundedMessage(error), at: deps.now().toISOString(), attempts},
        updatedAt: deps.now().toISOString(),
      });
      if (refused) tx.update(refused.ref, blockedIntakePatch(refused, deps.now()));
    });
    return terminal ? "failed" : "retry";
  }
}

const CONTRACT_ERRORS = new Set(["INVALID_INTAKE_REQUEST", "INVALID_ACQUISITION_POLICY",
  "ACQUISITION_POLICY_DECISION_REQUIRED", "LISTING_SUPPRESSED"]);

/** Which monthly page allowance a request reads from. */
export type PageAllowance = "shared" | "web_instant_draft";

/**
 * A try-it import (a website visitor reading their own page) reads from the
 * website tools' own monthly allowance, so visitors never starve staff
 * nominations; every other front door shares the main one. The allowance
 * kept the name of the retired instant-draft tool it was made for (owner
 * decisions, 16 and 18 Nov 2026; command catalog linkAllowance).
 */
export function pageAllowanceFor(request: {origin?: {kind?: unknown} | null}): PageAllowance {
  return request.origin?.kind === "try_it_import" ? "web_instant_draft" : "shared";
}

/** The usage document that counts one allowance's month: {monthKey}, or instant-draft-pages-{monthKey}. */
export function pageUsageDocId(monthKey: string, allowance: PageAllowance): string {
  return allowance === "web_instant_draft" ? `instant-draft-pages-${monthKey}` : monthKey;
}

/**
 * Live fetching only when policy enables it; its cited decision must exist and
 * be accepted or the request fails closed. Otherwise a source that captures
 * nothing, so the listing still forms from the nomination and records every
 * seed as a gap for research. Claim verification reads Luma pages through the
 * same gate and the shared monthly allowance. No link on the do-not-list is
 * ever requested, wherever it was found.
 */
export async function pageSourceFor(deps: Pick<SupplyIntakeWorkerDeps, "db" | "now" | "transport">,
  policy: AcquisitionPolicy, allowance: PageAllowance = "shared", opened: SuppressionScreen | null = null):
  Promise<{source: IntakePageSource; settle: () => Promise<void>}> {
  const runtime = await packagedIntake();
  if (!policy.pageFetch.enabled) {
    return {source: new runtime.StaticPageSource({pages: {}, policy, clock: deps.now}), settle: async () => {}};
  }
  const screen = opened ?? await openSuppressionScreen(plainReader, deps.db);
  const decision = await deps.db.collection(supplyIntakeCollections.decisions).doc(String(policy.pageFetch.decisionId)).get();
  const monthKey = deps.now().toISOString().slice(0, 7);
  const usageRef = deps.db.collection(supplyIntakeCollections.usage).doc(pageUsageDocId(monthKey, allowance));
  const cap = policy.pageFetch.maxRequestsPerIntake;
  const monthlyCap = allowance === "web_instant_draft" ? policy.pageFetch.maxInstantDraftRequestsPerMonth :
    policy.pageFetch.maxRequestsPerMonth;
  // Constructing the port validates the decision before anything is reserved.
  const draft = runtime.pageFetchBudgetLedgers({policy, monthKey, allowance});
  new runtime.GuardedPageFetchPort({policy, policyDecision: decision.data() ?? null, budgets: draft, clock: deps.now});
  const {used, reserved} = await deps.db.runTransaction(async (tx) => {
    const usage = await tx.get(usageRef);
    const used = usage.exists ? Number(readRecord(usage,
      validateSupplyIntakeUsageDocument).networkRequests ?? 0) : 0;
    const reserved = Math.max(0, Math.min(cap, monthlyCap - used));
    tx.set(usageRef, {schemaVersion: 1, monthKey, networkRequests: used + reserved, updatedAt: deps.now().toISOString()});
    return {used, reserved};
  });
  // The intake ledger starts pre-consumed so its remaining allowance is the
  // reservation; the transaction above, not this process, enforces the month.
  const budgets = runtime.pageFetchBudgetLedgers({policy, monthKey, intakeConsumed: cap - reserved, monthlyConsumed: used,
    allowance});
  const port = new runtime.GuardedPageFetchPort({policy, policyDecision: decision.data(), budgets, clock: deps.now,
    ...(deps.transport ? {transport: deps.transport} : {})});
  return {
    source: screenedPageSource(port, screen, unreadPages(runtime, policy, deps.now)),
    settle: async () => {
      const consumed = budgets.intake.snapshot().consumed.networkRequests - (cap - reserved);
      const unused = reserved - consumed;
      if (unused <= 0) return;
      await deps.db.runTransaction(async (tx) => {
        const usage = await tx.get(usageRef);
        const current = Number(readRecordIfAny(usage,
          validateSupplyIntakeUsageDocument)?.networkRequests ?? 0);
        tx.set(usageRef, {schemaVersion: 1, monthKey, networkRequests: Math.max(0, current - unused),
          updatedAt: deps.now().toISOString()});
      });
    },
  };
}

/** A source that reads nothing; its receipt says the page was not captured. */
function unreadPages(runtime: Awaited<ReturnType<typeof packagedIntake>>, policy: AcquisitionPolicy,
  clock: () => Date): IntakePageSource {
  return new runtime.StaticPageSource({pages: {}, policy, clock});
}

/**
 * Leaves out every page the do-not-list names: a listed link is not
 * requested, and a page that turned out to be a listed one after a redirect
 * is dropped unread.
 */
export function screenedPageSource(inner: IntakePageSource, screen: SuppressionScreen,
  unread: IntakePageSource): IntakePageSource {
  return {capture: async (input) => {
    if (screen.match({urls: [input.url]})) return unread.capture(input);
    const captured = await inner.capture(input);
    const landed = captured.receipt.finalUrl;
    if (!landed || landed === input.url || !screen.match({urls: [landed]})) return captured;
    // The request was made, so its receipt keeps the count but not the page.
    return {snapshot: null, receipt: {...captured.receipt, finalUrl: null, outcome: "not_captured",
      snapshotHash: null, snapshotBytes: 0}};
  }};
}

/** SerpApi, when the policy, the owner's decision and this environment's pinned key all allow it. */
async function defaultLinkSearch(deps: SupplyIntakeWorkerDeps, policy: AcquisitionPolicy): Promise<LinkSearchPort | null> {
  const runtime = await packagedIntake();
  return linkSearchFor({db: deps.db, now: deps.now, usageCollection: supplyIntakeCollections.usage,
    decisionsCollection: supplyIntakeCollections.decisions, keyVersion: serpApiKeyVersion.value(),
    isAccepted: (decision) => {
      try {
        runtime.assertAcceptedAcquisitionDecision(decision, {decisionId: String(policy.webSearch.decisionId),
          gapId: "batch_web_search_policy"});
        return true;
      } catch {
        return false;
      }
    }}, policy.webSearch);
}

/**
 * Discovery settings when this environment has them. An unreadable token
 * leaves Instagram profiles unread, as before, rather than failing the
 * request.
 */
async function instagramDiscovery(deps: SupplyIntakeWorkerDeps): Promise<InstagramDiscoveryConfig | null> {
  try {
    return await deps.instagramDiscovery?.() ?? null;
  } catch (error) {
    logger.warn("Instagram discovery unavailable.", {code: errorCode(error)});
    return null;
  }
}

/**
 * The listing's duplicate check as the reviewer reads it, with the scope of
 * the inventory it was compared with. It is a copy of what the listing's
 * contentHash already covers, so approving that hash approves this check.
 */
function duplicateCheckRecord(check: IntakeDuplicateCheck | undefined, inventory: OrganizerInventory | null) {
  if (!check || !inventory) return null;
  return {
    policyId: check.policyId,
    authority: check.authority,
    verdict: check.verdict,
    reasons: [...check.reasons],
    organizersCompared: check.organizersCompared,
    inventoryHash: check.inventoryHash,
    inventory: {citySlug: inventory.citySlug, limit: inventory.limit, truncated: inventory.truncated},
    candidates: check.candidates.map((candidate) => ({...candidate, signals: [...candidate.signals],
      conflicts: [...candidate.conflicts], rationale: candidate.rationale.slice(0, 2_000)})),
  };
}

function receiptRecord(receipt: IntakeCaptureReceipt) {
  return {...receipt};
}

function errorCode(error: unknown): string {
  const code = (error as {code?: unknown})?.code;
  return typeof code === "string" && /^[A-Za-z0-9_.-]{1,80}$/u.test(code) ? code : "INTAKE_RUN_FAILED";
}

function boundedMessage(error: unknown): string {
  return (error instanceof Error ? error.message : String(error)).slice(0, 500);
}
