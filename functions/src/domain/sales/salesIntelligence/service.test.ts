import {strict as assert} from "node:assert";
import {readFileSync} from "node:fs";
import path from "node:path";
import {test} from "node:test";
import Ajv from "ajv";
import addFormats from "ajv-formats";
import {currentClauseEvidence, currentReviewedEvidence, evaluateScore, hash,
  parsePolicy, type Assessment,
  type IntelligencePolicy} from "./model";
import {getIntelligenceCatalog, getIntelligenceScore, listOutreachDrafts,
  saveIntelligencePolicy, saveFactorAssessment,
  type IntelligenceDeps} from "./service";
import type {SalesPrincipal} from "../types";
import {seededRecord} from "../../../platform/testing/storedRecord";

const at = "2026-09-28T10:00:00.000Z";
const factorIds = ["one", "two", "three", "four", "five", "six", "seven"];
const policy = parsePolicy({policyId: "synthetic", version: "test-v1",
  status: "active", promptVersion: "test-prompt", playbookVersion: "test-playbook",
  priorityBands: {high: 80, medium: 50},
  factors: factorIds.map((id, index) => ({id,
    weight: index === 6 ? 16 : 14,
    claimKeys: ["operation"], maxAgeDays: 30}))});
const storedPolicy: IntelligencePolicy = {schemaVersion: 1,
  classification: "sales_private", policyRecordId: "current", ...policy, revision: 2,
  updatedAt: at, updatedBy: "reviewer"};
const assessments: Assessment[] = factorIds.map((factorId, index) => ({
  schemaVersion: 1, classification: "sales_private",
  assessmentId: `assessment-${factorId}`, organizerId: "org-one", factorId,
  revision: 1, state: "known", value: index % 2 === 0 ? 5 : 4,
  evidenceIds: [`evidence-${factorId}`], reason: null,
  reviewedAt: at, reviewerUid: "reviewer",
}));
const evidence = factorIds.map((factorId) => ({classification: "sales_private",
  evidenceId: `evidence-${factorId}`, organizerId: "org-one",
  claimKey: "operation", observedAt: "2026-09-27T10:00:00.000Z",
  validThrough: null, reviewedAt: at, reviewerUid: "reviewer"}));

test("versioned policy is supplied privately and rejects partial or inflated weights", () => {
  assert.equal(policy.factors.length, 7);
  assert.throws(() => parsePolicy({...policy, factors: policy.factors.slice(1)}));
  assert.throws(() => parsePolicy({...policy, factors: policy.factors.map(
    (factor) => ({...factor, weight: 20}))}));
  assert.throws(() => parsePolicy({...policy, secretPrompt: "ignored"}));
});

test("score is deterministic, complete only with seven current reviewed factors", () => {
  const first = evaluateScore(storedPolicy, "org-one", 3,
    assessments, evidence, at);
  const replay = evaluateScore(storedPolicy, "org-one", 3,
    assessments, evidence, at);
  assert.deepEqual(replay, first);
  assert.equal(first.status, "complete");
  assert.equal(first.priority, "high");
  assert.equal(first.score, 91.6);
  assert.equal(first.factors.length, 7);
  assert(first.factors.every((factor) => factor.evidenceIds.length === 1));
});

test("missing, stale, foreign or disputed evidence cannot become a numeric score", () => {
  for (const altered of [evidence.slice(1),
    evidence.map((row, index) => index === 0 ?
      {...row, observedAt: "2026-01-01T00:00:00.000Z"} : row),
    evidence.map((row, index) => index === 0 ?
      {...row, organizerId: "other"} : row),
    evidence.map((row, index) => index === 0 ?
      {...row, reviewedAt: ""} : row)]) {
    const result = evaluateScore(storedPolicy, "org-one", 3,
      assessments, altered, at);
    assert.equal(result.score, null);
    assert.equal(result.priority, "unranked");
    assert.equal(result.status, "needs_research");
  }
  const disputed = assessments.map((row, index) => index === 0 ?
    {...row, state: "disputed" as const, value: null,
      reason: "Conflicting reports"} : row);
  assert.equal(evaluateScore(storedPolicy, "org-one", 3,
    disputed, evidence, at).status, "review_required");
});

class MemoryDb {
  docs = new Map<string, Record<string, unknown>>();
  doc(path: string) {
    return new MemoryRef(this, path);
  }
  collection(path: string) {
    return new MemoryCollection(this, path);
  }
  async runTransaction<T>(action: (tx: MemoryTransaction) => Promise<T>): Promise<T> {
    const tx = new MemoryTransaction(this);
    const result = await action(tx);
    tx.commit();
    return result;
  }
}
class MemoryRef {
  constructor(private db: MemoryDb, public path: string) {}
  get id() {
    return this.path.split("/").at(-1)!;
  }
  async get() {
    return snapshot(this.id, this.db.docs.get(this.path));
  }
}
function matches(actual: unknown, op: string, expected: unknown): boolean {
  return op === "array-contains-any" ? Array.isArray(actual) &&
    actual.some((item) => (expected as unknown[]).includes(item)) :
    actual === expected;
}
class MemoryCollection {
  private filters: Array<[string, string, unknown]> = [];
  private max = 100;
  constructor(private db: MemoryDb, private path: string) {}
  doc(id: string) {
    return new MemoryRef(this.db, `${this.path}/${id}`);
  }
  where(key: string, op: string, value: unknown) {
    this.filters.push([key, op, value]); return this;
  }
  limit(max: number) {
    this.max = max; return this;
  }
  async get() {
    const docs = [...this.db.docs.entries()].filter(([path, value]) =>
      path.startsWith(`${this.path}/`) &&
      this.filters.every(([key, op, expected]) => matches(value[key], op, expected)))
      .slice(0, this.max).map(([path, value]) =>
        snapshot(path.split("/").at(-1)!, value));
    return {docs, size: docs.length};
  }
}
function snapshot(id: string, value: Record<string, unknown> | undefined) {
  return {id, exists: value !== undefined, data: () => value};
}
class MemoryTransaction {
  writes: Array<() => void> = [];
  constructor(private db: MemoryDb) {}
  get(target: MemoryRef | MemoryCollection) {
    return target.get();
  }
  create(ref: MemoryRef, value: Record<string, unknown>) {
    if (this.db.docs.has(ref.path)) throw new Error("already exists");
    this.writes.push(() => this.db.docs.set(ref.path, value));
  }
  delete(ref: MemoryRef) {
    this.writes.push(() => {
      this.db.docs.delete(ref.path);
    });
  }
  set(ref: MemoryRef, value: Record<string, unknown>) {
    this.writes.push(() => {
      const next = {...value};
      if (next.generation && typeof next.generation === "object" &&
          "operand" in next.generation) {
        next.generation = Number(this.db.docs.get(ref.path)?.generation ?? 0) +
          Number(next.generation.operand);
      }
      this.db.docs.set(ref.path, next);
    });
  }
  update(ref: MemoryRef, patch: Record<string, unknown>) {
    this.writes.push(() => this.db.docs.set(ref.path,
      {...this.db.docs.get(ref.path), ...patch}));
  }
  commit() {
    this.writes.forEach((write) => write());
  }
}

test("policy receipts return exact retry, reject changed material and recheck owner", async () => {
  const memory = new MemoryDb();
  let active = true;
  const deps: IntelligenceDeps = {db: memory as unknown as FirebaseFirestore.Firestore,
    now: () => new Date(at), authorize: async (_principal, ownerOnly) => {
      assert.equal(ownerOnly, true);
      if (!active) throw new Error("owner revoked");
    }};
  const principal: SalesPrincipal = {uid: "owner-1", roles: ["adminOwner"]};
  const payload = {requestId: "policy-request-1", expectedRevision: 0,
    policy};
  await assert.rejects(saveIntelligencePolicy(deps,
    {uid: "staff-1", roles: ["salesStaff"], organizerIds: ["org-one"]},
    payload), /Admin Owner review is required/u);
  assert.equal(memory.docs.size, 0);
  const first = await saveIntelligencePolicy(deps, principal, payload);
  const retry = await saveIntelligencePolicy(deps, principal, payload);
  assert.deepEqual(retry, first);
  assert.equal(memory.docs.get("salesIntelligencePolicies/current")?.revision, 1);
  assert.equal([...memory.docs.keys()].filter((key) =>
    key.startsWith("salesIntelligenceReceipts/")).length, 1);
  assert.equal([...memory.docs.keys()].filter((key) =>
    key.startsWith("adminAuditLogs/sales_intelligence_")).length, 1);
  await assert.rejects(saveIntelligencePolicy(deps, principal,
    {...payload, policy: {...policy, version: "test-v2"}}),
  /different material/u);
  active = false;
  await assert.rejects(saveIntelligencePolicy(deps, principal, payload),
    /owner revoked/u);
});

test("factor assessment rejects unreviewed source without writing a receipt", async () => {
  const memory = new MemoryDb();
  memory.docs.set("salesIntelligencePolicies/current", seededRecord("salesIntelligencePolicies/current", {...storedPolicy}));
  memory.docs.set("organizerSalesAccounts/org-one", seededRecord("organizerSalesAccounts/org-one", {schemaVersion: 1,
    classification: "sales_private", organizerId: "org-one", revision: 1}));
  memory.docs.set("salesEvidence/evidence-one", seededRecord("salesEvidence/evidence-one", {
    ...evidence[0], reviewedAt: null}));
  const deps: IntelligenceDeps = {db: memory as unknown as FirebaseFirestore.Firestore,
    now: () => new Date(at), authorize: async () => undefined};
  const principal: SalesPrincipal = {uid: "employee-1", roles: ["admin"]};
  await assert.rejects(saveFactorAssessment(deps, principal,
    {requestId: "factor-request-1", organizerId: "org-one", factorId: "one",
      expectedRevision: 0, state: "known", value: 4,
      evidenceIds: ["evidence-one"], reason: null}),
  /not reviewed Sales evidence/u);
  assert.equal([...memory.docs.keys()].filter((key) =>
    key.startsWith("salesIntelligenceReceipts/")).length, 0);
});

test("bounded catalog and draft list recheck employee authority after reads", async () => {
  const memory = new MemoryDb();
  memory.docs.set("organizerSalesAccounts/org-one", seededRecord("organizerSalesAccounts/org-one", {classification: "sales_private",
    organizerId: "org-one", revision: 1}));
  memory.docs.set("salesIntelligencePolicies/current", seededRecord("salesIntelligencePolicies/current", {...storedPolicy}));
  memory.docs.set("salesIntelligenceAssessments/assessment-one", seededRecord("salesIntelligenceAssessments/assessment-one", {...assessments[0]}));
  memory.docs.set("salesIntelligenceClauses/clause-one", seededRecord("salesIntelligenceClauses/clause-one", {
    classification: "sales_private", organizerId: "org-one",
    clauseId: "clause-one", kind: "observation", state: "approved", evidenceIds: []}));
  const principal: SalesPrincipal = {uid: "employee-1", roles: ["admin"]};
  let calls = 0;
  const deps: IntelligenceDeps = {db: memory as unknown as FirebaseFirestore.Firestore,
    now: () => new Date(at), authorize: async () => {
      calls++;
    }};
  const catalog = await getIntelligenceCatalog(deps, principal,
    {organizerId: "org-one"});
  assert.equal((catalog.clauses as unknown[]).length, 1);
  assert(calls >= 2);
  const list = await listOutreachDrafts(deps, principal,
    {organizerId: "org-one"});
  assert.deepEqual(list, {rows: []});
  deps.authorize = async () => {
    calls++;
    if (calls % 3 === 0) throw new Error("employee revoked mid-read");
  };
  calls = 0;
  await assert.rejects(getIntelligenceCatalog(deps, principal,
    {organizerId: "org-one"}), /employee revoked mid-read/u);
  calls = 0;
  await assert.rejects(listOutreachDrafts(deps, principal,
    {organizerId: "org-one"}), /employee revoked mid-read/u);
});

test("assigned staff draft list excludes partner artifacts and denies reassignment", async () => {
  const memory = new MemoryDb();
  const account = {schemaVersion: 1, classification: "sales_private",
    organizerId: "org-one", revision: 1, assignedOwnerUid: "staff-1"};
  memory.docs.set("organizerSalesAccounts/org-one", seededRecord("organizerSalesAccounts/org-one", account));
  const draft = {classification: "sales_private", organizerId: "org-one",
    draftId: "draft-staff", contactId: "contact-one", opportunityId: "opp-one",
    draft: {subject: "Synthetic", contentHash: "a".repeat(64)},
    createdAt: at, status: "pending_review"};
  memory.docs.set("salesOutreachDrafts/draft-staff", seededRecord("salesOutreachDrafts/draft-staff", draft));
  memory.docs.set("salesOutreachDrafts/draft-partner", seededRecord("salesOutreachDrafts/draft-partner", {...draft,
    draftId: "draft-partner", participantScope: {partnerUid: "partner-1"}}));
  const staff: SalesPrincipal = {uid: "staff-1", roles: ["salesStaff"],
    organizerIds: ["org-one"]};
  const deps: IntelligenceDeps = {db: memory as unknown as FirebaseFirestore.Firestore,
    now: () => new Date(at), authorize: async () => undefined};
  const result = await listOutreachDrafts(deps, staff, {organizerId: "org-one"});
  assert.deepEqual((result.rows as Array<{draftId: string}>).map((row) => row.draftId), ["draft-staff"]);
  await assert.rejects(listOutreachDrafts(deps, staff, {organizerId: "other"}), /outside Sales staff scope/u);
  memory.docs.set("organizerSalesAccounts/org-one", seededRecord("organizerSalesAccounts/org-one", {...account, assignedOwnerUid: "other"}));
  await assert.rejects(listOutreachDrafts(deps, staff, {organizerId: "org-one"}), /Current Sales assignment/u);
  memory.docs.set("organizerSalesAccounts/org-one", seededRecord("organizerSalesAccounts/org-one", account));
  let checks = 0;
  deps.authorize = async () => {
    if (++checks === 2) {
      memory.docs.set("organizerSalesAccounts/org-one", seededRecord("organizerSalesAccounts/org-one", {...account, assignedOwnerUid: "other"}));
    }
  };
  await assert.rejects(listOutreachDrafts(deps, staff,
    {organizerId: "org-one"}), /Current Sales assignment/u);
});

test("a replaced policy factor ignores historical assessment documents", async () => {
  const memory = new MemoryDb();
  const newerPolicy = {...storedPolicy, revision: 3,
    factors: storedPolicy.factors.map((factor, index) => index === 0 ?
      {...factor, id: "replacement"} : factor)};
  memory.docs.set("salesIntelligencePolicies/current", seededRecord("salesIntelligencePolicies/current", newerPolicy));
  memory.docs.set("organizerSalesAccounts/org-one", seededRecord("organizerSalesAccounts/org-one", {classification: "sales_private",
    organizerId: "org-one", revision: 1}));
  for (const row of [...assessments, {...assessments[0], factorId: "replacement"}]) {
    const assessmentId = `assess-${hash(["org-one", row.factorId]).slice(0, 32)}`;
    memory.docs.set(`salesIntelligenceAssessments/${assessmentId}`,
      seededRecord(`salesIntelligenceAssessments/${assessmentId}`, {...row, assessmentId}));
  }
  const deps: IntelligenceDeps = {db: memory as unknown as FirebaseFirestore.Firestore,
    now: () => new Date(at), authorize: async () => undefined};
  const principal: SalesPrincipal = {uid: "employee-1", roles: ["admin"]};
  const catalog = await getIntelligenceCatalog(deps, principal,
    {organizerId: "org-one"});
  assert.equal((catalog.assessments as Assessment[]).length, 7);
  assert.equal((catalog.assessments as Assessment[]).some((row) =>
    row.factorId === "one"), false);
  const score = await getIntelligenceScore(deps, principal,
    {organizerId: "org-one"});
  assert.equal(score.snapshot.factors.length, 7);
});

test("persisted policy, assessment and score satisfy their strict source contracts", () => {
  const root = path.resolve(__dirname, "../../../../../contracts/firestore");
  const ajv = new Ajv({strict: false, allErrors: true});
  addFormats(ajv);
  const valid = (name: string, value: unknown) => {
    const schema = JSON.parse(readFileSync(path.join(root, name), "utf8"));
    const check = ajv.compile(schema);
    assert.equal(check(value), true, JSON.stringify(check.errors));
  };
  valid("sales_intelligence_policies.schema.json", storedPolicy);
  valid("sales_intelligence_assessments.schema.json", assessments[0]);
  valid("sales_intelligence_score_snapshots.schema.json",
    evaluateScore(storedPolicy, "org-one", 3, assessments, evidence, at));
});

test("inferred evidence can score an organizer but never back a clause", () => {
  const row = {classification: "sales_private", organizerId: "org-1",
    reviewerUid: "admin-1", observedAt: "2026-12-01T00:00:00.000Z",
    reviewedAt: "2026-12-02T00:00:00.000Z", validThrough: null};
  const at = "2026-12-20T00:00:00.000Z";
  assert.equal(currentClauseEvidence(row, "org-1", at), true);
  assert.equal(currentClauseEvidence({...row, basis: "observed"}, "org-1", at),
    true);
  assert.equal(currentReviewedEvidence({...row, basis: "inferred"}, "org-1",
    at), true);
  assert.equal(currentClauseEvidence({...row, basis: "inferred"}, "org-1", at),
    false);
});
