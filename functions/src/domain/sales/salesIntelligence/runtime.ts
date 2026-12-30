import fs from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import {pathToFileURL} from "node:url";
import {logger} from "firebase-functions";
import type {PartnerActor, PartnerDeps} from "../partners/model";
import type {SalesPrincipal} from "../types";
import {fail, hash} from "./model";
import {claimDraftJob, claimPartnerDraftJob, completeDraftJob, completePartnerDraftJob,
  type DraftJob} from "./job";
import {buildOutreachInput, buildPartnerOutreachInput, recordOperationsDraft, recordPartnerOperationsDraft,
  type IntelligenceDeps} from "./service";
import {errorFacts} from "../../../platform/callables/hiddenCause";

interface PackagedOperations {
  FileOperationsStore: new (root: string) => {initialize: () => Promise<unknown>};
  createSalesOutreachRunner: (options: Record<string, unknown>) => {
    run: (input: Record<string, unknown>) => Promise<{
      draft: {draftId: string; draft: {contentHash: string}}}>};
}

async function packagedOperations(): Promise<PackagedOperations> {
  const root = path.resolve(__dirname, "../../..");
  const adapter = path.join(root, "operations", "src", "workflows",
    "outreach-drafting", "sales-adapter.mjs");
  const store = path.join(root, "operations", "src", "platform",
    "storage", "file-store.mjs");
  try {
    const [adapterModule, storeModule] = await Promise.all([
      import(pathToFileURL(adapter).href),
      import(pathToFileURL(store).href),
    ]);
    return {createSalesOutreachRunner: adapterModule.createSalesOutreachRunner,
      FileOperationsStore: storeModule.FileOperationsStore};
  } catch (error) {
    logger.error("The outreach runtime didn't load.", {error: errorFacts(error)});
    return fail("failed-precondition",
      "The reviewed outreach runtime is not packaged for this environment.");
  }
}

/** Zero-model synchronous callable path; scratch is never authority. */
export async function generateSalesOutreachDraft(deps: IntelligenceDeps,
  principal: SalesPrincipal, payload: unknown): Promise<Record<string, unknown>> {
  const claimed = await claimDraftJob(deps, principal, payload);
  return runClaimedDraft(deps, principal, claimed, {
    authorize: () => deps.authorize(principal, false),
    current: () => buildOutreachInput(deps, principal, claimed.job.sourceRequest),
    save: (rendered) => recordOperationsDraft(deps, principal, claimed.job.requestId,
      claimed.job.sourceRequest, claimed.job.frozenBundle, claimed.job.sourceHash, rendered),
    complete: (result) => completeDraftJob(deps, principal, claimed.job, result),
  });
}

/** Actual partner authority uses the same Operations runner and existing Sales job. */
export async function generatePartnerOutreachDraft(deps: PartnerDeps,
  actor: PartnerActor, payload: unknown): Promise<Record<string, unknown>> {
  const claimed = await claimPartnerDraftJob(deps, actor, payload);
  const revision = claimed.job.participantScope!.assignmentRevision;
  return runClaimedDraft(deps, actor, claimed, {
    authorize: () => deps.checkAuth(actor, false),
    current: () => buildPartnerOutreachInput(deps, actor, claimed.job.sourceRequest, revision),
    save: (rendered) => recordPartnerOperationsDraft(deps, actor, claimed.job.requestId,
      claimed.job.sourceRequest, revision, claimed.job.frozenBundle, claimed.job.sourceHash, rendered),
    complete: (result) => completePartnerDraftJob(deps, actor, claimed.job, result),
  });
}

interface DraftRuntimePorts {
  authorize: () => Promise<void>;
  current: () => Promise<Record<string, unknown>>;
  save: (rendered: unknown) => Promise<{draftId: string; draft: {contentHash: string}}>;
  complete: (result: {draftId: string; draft: {contentHash: string}}) => Promise<DraftJob>;
}
async function runClaimedDraft(deps: Pick<IntelligenceDeps, "now">,
  principal: SalesPrincipal, claimed: {claimed: boolean; job: DraftJob},
  ports: DraftRuntimePorts): Promise<Record<string, unknown>> {
  if (!claimed.claimed) {
    if (claimed.job.status === "failed") {
      return {status: "failed", failure: claimed.job.failure};
    }
    if (claimed.job.status === "completed") {
      return {status: "completed", result: claimed.job.result,
        idempotentReplay: true};
    }
    return {status: "running", retryAfterSeconds: 5};
  }
  const job: DraftJob = claimed.job;
  const scratch = await fs.mkdtemp(path.join(os.tmpdir(),
    "catch-outreach-zero-model-"));
  try {
    const {FileOperationsStore, createSalesOutreachRunner} =
      await packagedOperations();
    const store = await new FileOperationsStore(scratch).initialize();
    const runner = createSalesOutreachRunner({store,
      source: {
        prepare: async (actor: SalesPrincipal) => {
          if (actor.uid !== principal.uid) {
            return fail("permission-denied", "Draft actor changed.");
          }
          await ports.authorize();
          return {bundle: job.frozenBundle, sourceHash: job.sourceHash};
        },
        current: async (actor: SalesPrincipal) => {
          if (actor.uid !== principal.uid) {
            return fail("permission-denied", "Draft actor changed.");
          }
          return ports.current();
        },
      },
      save: async ({actor, requestId, sourceRequest, frozenBundle,
        frozenSourceHash, rendered}: {
        actor: SalesPrincipal; requestId: string;
        sourceRequest: DraftJob["sourceRequest"];
        frozenBundle: Record<string, unknown>;
        frozenSourceHash: string; rendered: unknown;
      }) => {
        if (actor.uid !== principal.uid) {
          return fail("permission-denied", "Draft actor changed.");
        }
        if (requestId !== job.requestId || frozenSourceHash !== job.sourceHash ||
            hash(sourceRequest) !== hash(job.sourceRequest) || hash(frozenBundle) !== hash(job.frozenBundle)) {
          return fail("aborted", "Draft request changed during persistence.");
        }
        return ports.save(rendered);
      },
      clock: deps.now,
      workerId: `sales-${job.jobId}`});
    const result = await runner.run({requestId: job.requestId,
      actor: principal, sourceRequest: job.sourceRequest});
    const completed = await ports.complete(result.draft);
    return {status: "completed", result: completed.result,
      idempotentReplay: false};
  } catch (error) {
    // A draft may already have been committed when a later operation fails.
    // Keep the lease retryable so the same request can recover its receipt.
    if (error instanceof Error && "code" in error &&
        typeof error.code === "string" &&
        ["permission-denied", "aborted", "failed-precondition",
          "resource-exhausted"].includes(error.code)) {
      throw error;
    }
    logger.error("Sales draft generation stopped.", {jobId: job.jobId, error: errorFacts(error)});
    return fail("failed-precondition",
      "Draft generation stopped before an approved result was saved.");
  } finally {
    await fs.rm(scratch, {recursive: true, force: true});
  }
}
