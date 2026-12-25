import {
  OperationActionReceipt,
  OperationRun,
  OperationWorkItem,
} from "./models";

export const hashes = {
  input: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
  candidate:
    "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb",
  output: "cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc",
  dataset: "dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd",
};

export function operationRun(
  overrides: Partial<OperationRun> = {}
): OperationRun {
  return {
    schemaVersion: 1,
    runId: "run:mumbai:2026-07-14",
    workflowId: "supply-intake",
    revision: 0,
    mode: "shadow",
    status: "planned",
    scope: {market: "mumbai"},
    rulesetVersion: "rules-v1",
    policyVersion: "policy-v1",
    inputHash: hashes.input,
    budgets: {
      maxWorkItems: 100,
      maxModelCalls: 10,
      maxModelTokens: 10000,
      maxCostMicros: 1000000,
      deadlineAt: "2026-07-15T00:00:00.000Z",
    },
    counters: {
      discovered: 0,
      processed: 0,
      modelCalls: 0,
      modelTokens: 0,
      costMicros: 0,
      escalated: 0,
      published: 0,
      failed: 0,
    },
    checkpoint: {lastSequence: 0, cursor: null},
    createdAt: "2026-07-14T08:00:00.000Z",
    updatedAt: "2026-07-14T08:00:00.000Z",
    startedAt: null,
    finishedAt: null,
    failure: null,
    metadata: {},
    ...overrides,
  };
}

export function operationWorkItem(
  overrides: Partial<OperationWorkItem> = {}
): OperationWorkItem {
  return {
    schemaVersion: 1,
    workItemId: "work:event:1",
    workflowId: "supply-intake",
    runId: "run:mumbai:2026-07-14",
    entityKind: "event",
    externalKey: "source:event:1",
    revision: 0,
    candidateHash: hashes.candidate,
    primaryStage: "incoming",
    lifecycleStatus: "queued",
    outcome: null,
    taskFlags: [],
    blockerCodes: [],
    warningCodes: [],
    priority: 100,
    attemptCount: 0,
    evidenceRefs: [],
    fieldProvenance: [],
    normalizedPayload: {},
    decisionId: null,
    publicationPlanId: null,
    createdAt: "2026-07-14T08:00:00.000Z",
    updatedAt: "2026-07-14T08:00:00.000Z",
    staleAt: null,
    expiresAt: "2026-07-28T00:00:00.000Z",
    ...overrides,
  };
}

/** Synthetic publication packet with explicit required nullable fields. */
export function organizerPublicationPacketWorkItem(
  overrides: Partial<OperationWorkItem> = {}
): OperationWorkItem {
  return operationWorkItem({
    entityKind: "organizer",
    normalizedPayload: {intake: {
      recordType: "organizer_publication_packet",
      packet: {
        packetId: "packet:synthetic",
        entityId: "synthetic-organizer",
        canonicalHostId: "synthetic-host",
        displayName: "Synthetic organizer",
        status: "review_required",
        priority: "normal",
        markets: [],
        blockers: [],
        dataBlockers: [],
        evidenceBlockers: [],
        approvalChecklist: {
          crawlDisabledReviewed: false, identityReviewed: false,
          marketScopeReviewed: false, mediaRightsReviewed: false,
          ownerSafeCopyReviewed: false, surfaceInventoryReviewed: false,
        },
        evidenceSummary: {
          records: 0, manualReportsWithoutArtifacts: 0,
          unresolvedLocalRefs: 0, missingSurfaceEvidence: 0,
          rawProviderArtifactRefs: 0, firestoreForbiddenArtifactRefs: 0,
          riskFlags: [],
        },
        publicPresence: {
          canonicalPath: null, claimTargetPath: null,
          publishStatus: "draft", indexStatus: "noindex",
          appVisibility: "hidden", projectionStatus: "unavailable",
        },
        adminDecision: {
          allowedDecisions: [], defaultAppVisibility: "hidden",
          currentDecision: null,
        },
        nextActions: [],
      },
    }},
    ...overrides,
  });
}

export function operationActionReceipt(
  overrides: Partial<OperationActionReceipt> = {}
): OperationActionReceipt {
  return {
    schemaVersion: 1,
    actionId: "action:1",
    runId: "run:mumbai:2026-07-14",
    workItemId: "work:event:1",
    sequence: 1,
    operation: "extract_source",
    status: "succeeded",
    fromRevision: 0,
    toRevision: 1,
    actor: {actorType: "agent", actorId: "worker:1"},
    idempotencyKey: "idempotency:action:1",
    inputHash: hashes.input,
    outputHash: hashes.output,
    rulesetVersion: "rules-v1",
    modelVersion: null,
    reasonCodes: ["deterministic_extractor_match"],
    occurredAt: "2026-07-14T08:01:00.000Z",
    completedAt: "2026-07-14T08:01:01.000Z",
    failure: null,
    ...overrides,
  };
}
