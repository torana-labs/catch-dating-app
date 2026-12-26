import assert from "node:assert/strict";
import test from "node:test";
import {
  MAX_OPERATION_WORK_ITEMS_PER_RUN,
} from "./models";
import {
  hashes,
  operationActionReceipt,
  operationRun,
  operationWorkItem,
  organizerPublicationPacketWorkItem,
} from "./testFixtures";
import {
  validateOperationActionReceipt,
  validateOperationLease,
  validateOperationRun,
  validateOperationWorkItem,
} from "./validation";

test("operation validators accept complete portable records", () => {
  const lease = {
    schemaVersion: 1,
    leaseId: "lease:1",
    resourceType: "work_item",
    resourceId: "work:event:1",
    ownerId: "worker:1",
    fencingToken: 1,
    status: "active",
    idempotencyKey: "lease-attempt:1",
    acquiredAt: "2026-07-14T08:00:00.000Z",
    heartbeatAt: "2026-07-14T08:00:30.000Z",
    expiresAt: "2026-07-14T08:05:30.000Z",
    releasedAt: null,
  };
  const results = [
    validateOperationRun(operationRun()),
    validateOperationWorkItem(operationWorkItem()),
    validateOperationActionReceipt(operationActionReceipt()),
    validateOperationLease(lease),
  ];
  results.forEach((result) => assert.equal(
    result.ok,
    true,
    result.ok ? "" : JSON.stringify(result.issues)
  ));
});

test("generic work-item validation accepts workflow-owned stages and outcomes",
  () => {
    const result = validateOperationWorkItem(operationWorkItem({
      workItemId: "work:invoice:1",
      workflowId: "finance-approval",
      runId: "run:finance:2026-07-14",
      entityKind: "invoice",
      primaryStage: "approve",
      lifecycleStatus: "terminal",
      outcome: "completed",
    }));
    assert.equal(
      result.ok,
      true,
      result.ok ? "" : JSON.stringify(result.issues)
    );
  });

test("terminal work items require an explicit outcome", () => {
  const result = validateOperationWorkItem(operationWorkItem({
    primaryStage: "resolve",
    lifecycleStatus: "terminal",
    outcome: null,
  }));
  assert.equal(result.ok, false);
  assert.ok(!result.ok && result.issues.some((issue) =>
    issue.code === "work_item_terminal_outcome"));
});

test("canonical schema conditionals reject incompatible terminal " +
  "outcomes", () => {
  const result = validateOperationWorkItem(operationWorkItem({
    primaryStage: "resolve",
    lifecycleStatus: "terminal",
    outcome: "published",
  }));
  assert.equal(result.ok, false);
  assert.ok(!result.ok && result.issues.some((issue) =>
    issue.code === "schema_not"));
});

test("terminal work cannot remain in the human-review queue", () => {
  const result = validateOperationWorkItem(operationWorkItem({
    primaryStage: "resolve",
    lifecycleStatus: "terminal",
    outcome: "expired",
    taskFlags: ["human_review_required"],
    blockerCodes: ["human_review_required"],
    normalizedPayload: {owner: "human"},
  }));
  assert.equal(result.ok, false);
  assert.ok(!result.ok && result.issues.some((issue) =>
    issue.code === "schema_not"));
});

test("failed actions require durable failure evidence", () => {
  const result = validateOperationActionReceipt(operationActionReceipt({
    status: "failed",
    failure: null,
  }));
  assert.equal(result.ok, false);
  assert.ok(!result.ok && result.issues.some((issue) =>
    issue.code === "action_failure_required"));
});

test("hash fields reject model-friendly but unverifiable labels", () => {
  const result = validateOperationRun(operationRun({inputHash: "looks-good"}));
  assert.equal(result.ok, false);
  assert.ok(!result.ok && result.issues.some((issue) =>
    issue.path === "inputHash"));
  assert.equal(hashes.input.length, 64);
});

test("run budgets reject inventory above the shardable platform limit", () => {
  const baseline = operationRun();
  const result = validateOperationRun(operationRun({
    budgets: {
      ...baseline.budgets,
      maxWorkItems: MAX_OPERATION_WORK_ITEMS_PER_RUN + 1,
    },
  }));
  assert.equal(result.ok, false);
  assert.ok(!result.ok && result.issues.some((issue) =>
    issue.path === "budgets.maxWorkItems"));
});

test("human review signals require the queryable task flag", () => {
  for (const item of [
    operationWorkItem({
      taskFlags: [],
      blockerCodes: ["human_review_required"],
    }),
    operationWorkItem({
      taskFlags: [],
      normalizedPayload: {title: "Needs review", owner: "human"},
    }),
  ]) {
    const result = validateOperationWorkItem(item);
    assert.equal(result.ok, false);
    assert.ok(!result.ok && result.issues.some((issue) =>
      issue.code === "human_review_task_flag_required"));
  }
});

test("packet required nulls reject absent or malformed fields",
  () => {
    const healthy = organizerPublicationPacketWorkItem();
    const validate = (item: ReturnType<typeof operationWorkItem>) =>
      validateOperationWorkItem(item);
    assert.equal(validate(healthy).ok, true);
    const variants: Array<[string, string, unknown]> = [
      ["publicPresence", "publishStatus", undefined],
      ["publicPresence", "publishStatus", null],
      ["publicPresence", "publishStatus", 42],
      ["publicPresence", "indexStatus", ""],
      ["publicPresence", "canonicalPath", undefined],
      ["publicPresence", "claimTargetPath", undefined],
      ["adminDecision", "currentDecision", undefined],
      ["adminDecision", "currentDecision", {
        decision: "hold", decidedAt: "2026-07-14T08:00:00.000Z",
        appVisibility: "hidden",
      }],
    ];
    for (const [group, field, value] of variants) {
      const item = structuredClone(healthy);
      const packet = (item.normalizedPayload.intake as {
        packet: Record<string, Record<string, unknown>>;
      }).packet;
      if (value === undefined) delete packet[group][field];
      else packet[group][field] = value;
      assert.equal(validate(item).ok, false, `${group}.${field}`);
    }
    assert.deepEqual(healthy, organizerPublicationPacketWorkItem());
  });
