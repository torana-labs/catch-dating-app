import * as path from "node:path";
import {pathToFileURL} from "node:url";
import * as admin from "firebase-admin";
import {logger} from "firebase-functions";
import {anthropicFederationConfig, tokenSourceFor} from
  "../../services/anthropicIdentity";
import {
  AiFallbackRefusal,
  type AiFallbackRefusalReason,
  type AiFallbackReservation,
  type AiTaskLimit,
  type LedgerDeps,
  monthKeyOf,
  reserveAiRead,
  settleAiRead,
} from "./ledger";
import {
  readAiFallbackOverride,
  readyAiFallbackPolicy,
  type ReadyAiFallbackPolicy,
} from "./policy";

// One AI fallback read: the operations GuardedModelRunner (schema-checked
// output, cache, bounded budgets) over the Anthropic Messages adapter,
// authenticated by the programme assistant's Workload Identity Federation
// token (no stored key). The runner's cache is aiFallbackResults, keyed by
// the hash of task, prompt version, model, input and output schema, so a
// preview and its apply share one paid call. Its beforeUse hook reserves
// the durable allowance only when the cache misses. Every paid or failed
// call writes one aiFallbackAudit row: command, task, outcome, tokens and
// cost; never the input, the output, a uid or a name. A TTL policy on
// expiresAt removes audit rows after 400 days, which keeps a full year of
// monthly cost history.

export const AI_FALLBACK_RESULTS = "aiFallbackResults";
export const AI_FALLBACK_AUDIT = "aiFallbackAudit";
/** A reference the federation port resolves; there is no stored key. */
export const AI_FALLBACK_CREDENTIAL_REF =
  "anthropic/workload-identity-federation";
const RESULT_TTL_MS = 30 * 24 * 60 * 60 * 1000;
const AUDIT_TTL_MS = 400 * 24 * 60 * 60 * 1000;
/** Input, prompt and schema must render under the provider's 32 KiB. */
const MAX_INPUT_BYTES = 20_000;
const MAX_PROMPT_BYTES = 6_000;
const PROVIDER_MAX_BYTES = 32_768;
const TIMEOUT_MS = 60_000;

export interface AiFallbackRequest {
  uid: string;
  /** The catalog command reading, e.g. guests.import-list. */
  commandId: string;
  /** A bounded task id, e.g. guest-column-mapping. */
  task: string;
  promptVersion: string;
  prompt: string;
  /** Public data only: page text, or headers and column shapes. A guest's
   * own file goes in AiReadOptions.attachment, never here. */
  input: Record<string, unknown>;
  inputSchema: Record<string, unknown>;
  outputSchema: Record<string, unknown>;
  maxOutputTokens: number;
  /** The caller's own ceiling for one call; above it, the read refuses. */
  maxCostMicros: number;
  /** The caller's own monthly limit, under the shared one. */
  limit?: AiTaskLimit;
  /** A feature with a cap of its own spends under this prefix (ledger.ts). */
  budget?: string;
}

export type AiFallbackResult =
  | {status: "off"}
  | {status: "read"; output: unknown; cacheHit: boolean}
  | {status: "refused"; reason: AiFallbackRefusalReason};

/** What one read used, for the audit row and the admin test call. */
export interface AiReadUsage {
  inputTokens: number;
  outputTokens: number;
  costMicros: number;
}

/** A provider failure by code and HTTP status; never a body or a token. */
export interface AiReadFailure {
  code: string;
  httpStatus: number | null;
}

/** One read in detail: the shared path under runAiFallback and the test. */
export type AiReadOutcome =
  | {status: "read"; output: unknown; cacheHit: boolean; usage: AiReadUsage;
    modelId: string}
  | {status: "refused"; reason: AiFallbackRefusalReason; usage: AiReadUsage;
    failure: AiReadFailure | null};

/** One photo or PDF to read. Never cached, stored or logged. */
export interface AiReadAttachment {
  mediaType: string;
  base64: string;
}

/** The policy fields one read needs. */
export interface AiReadPolicy {
  modelId: string;
  monthlyCapMicros: number;
  perUidDailyReads: number;
}

export interface AiReadOptions {
  /** False for the admin test call: every test is a real, paid call. */
  useCache: boolean;
  /** Marks the audit row as an operator test, not a visitor read. */
  test?: boolean;
  /** Needs useCache false: the cache key does not cover the file. */
  attachment?: AiReadAttachment;
}

interface ModelModules {
  GuardedModelRunner: new (options: Record<string, unknown>) => {
    run: (request: Record<string, unknown>) => Promise<{output: unknown;
      provenance: {cacheHit: boolean; metadata?: {tokens?: Tokens}}}>;
  };
  BudgetLedger: new (options: {limits: Record<string, number>}) => unknown;
  attachmentInputTokens: (mediaType: string) => number | null;
  createAnthropicProvider: (options: Record<string, unknown>) =>
    {run: (request: Record<string, unknown>) => Promise<unknown>};
  attemptCostMicros: (attempt: Record<string, unknown>) => number;
  stepCeilingMicros: (step: Record<string, unknown>) => number;
}

interface Tokens {
  ordinaryInput: number;
  cacheRead: number | null;
  cacheWrite: number | null;
  outputTotal: number;
}

export interface AiFallbackDeps extends LedgerDeps {
  policy: () => Promise<ReadyAiFallbackPolicy | null>;
  modules: () => Promise<ModelModules>;
  /** A short-lived federation access token. */
  accessToken: () => Promise<string>;
  transport: typeof fetch;
}

/** Loads the operations runtime the Functions build copies into lib. */
export async function packagedModelModules(): Promise<ModelModules> {
  const load = (relative: string) => import(pathToFileURL(path.resolve(
    __dirname, "../../../operations/src", relative)).href);
  const [runner, budget, anthropic, prices] = await Promise.all([
    load("platform/model/guarded-model-runner.mjs"),
    load("platform/budget.mjs"),
    load("platform/model/anthropic-provider.mjs"),
    load("platform/model/price-book.mjs"),
  ]);
  return {GuardedModelRunner: runner.GuardedModelRunner,
    BudgetLedger: budget.BudgetLedger,
    attachmentInputTokens: (mediaType) =>
      anthropic.ANTHROPIC_ATTACHMENTS[mediaType]?.inputTokens ?? null,
    createAnthropicProvider: anthropic.createAnthropicProvider,
    attemptCostMicros: prices.attemptCostMicros,
    stepCeilingMicros: prices.stepCeilingMicros};
}

/** The deployed dependencies: off unless policy and federation are set. */
export function defaultAiFallbackDeps(
  db: FirebaseFirestore.Firestore = admin.firestore()): AiFallbackDeps {
  return {
    db,
    now: () => new Date(),
    serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
    timestampFromMillis: (millis) =>
      admin.firestore.Timestamp.fromMillis(millis),
    policy: async () => {
      const ready = readyAiFallbackPolicy(undefined,
        await readAiFallbackOverride(db));
      if (ready && !anthropicFederationConfig()) {
        // An environment without Anthropic access (the emulators, say) has
        // the feature off: people get the ordinary "couldn't read" answer.
        logger.warn("AI fallback is on but has no Anthropic access here.");
        return null;
      }
      return ready;
    },
    modules: packagedModelModules,
    accessToken: async () => {
      const config = anthropicFederationConfig();
      if (!config) throw new Error("ai_fallback_policy_not_ready");
      return tokenSourceFor(config).accessToken();
    },
    transport: (...args) => fetch(...args),
  };
}

/** The runner's cache port over aiFallbackResults. */
function resultCache(deps: AiFallbackDeps, task: string) {
  const results = deps.db.collection(AI_FALLBACK_RESULTS);
  return {
    get: async (key: string) => {
      const snap = await results.doc(key).get();
      const json = snap.data()?.recordJson;
      return typeof json === "string" ? JSON.parse(json) : null;
    },
    put: async (key: string, record: unknown) => {
      const now = deps.now().getTime();
      await results.doc(key).set({schemaVersion: 1, cacheKey: key, task,
        recordJson: JSON.stringify(record), createdAt: deps.serverTimestamp(),
        // A TTL policy on expiresAt removes cached reads after 30 days.
        expiresAt: deps.timestampFromMillis(now + RESULT_TTL_MS)});
    },
  };
}

async function audit(deps: AiFallbackDeps, request: AiFallbackRequest,
  outcome: "paid" | "failed" | "refused", usage: AiReadUsage,
  options: AiReadOptions): Promise<void> {
  try {
    await deps.db.collection(AI_FALLBACK_AUDIT).add({schemaVersion: 1,
      commandId: request.commandId, task: request.task, outcome,
      inputTokens: usage.inputTokens, outputTokens: usage.outputTokens,
      costMicros: usage.costMicros, monthKey: monthKeyOf(deps.now()),
      ...(options.test ? {test: true} : {}),
      createdAt: deps.serverTimestamp(),
      expiresAt: deps.timestampFromMillis(
        deps.now().getTime() + AUDIT_TTL_MS)});
  } catch (error) {
    logger.warn("AI fallback audit row was not written.",
      {task: request.task,
        error: error instanceof Error ? error.name : "error"});
  }
}

const NOTHING: AiReadUsage = {inputTokens: 0, outputTokens: 0, costMicros: 0};

/**
 * Reads one input with the model when the policy is on. Never throws for a
 * provider or budget failure: the command shows its own fallback instead.
 * Throws only when the policy is half switched on (not ready).
 * @return {Promise<AiFallbackResult>} Off, the read output, or a refusal.
 */
export async function runAiFallback(request: AiFallbackRequest,
  deps: AiFallbackDeps = defaultAiFallbackDeps()): Promise<AiFallbackResult> {
  const policy = await deps.policy();
  if (!policy) return {status: "off"};
  const outcome = await executeAiRead(request, deps, policy, {useCache: true});
  return outcome.status === "read" ?
    {status: "read", output: outcome.output, cacheHit: outcome.cacheHit} :
    {status: "refused", reason: outcome.reason};
}

/** A cache port that never hits and keeps nothing (the admin test call). */
const NO_CACHE = {get: async () => null, put: async () => undefined};

/**
 * One read under [policy]: the per-call ceiling, the durable reservation,
 * the model call, the settle and the audit row. runAiFallback calls it once
 * the visitor policy is on; the admin test call calls it with its own
 * bounds and no cache. Never throws for a provider or budget failure.
 * @return {Promise<AiReadOutcome>} The output, or a refusal, with usage.
 */
export async function executeAiRead(request: AiFallbackRequest,
  deps: AiFallbackDeps, policy: AiReadPolicy, options: AiReadOptions):
  Promise<AiReadOutcome> {
  const modules = await deps.modules();
  const {attachment} = options;
  const attachmentTokens = attachment ?
    modules.attachmentInputTokens(attachment.mediaType) : 0;
  if (attachmentTokens === null || attachment && options.useCache) {
    return {status: "refused", reason: "ai_unreadable", usage: NOTHING,
      failure: null};
  }
  const inputBytes = Buffer.byteLength(JSON.stringify(request.input));
  if (inputBytes > MAX_INPUT_BYTES ||
      Buffer.byteLength(request.prompt) > MAX_PROMPT_BYTES) {
    return {status: "refused", reason: "ai_unreadable", usage: NOTHING,
      failure: null};
  }
  // Bytes bound tokens from above, so the reservation can only over-count.
  const estimatedInputTokens = inputBytes + Buffer.byteLength(request.prompt) +
    Buffer.byteLength(JSON.stringify(request.outputSchema)) + 256 +
    attachmentTokens;
  const worstMicros = modules.stepCeilingMicros({modelId: policy.modelId,
    inputTokens: estimatedInputTokens,
    maxOutputTokens: request.maxOutputTokens, maxWebSearches: 0});
  if (worstMicros > request.maxCostMicros) {
    logger.warn("AI fallback read is above its per-call ceiling.",
      {task: request.task, worstMicros});
    return {status: "refused", reason: "ai_unreadable", usage: NOTHING,
      failure: null};
  }
  const provider = modules.createAnthropicProvider({enabled: true,
    authScheme: "oauth_bearer", modelId: policy.modelId,
    promptVersion: request.promptVersion, prompt: request.prompt,
    inputSchema: request.inputSchema,
    serverSecretRef: AI_FALLBACK_CREDENTIAL_REF,
    resolveSecret: () => deps.accessToken(), transport: deps.transport,
    timeoutMs: TIMEOUT_MS, maxAttempts: 1, maxNetworkRequests: 1,
    maxInputBytes: PROVIDER_MAX_BYTES,
    maxOutputTokens: request.maxOutputTokens, maxCostMicros: worstMicros,
    ...(attachment ? {attachment} : {})});
  const held: {reservation: AiFallbackReservation | null} =
    {reservation: null};
  const runner = new modules.GuardedModelRunner({enabled: true, provider,
    providerId: "anthropic", modelId: policy.modelId,
    cache: options.useCache ? resultCache(deps, request.task) : NO_CACHE,
    budget: new modules.BudgetLedger({limits: {modelCalls: 1,
      networkRequests: 1, modelInputTokens: estimatedInputTokens,
      modelOutputTokens: request.maxOutputTokens,
      modelCostMicros: worstMicros}}),
    maxInputBytes: PROVIDER_MAX_BYTES,
    beforeUse: async ({cacheHit}: {cacheHit: boolean}) => {
      if (cacheHit) return;
      held.reservation = await reserveAiRead(deps, {uid: request.uid,
        worstMicros,
        monthlyCapMicros: policy.monthlyCapMicros,
        perUidDailyReads: policy.perUidDailyReads,
        budget: request.budget,
        ...(request.limit ? {limit: request.limit} : {})});
    }});
  try {
    const {output, provenance} = await runner.run({task: request.task,
      promptVersion: request.promptVersion, input: request.input,
      outputSchema: request.outputSchema, estimatedInputTokens,
      maxOutputTokens: request.maxOutputTokens, maxCostMicros: worstMicros,
      maxNetworkRequests: 1});
    const reservation = held.reservation;
    if (provenance.cacheHit || !reservation) {
      return {status: "read", output, cacheHit: true, usage: NOTHING,
        modelId: policy.modelId};
    }
    const tokens = provenance.metadata?.tokens;
    const costMicros = tokens ? modules.attemptCostMicros({
      model: policy.modelId, inputTokens: tokens.ordinaryInput,
      outputTokens: tokens.outputTotal,
      cacheReadTokens: tokens.cacheRead ?? 0,
      cacheWriteTokens: tokens.cacheWrite ?? 0}) : worstMicros;
    await settleAiRead(deps, reservation, {actualMicros: costMicros,
      paid: true});
    const usage: AiReadUsage = {costMicros,
      inputTokens: tokens ? tokens.ordinaryInput + (tokens.cacheRead ?? 0) +
        (tokens.cacheWrite ?? 0) : 0,
      outputTokens: tokens?.outputTotal ?? 0};
    await audit(deps, request, "paid", usage, options);
    return {status: "read", output, cacheHit: false, usage,
      modelId: policy.modelId};
  } catch (error) {
    if (error instanceof AiFallbackRefusal) {
      await audit(deps, request, "refused", NOTHING, options);
      return {status: "refused", reason: error.reason, usage: NOTHING,
        failure: null};
    }
    const reservation = held.reservation;
    let charged = 0;
    if (reservation) {
      // Nothing reached the provider, or it rejected the call unbilled:
      // give the money back. Anything else may have been billed: keep it.
      const outcome = (error as {details?: {outcome?: unknown}})
        ?.details?.outcome;
      charged = outcome === "not_submitted" || outcome === "rejected" ?
        0 : reservation.worstMicros;
      await settleAiRead(deps, reservation,
        {actualMicros: charged, paid: false})
        .catch(() => undefined);
    }
    const code = (error as {code?: unknown})?.code;
    const status = (error as {details?: {status?: unknown}})?.details?.status;
    const failure: AiReadFailure = {
      code: typeof code === "string" ? code : "error",
      httpStatus: typeof status === "number" ? status : null};
    logger.warn("AI fallback read did not produce a usable draft.",
      {task: request.task, code: failure.code});
    const usage: AiReadUsage = {...NOTHING, costMicros: charged};
    await audit(deps, request, "failed", usage, options);
    return {status: "refused", reason: "ai_unreadable", usage, failure};
  }
}
