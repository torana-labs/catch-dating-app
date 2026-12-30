/* eslint-disable max-len */
import {seededRecord} from
  "../../../platform/testing/storedRecord";
import type {CallableRequest} from "firebase-functions/v2/https";
import {currentPartnerActor} from "../partners/callables";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import {validateGenerateSalesPartnerOutreachCallablePayload} from
  "../../../platform/generated/validators/generateSalesPartnerOutreachInput";
import {validateGetSalesPartnerOutreachJobCallablePayload} from
  "../../../platform/generated/validators/getSalesPartnerOutreachJobInput";
import {validateGetSalesPartnerOutreachDraftCallablePayload} from
  "../../../platform/generated/validators/getSalesPartnerOutreachDraftInput";
import {validateReviewSalesPartnerOutreachDraftCallablePayload} from
  "../../../platform/generated/validators/reviewSalesPartnerOutreachDraftInput";
import {validateCopySalesPartnerOutreachDraftCallablePayload} from
  "../../../platform/generated/validators/copySalesPartnerOutreachDraftInput";
import {validateRecordSalesPartnerManualSendCallablePayload} from
  "../../../platform/generated/validators/recordSalesPartnerManualSendInput";
import {validateGetSalesPartnerPreparationCallablePayload} from
  "../../../platform/generated/validators/getSalesPartnerPreparationInput";
import {strict as assert} from "node:assert";
import {readFileSync} from "node:fs";
import Ajv from "ajv";
import addFormats from "ajv-formats";
import {execFileSync} from "node:child_process";
import path from "node:path";
import {test} from "node:test";
import {qualificationPolicyHash} from "../qualificationPolicy";
import {salesRelationshipId} from "../records";
import type {SalesPrincipal} from "../types";
import {parsePolicy} from "./model";
import {claimDraftJob, claimPartnerDraftJob, completePartnerDraftJob,
  getDraftJob, getPartnerDraftJob, jobIdFor} from "./job";
import {generatePartnerOutreachDraft, generateSalesOutreachDraft} from "./runtime";
import {buildOutreachInput, buildPartnerOutreachInput, recordPartnerOperationsDraft,
  getPartnerOutreachDraft, reviewPartnerOutreachDraft, copyPartnerOutreachDraft,
  recordPartnerManualSend, getPartnerPreparation, getIntelligenceCatalog, reviewIntelligenceClause,
  reviewOutreachDraft, saveIntelligenceClause, copyOutreachDraft, getOutreachDraft,
  listDraftOutcomes, listOutreachDrafts,
  type DraftRequest, type IntelligenceDeps} from "./service";
import {PARTNER_TERMS_VERSION, type PartnerDeps} from "../partners/model";
import {contractValidator} from "../../../platform/testing/contractTestValidators";
import {DRAFTING_ACTIONS} from "../salesAssistant/actions";
import {executeDrafting} from "../salesAssistant/drafting";

const validateSalesActivityDocument =
  contractValidator("SalesActivityDocument");
const validateAdminGetSalesIntelligenceCatalogResponse =
  contractValidator("AdminGetSalesIntelligenceCatalogResponse");

const started = "2026-09-28T10:00:00.000Z";
const sampleRequest = {requestId: "draft-request-123",
  sourceRequest: {organizerId: "org-one", contactId: "contact-one",
    opportunityId: "opportunity-one", observationIds: ["observation-one"],
    capabilityIds: ["capability-one"], referenceIds: [], ctaIds: ["cta-one"],
    channel: "email", purpose: "first_message"}};
const actor: SalesPrincipal = {uid: "employee-one", roles: ["admin"]};

class MemoryDb {
  docs = new Map<string, Record<string, unknown>>();
  doc(name: string) {
    return new MemoryRef(this, name);
  }
  collection(name: string) {
    return new MemoryQuery(this, name);
  }
  async runTransaction<T>(callback: (tx: MemoryTx) => Promise<T>): Promise<T> {
    const tx = new MemoryTx(this);
    const result = await callback(tx);
    tx.commit();
    return result;
  }
}
class MemoryRef {
  constructor(private db: MemoryDb, readonly path: string) {}
  get id() {
    return this.path.split("/").at(-1)!;
  }
  collection(name: string) {
    return new MemoryQuery(this.db, `${this.path}/${name}`);
  }
  async get() {
    return snap(this.id, this.db.docs.get(this.path));
  }
}
function matches(actual: unknown, op: string, expected: unknown): boolean {
  return op === "array-contains-any" ? Array.isArray(actual) &&
    actual.some((item) => (expected as unknown[]).includes(item)) :
    actual === expected;
}
class MemoryQuery {
  private filters: Array<[string, string, unknown]> = [];
  private cap = 100;
  constructor(private db: MemoryDb, private base: string) {}
  doc(name: string) {
    return new MemoryRef(this.db, `${this.base}/${name}`);
  }
  where(key: string, op: string, value: unknown) {
    this.filters.push([key, op, value]); return this;
  }
  limit(value: number) {
    this.cap = value; return this;
  }
  async get() {
    const docs = [...this.db.docs.entries()].filter(([key, value]) =>
      key.startsWith(`${this.base}/`) &&
      key.slice(this.base.length + 1).indexOf("/") === -1 &&
      this.filters.every(([field, op, expected]) => matches(value[field], op, expected)))
      .slice(0, this.cap).map(([key, value]) =>
        snap(key.split("/").at(-1)!, value));
    return {docs, size: docs.length};
  }
}
function snap(id: string, value?: Record<string, unknown>) {
  return {id, exists: value !== undefined, data: () => value};
}
class MemoryTx {
  private changes: Array<() => void> = [];
  constructor(private db: MemoryDb) {}
  get(target: MemoryRef | MemoryQuery) {
    return target.get();
  }
  create(ref: MemoryRef, value: Record<string, unknown>) {
    if (this.db.docs.has(ref.path)) throw new Error("already exists");
    this.changes.push(() => this.db.docs.set(ref.path, value));
  }
  set(ref: MemoryRef, value: Record<string, unknown>) {
    this.changes.push(() => this.db.docs.set(ref.path, value));
  }
  update(ref: MemoryRef, patch: Record<string, unknown>) {
    this.changes.push(() => this.db.docs.set(ref.path,
      {...this.db.docs.get(ref.path), ...patch}));
  }
  delete(ref: MemoryRef) {
    this.changes.push(() => this.db.docs.delete(ref.path));
  }
  commit() {
    this.changes.forEach((change) => change());
  }
}

function fixture() {
  const db = new MemoryDb();
  let currentTime = new Date(started);
  let authorized = true;
  const qualification = {policyId: "qual-synthetic", version: "v1",
    rules: [{ruleId: "identity-rule", claimKey: "identity",
      sourceTypes: ["first_party"], confidence: ["high"], minimumCount: 1,
      distinctSignalIds: false, distinctSourceRoots: false, maxAgeDays: 30}]};
  const qualified = {...qualification, policyHash: qualificationPolicyHash(qualification)};
  const policy = parsePolicy({policyId: "intel-synthetic", version: "v1",
    status: "active", promptVersion: "prompt-v1", playbookVersion: "playbook-v1",
    priorityBands: {high: 80, medium: 50}, factors: [
      "a", "b", "c", "d", "e", "f", "g"].map((id, i) => ({id,
      weight: i === 6 ? 16 : 14, claimKeys: ["identity"], maxAgeDays: 30}))});
  db.docs.set("salesSettings/qualificationPolicy", {schemaVersion: 1,
    classification: "sales_private", status: "active", ...qualified});
  db.docs.set("organizerSalesAccounts/org-one", {classification: "sales_private",
    organizerId: "org-one", revision: 2, name: "Example Collective",
    suppressionStatus: "clear", duplicateReviewRequired: false,
    researchStatus: "qualified", qualificationPolicy: {
      policyId: qualified.policyId, version: qualified.version,
      policyHash: qualified.policyHash}});
  db.docs.set("salesContacts/contact-one", {classification: "sales_private",
    contactId: "contact-one", revision: 1});
  db.docs.set(`salesContactRelationships/${salesRelationshipId("org-one", "contact-one")}`,
    {classification: "sales_private", organizerId: "org-one",
      contactId: "contact-one", revision: 3, role: "organizer",
      contactabilityStatus: "draft_reviewed", draftReviewEvidenceId: "contact-evidence"});
  db.docs.set("salesOpportunities/opportunity-one", {classification: "sales_private",
    organizerId: "org-one", opportunityId: "opportunity-one", revision: 4,
    stage: "ready_to_contact", motion: "first_pilot"});
  db.docs.set("salesIntelligencePolicies/current", {schemaVersion: 1,
    classification: "sales_private", policyRecordId: "current",
    ...policy, revision: 1, updatedAt: started, updatedBy: "owner-one"});
  for (const [evidenceId, claimKey, contactId] of [
    ["identity-evidence", "identity", undefined],
    ["observation-evidence", "operation", undefined],
    ["capability-evidence", "operation", undefined],
    ["contact-evidence", "identity", "contact-one"],
  ]) {
    db.docs.set(`salesEvidence/${evidenceId}`, {classification: "sales_private",
      evidenceId, organizerId: "org-one", contactId, claimKey,
      sourceType: "first_party", confidence: "high", sourceRef: "synthetic",
      observedAt: "2026-09-27T10:00:00.000Z", validThrough: null,
      reviewedAt: started, reviewerUid: "owner-one"});
  }
  for (const [clauseId, kind, value, evidenceIds] of [
    ["observation-one", "observation", "Your event uses applications.", ["observation-evidence"]],
    ["capability-one", "capability", "Catch can collect applications for review.", ["capability-evidence"]],
    ["cta-one", "cta", "Would a walkthrough be useful?", []],
  ] as const) {
    db.docs.set(`salesIntelligenceClauses/${clauseId}`, {schemaVersion: 1,
      classification: "sales_private", clauseId, organizerId: "org-one",
      revision: 1, kind, text: value, state: "approved", evidenceIds,
      validUntil: "2026-11-01T00:00:00.000Z", permission: "not_required",
      reviewedAt: started, reviewedBy: "owner-one", updatedAt: started,
      updatedBy: "owner-one"});
  }
  const deps: IntelligenceDeps = {db: db as unknown as FirebaseFirestore.Firestore,
    now: () => currentTime, authorize: async () => {
      if (!authorized) throw new Error("employee revoked");
    }};
  return {db, deps, clock: (iso: string) => {
    currentTime = new Date(iso);
  },
  revoke: () => {
    authorized = false;
  }};
}

// The build post-step copies these exact existing Operations modules to lib.
execFileSync(process.execPath, [path.join(__dirname,
  "../../../../scripts/copy-operations-runtime.cjs")]);

test("real zero-model Operations runner creates one reviewed draft and exact retry", async () => {
  const f = fixture();
  const first = await generateSalesOutreachDraft(f.deps, actor, sampleRequest);
  assert.equal(first.status, "completed");
  assert.equal(first.idempotentReplay, false);
  const again = await generateSalesOutreachDraft(f.deps, actor, sampleRequest);
  assert.deepEqual(again.result, first.result);
  assert.equal(again.idempotentReplay, true);
  assert.equal([...f.db.docs.keys()].filter((key) =>
    key.startsWith("salesOutreachJobs/")).length, 1);
  assert.equal([...f.db.docs.keys()].filter((key) =>
    key.startsWith("salesOutreachDrafts/")).length, 1);
  assert.equal([...f.db.docs.keys()].filter((key) =>
    key.startsWith("salesIntelligenceReceipts/")).length, 1);
  const other: SalesPrincipal = {uid: "employee-two", roles: ["admin"]};
  await assert.rejects(getDraftJob(f.deps, other,
    {requestId: sampleRequest.requestId}), /not found/u);
});

test("expired lease resumes same frozen request; another active claim does not run", async () => {
  const f = fixture();
  const claimed = await claimDraftJob(f.deps, actor, sampleRequest);
  assert.equal(claimed.claimed, true);
  const busy = await generateSalesOutreachDraft(f.deps, actor, sampleRequest);
  assert.equal(busy.status, "running");
  assert.equal(f.db.docs.has(`salesOutreachJobs/${jobIdFor(actor.uid, sampleRequest.requestId)}`), true);
  f.clock("2026-09-28T10:01:01.000Z");
  const resumed = await generateSalesOutreachDraft(f.deps, actor, sampleRequest);
  assert.equal(resumed.status, "completed");
  const job = f.db.docs.get(`salesOutreachJobs/${jobIdFor(actor.uid, sampleRequest.requestId)}`);
  assert.equal(job?.attemptCount, 2);
});

test("crash after draft receipt but before job completion recovers exact artifact", async () => {
  const f = fixture();
  const first = await generateSalesOutreachDraft(f.deps, actor, sampleRequest);
  const key = `salesOutreachJobs/${jobIdFor(actor.uid, sampleRequest.requestId)}`;
  const committed = f.db.docs.get(key)!;
  f.db.docs.set(key, {...committed, status: "running", result: null,
    leaseOwner: "interrupted-worker", leaseUntil: "2026-09-28T10:01:00.000Z"});
  f.clock("2026-09-28T10:01:01.000Z");
  const recovered = await generateSalesOutreachDraft(f.deps, actor, sampleRequest);
  assert.equal(recovered.status, "completed");
  assert.deepEqual(recovered.result, first.result);
  assert.equal([...f.db.docs.keys()].filter((key) =>
    key.startsWith("salesOutreachDrafts/")).length, 1);
  assert.equal([...f.db.docs.keys()].filter((key) =>
    key.startsWith("salesIntelligenceReceipts/")).length, 1);
});

test("current-source drift and revoked employee block freeze, replay and completion", async () => {
  const changed = fixture();
  await claimDraftJob(changed.deps, actor, sampleRequest);
  changed.db.docs.set("salesIntelligenceClauses/capability-one", {
    ...changed.db.docs.get("salesIntelligenceClauses/capability-one"), revision: 2});
  changed.clock("2026-09-28T10:01:01.000Z");
  await assert.rejects(generateSalesOutreachDraft(changed.deps, actor,
    sampleRequest), /sources changed/u);
  assert.equal([...changed.db.docs.keys()].some((key) =>
    key.startsWith("salesOutreachDrafts/")), false);
  const evidenceDrift = fixture();
  await claimDraftJob(evidenceDrift.deps, actor, sampleRequest);
  evidenceDrift.db.docs.set("salesEvidence/identity-evidence", {
    ...evidenceDrift.db.docs.get("salesEvidence/identity-evidence"),
    sourceRef: "synthetic-corrected"});
  evidenceDrift.clock("2026-09-28T10:01:01.000Z");
  await assert.rejects(generateSalesOutreachDraft(evidenceDrift.deps, actor,
    sampleRequest), /sources changed/u);
  const revoked = fixture();
  await claimDraftJob(revoked.deps, actor, sampleRequest);
  revoked.revoke();
  await assert.rejects(generateSalesOutreachDraft(revoked.deps, actor,
    sampleRequest), /employee revoked/u);
  assert.equal([...revoked.db.docs.keys()].some((key) =>
    key.startsWith("salesOutreachDrafts/")), false);
});

function partnerFixture() {
  const f = fixture();
  f.db.docs.set("organizers/org-one", {name: "Synthetic", appVisibility: "hidden",
    claim: {state: "unclaimed"}, publicPage: {publicationStatus: "draft"}});
  f.db.docs.set("salesPartnerMemberships/partner-one", seededRecord("salesPartnerMemberships/partner-one", {schemaVersion: 1,
    classification: "sales_private", uid: "partner-one", status: "active",
    termsVersion: PARTNER_TERMS_VERSION, expiresAt: "2026-11-01T00:00:00.000Z"}));
  f.db.docs.set("salesPartnerAssignments/org-one", seededRecord("salesPartnerAssignments/org-one", {schemaVersion: 1,
    classification: "sales_private", organizerId: "org-one", partnerUid: "partner-one",
    revision: 2, status: "accepted", expiresAt: "2026-11-01T00:00:00.000Z"}));
  const principal = {uid: "partner-one", roles: []};
  const deps: PartnerDeps = {db: f.deps.db, now: f.deps.now,
    checkAuth: async (current, employee) => {
      assert.equal(employee, false); assert.deepEqual(current.roles, []);
    }};
  return {...f, principal, partnerDeps: deps};
}

test("partner source composition shares qualification gates without borrowing employee roles", async () => {
  const f = partnerFixture();
  const result = await buildPartnerOutreachInput(f.partnerDeps, f.principal, sampleRequest.sourceRequest, 2);
  assert.equal(result.sendAuthority, false);
  assert.equal((result.bundle as {priorInteraction: unknown}).priorInteraction, null);
  await assert.rejects(buildOutreachInput(f.deps, f.principal, sampleRequest.sourceRequest),
    {code: "permission-denied"});
  await assert.rejects(buildPartnerOutreachInput(f.partnerDeps,
    {uid: "other-partner", roles: []}, sampleRequest.sourceRequest, 2), {code: "permission-denied"});
  f.db.docs.set("organizerSalesAccounts/org-one", {...f.db.docs.get("organizerSalesAccounts/org-one"),
    researchStatus: "new"});
  await assert.rejects(buildPartnerOutreachInput(f.partnerDeps, f.principal, sampleRequest.sourceRequest, 2),
    {code: "failed-precondition"});
});

test("partner source hashes bind current assignment generation and reject stale access during reads", async () => {
  const f = partnerFixture();
  const before = await buildPartnerOutreachInput(f.partnerDeps, f.principal, sampleRequest.sourceRequest, 2);
  f.db.docs.set("salesPartnerAssignments/org-one", {...f.db.docs.get("salesPartnerAssignments/org-one"), revision: 3});
  await assert.rejects(buildPartnerOutreachInput(f.partnerDeps, f.principal, sampleRequest.sourceRequest, 2),
    {code: "aborted"});
  const after = await buildPartnerOutreachInput(f.partnerDeps, f.principal, sampleRequest.sourceRequest, 3);
  assert.notEqual(before.sourceHash, after.sourceHash);
  let checks = 0;
  f.partnerDeps.checkAuth = async () => {
    if (++checks === 2) {
      f.db.docs.set("salesPartnerMemberships/partner-one",
        {...f.db.docs.get("salesPartnerMemberships/partner-one"), status: "revoked"});
    }
  };
  await assert.rejects(buildPartnerOutreachInput(f.partnerDeps, f.principal, sampleRequest.sourceRequest, 3),
    {code: "permission-denied"});
});

test("partner follow-up rejects staff notes and consumes only own manual interaction", async () => {
  const f = partnerFixture();
  const row = {classification: "sales_private", organizerId: "org-one",
    opportunityId: "opportunity-one", actorUid: "employee-one", note: "Private staff note",
    type: "outreach_sent_manual", outcome: "actor_attested_sent", providerConfirmed: false};
  f.db.docs.set("salesActivities/prior-one", row);
  const source = {...sampleRequest.sourceRequest, purpose: "follow_up", priorActivityId: "prior-one"};
  await assert.rejects(buildPartnerOutreachInput(f.partnerDeps, f.principal, source, 2),
    {code: "permission-denied"});
  f.db.docs.set("salesActivities/prior-one", {...row, actorUid: f.principal.uid, note: "Own manually recorded context"});
  const result = await buildPartnerOutreachInput(f.partnerDeps, f.principal, source, 2);
  assert.equal((result.bundle as {priorInteraction: {summary: string}}).priorInteraction.summary,
    "Own manually recorded context");
  assert.ok(!JSON.stringify(result).includes("Private staff note"));
});

test("identical employee and replacement-partner renderings retain separate scoped identities", async () => {
  const f = partnerFixture();
  await generateSalesOutreachDraft(f.deps, actor, sampleRequest);
  const employeeDraft = [...f.db.docs.entries()].find(([key]) => key.startsWith("salesOutreachDrafts/"))![1];
  const rendered = employeeDraft.draft;
  const request = sampleRequest.sourceRequest as DraftRequest;
  const source = await buildPartnerOutreachInput(f.partnerDeps, f.principal, request, 2);
  const first = await recordPartnerOperationsDraft(f.partnerDeps, f.principal, "partner-first",
    request, 2, source.bundle as Record<string, unknown>, source.sourceHash as string, rendered);
  assert.notEqual(first.draftId, employeeDraft.draftId);
  assert.deepEqual(await recordPartnerOperationsDraft(f.partnerDeps, f.principal, "partner-first",
    request, 2, source.bundle as Record<string, unknown>, source.sourceHash as string, rendered), first);
  f.db.docs.set("salesPartnerAssignments/org-one", {...f.db.docs.get("salesPartnerAssignments/org-one"), revision: 3});
  const newer = await buildPartnerOutreachInput(f.partnerDeps, f.principal, request, 3);
  const second = await recordPartnerOperationsDraft(f.partnerDeps, f.principal, "partner-next",
    request, 3, newer.bundle as Record<string, unknown>, newer.sourceHash as string, rendered);
  assert.notEqual(second.draftId, first.draftId);
  const replacement = {uid: "partner-two", roles: []};
  f.db.docs.set("salesPartnerMemberships/partner-two", {...f.db.docs.get("salesPartnerMemberships/partner-one"), uid: replacement.uid});
  f.db.docs.set("salesPartnerAssignments/org-one", {...f.db.docs.get("salesPartnerAssignments/org-one"), partnerUid: replacement.uid});
  const changed = await buildPartnerOutreachInput(f.partnerDeps, replacement, request, 3);
  const third = await recordPartnerOperationsDraft(f.partnerDeps, replacement, "partner-replaced",
    request, 3, changed.bundle as Record<string, unknown>, changed.sourceHash as string, rendered);
  assert.notEqual(third.draftId, second.draftId);
  assert.equal([...f.db.docs.keys()].filter((key) => key.startsWith("salesOutreachDrafts/")).length, 4);
});

test("participant review and copy require own current artifact on fresh calls and exact replay", async () => {
  const f = partnerFixture();
  await generateSalesOutreachDraft(f.deps, actor, sampleRequest);
  const employeeDraft = [...f.db.docs.entries()].find(([key]) => key.startsWith("salesOutreachDrafts/"))![1];
  const request = sampleRequest.sourceRequest as DraftRequest;
  const source = await buildPartnerOutreachInput(f.partnerDeps, f.principal, request, 2);
  const saved = await recordPartnerOperationsDraft(f.partnerDeps, f.principal, "partner-draft",
    request, 2, source.bundle as Record<string, unknown>, source.sourceHash as string, employeeDraft.draft);
  const target = {organizerId: "org-one", draftId: saved.draftId, expectedAssignmentRevision: 2};
  const expectedContentHash = saved.draft.contentHash;
  const copy = {...target, requestId: "copy-own", expectedContentHash};
  await assert.rejects(copyPartnerOutreachDraft(f.partnerDeps, f.principal, copy), {code: "failed-precondition"});
  const review = {...target, requestId: "review-own", expectedContentHash,
    factualValidity: "verified", tone: "approved", channelReadiness: "manual_copy_only"};
  const reviewed = await reviewPartnerOutreachDraft(f.partnerDeps, f.principal, review);
  assert.equal(reviewed.capabilityApprovalAuthority, false);
  assert.deepEqual(await reviewPartnerOutreachDraft(f.partnerDeps, f.principal, review), reviewed);
  const copied = await copyPartnerOutreachDraft(f.partnerDeps, f.principal, copy);
  assert.equal(copied.sendAuthority, false); assert.equal(copied.providerConfirmed, false);
  assert.deepEqual(await copyPartnerOutreachDraft(f.partnerDeps, f.principal, copy), copied);
  const own = await getPartnerOutreachDraft(f.partnerDeps, f.principal, target);
  assert.ok(!("reviewedBy" in own));
  await assert.rejects(getPartnerOutreachDraft(f.partnerDeps, f.principal,
    {...target, draftId: employeeDraft.draftId}), {code: "permission-denied"});
  f.db.docs.set(`salesOutreachDrafts/${saved.draftId}`, {...f.db.docs.get(`salesOutreachDrafts/${saved.draftId}`), status: "pending_review"});
  await assert.rejects(copyPartnerOutreachDraft(f.partnerDeps, f.principal, copy), {code: "failed-precondition"});
  await assert.rejects(reviewPartnerOutreachDraft(f.partnerDeps, f.principal, review), {code: "failed-precondition"});
});

test("participant draft reads and reviewed replays reject persisted prose and identity edits", async () => {
  const f = partnerFixture();
  const completed = await generatePartnerOutreachDraft(f.partnerDeps, f.principal,
    {...sampleRequest, expectedAssignmentRevision: 2});
  const draftId = String((completed.result as {draftId: string}).draftId);
  const path = `salesOutreachDrafts/${draftId}`;
  const original = f.db.docs.get(path)!;
  const draft = original.draft as Record<string, unknown>;
  const target = {organizerId: "org-one", draftId, expectedAssignmentRevision: 2};
  const review = {...target, requestId: "integrity-review", expectedContentHash: draft.contentHash,
    factualValidity: "verified", tone: "approved", channelReadiness: "manual_copy_only"};
  const copy = {...target, requestId: "integrity-copy", expectedContentHash: draft.contentHash};
  await reviewPartnerOutreachDraft(f.partnerDeps, f.principal, review);
  await copyPartnerOutreachDraft(f.partnerDeps, f.principal, copy);
  const reviewed = f.db.docs.get(path)!;
  for (const change of [{text: "Unreviewed relationship proof"}, {subject: "Unreviewed subject"},
    {contactId: "foreign-contact"}, {opportunityId: "foreign-opportunity"},
    {sentences: [{text: "Unreviewed proof", kind: "reference", sourceIds: ["reference-foreign"]}]}]) {
    f.db.docs.set(path, {...reviewed, draft: {...draft, ...change}});
    await assert.rejects(getPartnerOutreachDraft(f.partnerDeps, f.principal, target), {code: "failed-precondition"});
    await assert.rejects(reviewPartnerOutreachDraft(f.partnerDeps, f.principal, review), {code: "failed-precondition"});
    await assert.rejects(copyPartnerOutreachDraft(f.partnerDeps, f.principal, copy), {code: "failed-precondition"});
    await assert.rejects(generatePartnerOutreachDraft(f.partnerDeps, f.principal,
      {...sampleRequest, expectedAssignmentRevision: 2}), {code: "failed-precondition"});
    await assert.rejects(getPartnerDraftJob(f.partnerDeps, f.principal,
      {organizerId: "org-one", expectedAssignmentRevision: 2, requestId: sampleRequest.requestId}), {code: "failed-precondition"});
  }
  f.db.docs.set(path, reviewed);
  assert.equal((await getPartnerOutreachDraft(f.partnerDeps, f.principal, target)).status, "approved");
});


const partnerJobRequest = {...sampleRequest, expectedAssignmentRevision: 2};
const partnerJobRead = {requestId: sampleRequest.requestId, organizerId: "org-one", expectedAssignmentRevision: 2};
async function participantJobWithResult() {
  const f = partnerFixture();
  const claimed = await claimPartnerDraftJob(f.partnerDeps, f.principal, partnerJobRequest);
  await generateSalesOutreachDraft(f.deps, actor, sampleRequest);
  const employeeDraft = [...f.db.docs.entries()].find(([key]) => key.startsWith("salesOutreachDrafts/"))![1];
  const saved = await recordPartnerOperationsDraft(f.partnerDeps, f.principal, sampleRequest.requestId,
    sampleRequest.sourceRequest as DraftRequest, 2, claimed.job.frozenBundle, claimed.job.sourceHash, employeeDraft.draft);
  return {...f, job: claimed.job, saved};
}

test("participant job claims require own accepted assignment and preserve actor roles", async () => {
  const f = partnerFixture();
  const first = await claimPartnerDraftJob(f.partnerDeps, f.principal, partnerJobRequest);
  assert.equal(first.claimed, true);
  assert.deepEqual(first.job.participantScope, {partnerUid: f.principal.uid, assignmentRevision: 2});
  const busy = await claimPartnerDraftJob(f.partnerDeps, f.principal, partnerJobRequest);
  assert.equal(busy.claimed, false); assert.equal(busy.job.attemptCount, 1);
  await assert.rejects(claimPartnerDraftJob(f.partnerDeps, {uid: "other-partner", roles: []}, partnerJobRequest), {code: "permission-denied"});
  await assert.rejects(getPartnerDraftJob(f.partnerDeps, f.principal, {...partnerJobRead, expectedAssignmentRevision: 3}), {code: "aborted"});
  f.db.docs.set("salesPartnerAssignments/org-one", {...f.db.docs.get("salesPartnerAssignments/org-one"), status: "revoked"});
  await assert.rejects(claimPartnerDraftJob(f.partnerDeps, f.principal, partnerJobRequest), {code: "permission-denied"});
  await assert.rejects(getPartnerDraftJob(f.partnerDeps, f.principal, partnerJobRead), {code: "permission-denied"});
});

test("participant job retries exhaust bounded attempts without renewing the frozen job deadline", async () => {
  const f = partnerFixture();
  const first = await claimPartnerDraftJob(f.partnerDeps, f.principal, partnerJobRequest);
  for (const at of ["2026-09-28T10:01:01.000Z", "2026-09-28T10:02:02.000Z"]) {
    f.clock(at); const next = await claimPartnerDraftJob(f.partnerDeps, f.principal, partnerJobRequest);
    assert.equal(next.claimed, true); assert.equal(next.job.expiresAt, first.job.expiresAt);
    assert.deepEqual(next.job.frozenBundle, first.job.frozenBundle);
  }
  f.clock("2026-09-28T10:03:03.000Z");
  await assert.rejects(claimPartnerDraftJob(f.partnerDeps, f.principal, partnerJobRequest), {code: "resource-exhausted"});
  assert.equal(f.db.docs.get(`salesOutreachJobs/${first.job.jobId}`)?.attemptCount, 3);
  assert.equal([...f.db.docs.keys()].some((key) => key.startsWith("salesOutreachDrafts/")), false);
});

test("participant completed claim and status replay reject deleted, foreign or edited artifacts", async () => {
  const f = await participantJobWithResult();
  const finished = await completePartnerDraftJob(f.partnerDeps, f.principal, f.job, f.saved);
  const again = await claimPartnerDraftJob(f.partnerDeps, f.principal, partnerJobRequest);
  assert.equal(again.claimed, false); assert.deepEqual(again.job.result, finished.result);
  const key = `salesOutreachDrafts/${f.saved.draftId}`;
  const stored = f.db.docs.get(key)!;
  for (const replacement of [null, {...stored, createdBy: "other-partner"},
    {...stored, draft: {...stored.draft as Record<string, unknown>, contentHash: "a".repeat(64)}}]) {
    if (replacement) f.db.docs.set(key, replacement); else f.db.docs.delete(key);
    await assert.rejects(claimPartnerDraftJob(f.partnerDeps, f.principal, partnerJobRequest), {code: "failed-precondition"});
    await assert.rejects(getPartnerDraftJob(f.partnerDeps, f.principal, partnerJobRead), {code: "failed-precondition"});
    f.db.docs.set(key, stored);
  }
  f.db.docs.set("salesIntelligenceClauses/capability-one", {...f.db.docs.get("salesIntelligenceClauses/capability-one"), revision: 2});
  await assert.rejects(claimPartnerDraftJob(f.partnerDeps, f.principal, partnerJobRequest), {code: "aborted"});
  await assert.rejects(getPartnerDraftJob(f.partnerDeps, f.principal, partnerJobRead), {code: "aborted"});
});

test("participant completion rechecks lease expiry after awaited final authorization", async () => {
  const f = await participantJobWithResult();
  const key = `salesOutreachDrafts/${f.saved.draftId}`;
  const originalGet = f.db.docs.get.bind(f.db.docs);
  let readArtifact = false;
  f.db.docs.get = (path) => {
    if (path === key) readArtifact = true; return originalGet(path);
  };
  const auth = f.partnerDeps.checkAuth;
  f.partnerDeps.checkAuth = async (...args) => {
    await auth(...args);
    if (readArtifact) {
      await Promise.resolve(); f.clock("2026-09-28T10:01:01.000Z");
    }
  };
  await assert.rejects(completePartnerDraftJob(f.partnerDeps, f.principal, f.job, f.saved), {code: "aborted"});
  assert.equal(f.db.docs.get(`salesOutreachJobs/${f.job.jobId}`)?.status, "running");
});

test("participant transaction retry rechecks a revoked assignment and commits no initial claim", async () => {
  const f = partnerFixture();
  f.db.runTransaction = async <T>(callback: (tx: MemoryTx) => Promise<T>): Promise<T> => {
    await callback(new MemoryTx(f.db)); // First attempt is deliberately discarded.
    f.db.docs.set("salesPartnerAssignments/org-one", {...f.db.docs.get("salesPartnerAssignments/org-one"), status: "revoked"});
    const retry = new MemoryTx(f.db); const result = await callback(retry); retry.commit(); return result;
  };
  await assert.rejects(claimPartnerDraftJob(f.partnerDeps, f.principal, partnerJobRequest), {code: "permission-denied"});
  assert.equal([...f.db.docs.keys()].some((key) => key.startsWith("salesOutreachJobs/")), false);
});


test("actual partner runs the shared zero-model workflow with one own result and interrupted replay", async () => {
  const f = partnerFixture();
  const first = await generatePartnerOutreachDraft(f.partnerDeps, f.principal, partnerJobRequest);
  assert.equal(first.status, "completed"); assert.equal(first.idempotentReplay, false);
  const again = await generatePartnerOutreachDraft(f.partnerDeps, f.principal, partnerJobRequest);
  assert.deepEqual(again.result, first.result); assert.equal(again.idempotentReplay, true);
  const key = `salesOutreachJobs/${jobIdFor(f.principal.uid, sampleRequest.requestId)}`;
  const committed = f.db.docs.get(key)!;
  f.db.docs.set(key, {...committed, status: "running", result: null,
    leaseOwner: "interrupted-partner-worker", leaseUntil: "2026-09-28T10:01:00.000Z"});
  f.clock("2026-09-28T10:01:01.000Z");
  const recovered = await generatePartnerOutreachDraft(f.partnerDeps, f.principal, partnerJobRequest);
  assert.deepEqual(recovered.result, first.result);
  assert.equal([...f.db.docs.keys()].filter((path) => path.startsWith("salesOutreachDrafts/")).length, 1);
  const row = [...f.db.docs.entries()].find(([path]) => path.startsWith("salesOutreachDrafts/"))![1];
  assert.equal(row.createdBy, f.principal.uid); assert.equal(row.status, "pending_review");
  assert.equal((row.draft as {sendAuthority: boolean}).sendAuthority, false);
});


test("partner preparation callable payloads reject identity, provider, send and malformed source parameters", () => {
  const target = {organizerId: "org-one", expectedAssignmentRevision: 2, draftId: "draft-own"};
  const rows: Array<[import("ajv").ValidateFunction, Record<string, unknown>]> = [
    [validateGenerateSalesPartnerOutreachCallablePayload, partnerJobRequest],
    [validateGetSalesPartnerOutreachJobCallablePayload, partnerJobRead],
    [validateGetSalesPartnerOutreachDraftCallablePayload, target],
    [validateReviewSalesPartnerOutreachDraftCallablePayload, {...target, requestId: "review-own", expectedContentHash: "a".repeat(64), factualValidity: "verified", tone: "approved", channelReadiness: "manual_copy_only"}],
    [validateCopySalesPartnerOutreachDraftCallablePayload, {...target, requestId: "copy-own", expectedContentHash: "a".repeat(64)}],
    [validateRecordSalesPartnerManualSendCallablePayload, {...target, requestId: "manual-own", expectedContentHash: "a".repeat(64), channel: "email", occurredAt: started, attestation: "i_manually_sent_this_reviewed_draft"}],
    [validateGetSalesPartnerPreparationCallablePayload, {organizerId: target.organizerId, expectedAssignmentRevision: target.expectedAssignmentRevision}],
  ];
  for (const [validator, data] of rows) {
    assert.equal(validator(data), true);
    for (const field of ["actorUid", "apiKey", "send", "providerConfirmed", "publicationAuthority"]) {
      assert.throws(() => validateCallableWithAjv({data: {...data, [field]: true}} as CallableRequest<unknown>, validator), {code: "invalid-argument"});
    }
    assert.equal(validator({...data, expectedAssignmentRevision: 0}), false);
  }
  assert.equal(validateGenerateSalesPartnerOutreachCallablePayload({...partnerJobRequest,
    sourceRequest: {...sampleRequest.sourceRequest, prose: "Unreviewed proof"}}), false);
  assert.equal(validateGenerateSalesPartnerOutreachCallablePayload({...partnerJobRequest,
    sourceRequest: {...sampleRequest.sourceRequest, observationIds: Array(13).fill("observation-one")}}), false);
});

test("partner callable Auth resolution rejects disabled, revoked, missing and malformed sessions", async () => {
  const authTime = Math.floor(Date.parse(started) / 1000);
  const request = {data: {}, auth: {uid: "partner-one", token: {auth_time: authTime}}} as unknown as CallableRequest<unknown>;
  const user = {uid: "partner-one", disabled: false, customClaims: {}, tokensValidAfterTime: started} as unknown as import("firebase-admin").auth.UserRecord;
  assert.deepEqual(await currentPartnerActor(request, async () => user), {uid: "partner-one", roles: []});
  await assert.rejects(currentPartnerActor(request, async () => ({...user, disabled: true, toJSON: () => ({})})), {code: "permission-denied"});
  await assert.rejects(currentPartnerActor(request, async () => ({...user, tokensValidAfterTime: "2026-09-28T10:00:01.000Z", toJSON: () => ({})})), {code: "permission-denied"});
  await assert.rejects(currentPartnerActor({...request, auth: {...request.auth!, token: {...request.auth!.token, auth_time: "stale"}}} as unknown as CallableRequest<unknown>, async () => user), {code: "permission-denied"});
  await assert.rejects(currentPartnerActor(request, async () => {
    throw new Error("deleted Auth user");
  }), /deleted Auth user/u);
});

async function manualSendFixture(approve = true) {
  const f = partnerFixture();
  f.db.docs.set("salesPartnerAssignments/org-one", {...f.db.docs.get("salesPartnerAssignments/org-one"), channel: "email"});
  const generated = await generatePartnerOutreachDraft(f.partnerDeps, f.principal, partnerJobRequest);
  const draftId = String((generated.result as {draftId: string}).draftId);
  const stored = f.db.docs.get(`salesOutreachDrafts/${draftId}`)!;
  const draft = stored.draft as Record<string, unknown>;
  const target = {organizerId: "org-one", draftId, expectedAssignmentRevision: 2, expectedContentHash: draft.contentHash};
  if (approve) {
    await reviewPartnerOutreachDraft(f.partnerDeps, f.principal, {...target,
      requestId: "manual-review", factualValidity: "verified", tone: "approved", channelReadiness: "manual_copy_only"});
  }
  return {...f, target, payload: {...target, requestId: "manual-send", channel: "email",
    occurredAt: started, attestation: "i_manually_sent_this_reviewed_draft"}};
}

test("partner manual-send records only a truthful attestation once and supports exact recovery", async () => {
  const f = await manualSendFixture();
  const first = await recordPartnerManualSend(f.partnerDeps, f.principal, f.payload);
  assert.equal(first.outcome, "actor_attested_sent");
  assert.equal(first.providerConfirmed, false); assert.equal(first.sendAuthority, false);
  assert.deepEqual(await recordPartnerManualSend(f.partnerDeps, f.principal, f.payload), first);
  assert.deepEqual(await recordPartnerManualSend(f.partnerDeps, f.principal,
    {...f.payload, requestId: "another-exact-manual"}), first);
  const activities = [...f.db.docs.entries()].filter(([key]) => key.startsWith("salesActivities/"));
  assert.equal(activities.length, 1); assert.equal(activities[0][1].actorUid, f.principal.uid);
  assert.equal(validateSalesActivityDocument(activities[0][1]), true);
  f.clock("2026-09-28T10:01:00.000Z");
  await assert.rejects(recordPartnerManualSend(f.partnerDeps, f.principal,
    {...f.payload, requestId: "different-manual", occurredAt: "2026-09-28T10:00:30.000Z"}), {code: "already-exists"});
});

test("partner manual-send rejects unreviewed, wrong channel, time, content and foreign actor", async () => {
  const pending = await manualSendFixture(false);
  await assert.rejects(recordPartnerManualSend(pending.partnerDeps, pending.principal, pending.payload), {code: "failed-precondition"});
  const f = await manualSendFixture();
  await assert.rejects(recordPartnerManualSend(f.partnerDeps, f.principal,
    {...f.payload, attestation: "provider_sent"}), {code: "invalid-argument"});
  await assert.rejects(recordPartnerManualSend(f.partnerDeps, f.principal,
    {...f.payload, channel: "whatsapp"}), {code: "failed-precondition"});
  await assert.rejects(recordPartnerManualSend(f.partnerDeps, f.principal,
    {...f.payload, occurredAt: "2026-09-28T09:59:59.000Z"}), {code: "failed-precondition"});
  await assert.rejects(recordPartnerManualSend(f.partnerDeps, f.principal,
    {...f.payload, occurredAt: "2026-09-28T10:00:01.000Z"}), {code: "invalid-argument"});
  await assert.rejects(recordPartnerManualSend(f.partnerDeps, {uid: "other-partner", roles: []}, f.payload), {code: "permission-denied"});
  const path = `salesOutreachDrafts/${f.target.draftId}`;
  const stored = f.db.docs.get(path)!;
  f.db.docs.set(path, {...stored, draft: {...stored.draft as object, text: "Fabricated proof"}});
  await assert.rejects(recordPartnerManualSend(f.partnerDeps, f.principal, f.payload), {code: "failed-precondition"});
  assert.equal([...f.db.docs.keys()].filter((key) => key.startsWith("salesActivities/")).length, 0);
});

test("manual-send replay rechecks source, assignment and immutable own activity", async () => {
  const f = await manualSendFixture();
  const saved = await recordPartnerManualSend(f.partnerDeps, f.principal, f.payload);
  const activityPath = `salesActivities/${saved.activityId}`;
  const activity = f.db.docs.get(activityPath)!;
  f.db.docs.set(activityPath, {...activity, actorUid: "employee-one"});
  await assert.rejects(recordPartnerManualSend(f.partnerDeps, f.principal, f.payload), {code: "failed-precondition"});
  f.db.docs.set(activityPath, activity);
  f.db.docs.set("salesIntelligenceClauses/capability-one", {...f.db.docs.get("salesIntelligenceClauses/capability-one"), revision: 2});
  await assert.rejects(recordPartnerManualSend(f.partnerDeps, f.principal, f.payload), {code: "aborted"});
  f.db.docs.set("salesPartnerAssignments/org-one", {...f.db.docs.get("salesPartnerAssignments/org-one"), status: "revoked"});
  await assert.rejects(recordPartnerManualSend(f.partnerDeps, f.principal, f.payload), {code: "permission-denied"});
});

test("manual-send transaction retry rechecks revoked access without committing its first attempt", async () => {
  const f = await manualSendFixture();
  const receiptsBefore = [...f.db.docs.keys()].filter((key) => key.startsWith("salesIntelligenceReceipts/")).length;
  f.db.runTransaction = async <T>(callback: (tx: MemoryTx) => Promise<T>): Promise<T> => {
    await callback(new MemoryTx(f.db));
    f.db.docs.set("salesPartnerAssignments/org-one", {...f.db.docs.get("salesPartnerAssignments/org-one"), status: "revoked"});
    const retry = new MemoryTx(f.db); const result = await callback(retry); retry.commit(); return result;
  };
  await assert.rejects(recordPartnerManualSend(f.partnerDeps, f.principal, f.payload), {code: "permission-denied"});
  assert.equal([...f.db.docs.keys()].filter((key) => key.startsWith("salesActivities/")).length, 0);
  assert.equal([...f.db.docs.keys()].filter((key) => key.startsWith("salesIntelligenceReceipts/")).length, receiptsBefore);
});

function preparationFixture() {
  const f = partnerFixture();
  const relationshipPath = `salesContactRelationships/${salesRelationshipId("org-one", "contact-one")}`;
  f.db.docs.set(relationshipPath, {...f.db.docs.get(relationshipPath),
    relationshipId: salesRelationshipId("org-one", "contact-one"), endpoints: [{value: "private@example.test"}],
    contactabilityReason: "Private employee assessment", updatedBy: "staff-private-uid"});
  f.db.docs.set("salesContacts/contact-one", {...f.db.docs.get("salesContacts/contact-one"), displayName: "Synthetic contact"});
  f.db.docs.set("organizerSalesAccounts/org-one", {...f.db.docs.get("organizerSalesAccounts/org-one"), summary: "Private staff summary"});
  return {...f, target: {organizerId: "org-one", expectedAssignmentRevision: 2},
    owner: {uid: "owner-one", roles: ["adminOwner"]}};
}

test("preparation keeps private evidence, staff context and contact endpoints outside partner projection", async () => {
  const f = preparationFixture();
  f.db.docs.set("salesEvidence/observation-evidence", {...f.db.docs.get("salesEvidence/observation-evidence"),
    sourceRef: "https://private.example.test/contract?signature=SECRET", excerpt: "Confidential first-party contract"});
  const result = await getPartnerPreparation(f.partnerDeps, f.principal, f.target);
  const clauses = result.clauses as Array<{evidence: unknown[]}>;
  assert.equal(clauses.length, 3); assert.ok(clauses.every((row) => row.evidence.length === 0));
  for (const secret of ["SECRET", "Confidential", "Private staff", "Private employee", "private@example", "staff-private-uid", "owner-one"]) {
    assert.ok(!JSON.stringify(result).includes(secret));
  }
  const ajv = new Ajv({strict: false}); addFormats(ajv);
  const validate = ajv.compile(JSON.parse(readFileSync(path.resolve(__dirname,
    "../../../../../contracts/callable_responses/get_sales_partner_preparation_response.schema.json"), "utf8")));
  assert.equal(validate(result), true, JSON.stringify(validate.errors));
  await assert.rejects(getPartnerPreparation(f.partnerDeps, {uid: "other-partner", roles: []}, f.target), {code: "permission-denied"});
  await assert.rejects(getPartnerPreparation(f.partnerDeps, f.principal,
    {...f.target, expectedAssignmentRevision: 3}), {code: "aborted"});
});

test("only explicit owner-reviewed exact public citations reach assigned partners", async () => {
  const f = preparationFixture();
  const clausePath = "salesIntelligenceClauses/observation-one";
  const sourcePath = "salesEvidence/observation-evidence";
  f.db.docs.set(clausePath, {...f.db.docs.get(clausePath), state: "draft"});
  f.db.docs.set(sourcePath, {...f.db.docs.get(sourcePath), sourceType: "public_web",
    sourceRef: "https://public.example.test/events", excerpt: "Public applications page"});
  const catalog = await getIntelligenceCatalog(f.deps, f.owner, {organizerId: "org-one"});
  const clause = (catalog.clauses as Array<{clauseId: string; partnerCitationOptions: Array<{evidenceId: string; sourceHash: string}>}>).find((row) => row.clauseId === "observation-one")!;
  const grant = clause.partnerCitationOptions[0]; assert.ok(grant);
  assert.equal(validateAdminGetSalesIntelligenceCatalogResponse(catalog), true,
    JSON.stringify(validateAdminGetSalesIntelligenceCatalogResponse.errors));
  const invalidCatalog = structuredClone(catalog);
  const invalidClause = (invalidCatalog.clauses as Array<{partnerCitationOptions: Array<Record<string, unknown>>}>).find((row) => row.partnerCitationOptions.length)!;
  invalidClause.partnerCitationOptions[0].staffNote = "must not cross the response boundary";
  assert.equal(validateAdminGetSalesIntelligenceCatalogResponse(invalidCatalog), false);
  const review = {requestId: "public-citation-review", clauseId: "observation-one", expectedRevision: 1,
    decision: "approve", partnerCitations: [{evidenceId: grant.evidenceId, sourceHash: grant.sourceHash}]};
  await assert.rejects(reviewIntelligenceClause(f.deps, actor, review), {code: "permission-denied"});
  await reviewIntelligenceClause(f.deps, f.owner, review);
  const result = await getPartnerPreparation(f.partnerDeps, f.principal, f.target);
  const observation = (result.clauses as Array<{clauseId: string; evidence: Array<{sourceRef: string; excerpt: string}>}>).find((row) => row.clauseId === "observation-one")!;
  assert.equal(observation.evidence.length, 1); assert.equal(observation.evidence[0].excerpt, "Public applications page");
  assert.ok(!JSON.stringify(result).includes("reviewedBy"));
  f.db.docs.set(sourcePath, {...f.db.docs.get(sourcePath), excerpt: "Changed unreviewed source text"});
  const changed = await getPartnerPreparation(f.partnerDeps, f.principal, f.target);
  assert.equal((changed.clauses as Array<{clauseId: string; evidence: unknown[]}>).find((row) => row.clauseId === "observation-one")!.evidence.length, 0);
});

test("citation approval rejects confidential provenance, token URLs and changed source fingerprints", async () => {
  for (const source of [{sourceType: "first_party", sourceRef: "https://private.example.test/doc"},
    {sourceType: "public_web", sourceRef: "https://public.example.test/doc?token=SECRET"},
    {sourceType: "public_web", sourceRef: "https://public.example.test/doc"}]) {
    const f = preparationFixture();
    f.db.docs.set("salesIntelligenceClauses/observation-one", {...f.db.docs.get("salesIntelligenceClauses/observation-one"), state: "draft"});
    f.db.docs.set("salesEvidence/observation-evidence", {...f.db.docs.get("salesEvidence/observation-evidence"), ...source, excerpt: "Original source"});
    await assert.rejects(reviewIntelligenceClause(f.deps, f.owner, {requestId: "reject-citation-review", clauseId: "observation-one",
      expectedRevision: 1, decision: "approve", partnerCitations: [{evidenceId: "observation-evidence", sourceHash: "a".repeat(64)}]}),
    {code: source.sourceType === "first_party" || source.sourceRef.includes("?") ? "failed-precondition" : "aborted"});
    assert.equal(f.db.docs.get("salesIntelligenceClauses/observation-one")?.state, "draft");
    assert.equal([...f.db.docs.keys()].filter((key) => key.startsWith("salesIntelligenceReceipts/")).length, 0);
  }
});

test("preparation drops evidence and contacts expiring during final authorization and denies revoked retries", async () => {
  const f = preparationFixture();
  for (const key of ["salesEvidence/observation-evidence", "salesEvidence/contact-evidence"]) {
    f.db.docs.set(key, {...f.db.docs.get(key), validThrough: "2026-09-28T10:00:01.000Z"});
  }
  const originalGet = f.db.docs.get.bind(f.db.docs); let contactRead = false;
  f.db.docs.get = (key) => {
    if (key === "salesContacts/contact-one") contactRead = true; return originalGet(key);
  };
  const auth = f.partnerDeps.checkAuth;
  f.partnerDeps.checkAuth = async (...args) => {
    await auth(...args); if (contactRead) f.clock("2026-09-28T10:00:02.000Z");
  };
  const result = await getPartnerPreparation(f.partnerDeps, f.principal, f.target);
  assert.equal((result.contacts as unknown[]).length, 0);
  assert.ok(!(result.clauses as Array<{clauseId: string}>).some((row) => row.clauseId === "observation-one"));
  const retry = preparationFixture();
  retry.db.runTransaction = async <T>(callback: (tx: MemoryTx) => Promise<T>): Promise<T> => {
    await callback(new MemoryTx(retry.db));
    retry.db.docs.set("salesPartnerAssignments/org-one", {...retry.db.docs.get("salesPartnerAssignments/org-one"), status: "revoked"});
    const tx = new MemoryTx(retry.db); const value = await callback(tx); tx.commit(); return value;
  };
  await assert.rejects(getPartnerPreparation(retry.partnerDeps, retry.principal, retry.target), {code: "permission-denied"});
});

test("an employee-approved draft enters the outreach queue; a partner's does not", async () => {
  const f = partnerFixture();
  await generateSalesOutreachDraft(f.deps, actor, sampleRequest);
  const [, stored] = [...f.db.docs.entries()].find(([key]) => key.startsWith("salesOutreachDrafts/"))!;
  const draftId = stored.draftId as string;
  const contentHash = (stored.draft as {contentHash: string}).contentHash;
  await reviewOutreachDraft(f.deps, actor, {requestId: "review-queue", draftId,
    expectedContentHash: contentHash, factualValidity: "verified", tone: "approved",
    channelReadiness: "manual_copy_only"});
  const entry = f.db.docs.get(`salesOutreachQueue/${draftId}`);
  assert.deepEqual([entry?.state, entry?.organizerId, entry?.contentHash, entry?.lease],
    ["ready", stored.organizerId, contentHash, null]);
  const request = sampleRequest.sourceRequest as DraftRequest;
  const source = await buildPartnerOutreachInput(f.partnerDeps, f.principal, request, 2);
  const saved = await recordPartnerOperationsDraft(f.partnerDeps, f.principal, "partner-queue",
    request, 2, source.bundle as Record<string, unknown>, source.sourceHash as string,
    stored.draft as never);
  await reviewPartnerOutreachDraft(f.partnerDeps, f.principal, {organizerId: "org-one",
    draftId: saved.draftId, expectedAssignmentRevision: 2, requestId: "review-partner",
    expectedContentHash: saved.draft.contentHash, factualValidity: "verified", tone: "approved",
    channelReadiness: "manual_copy_only"});
  assert.equal(f.db.docs.has(`salesOutreachQueue/${saved.draftId}`), false);
  assert.equal(f.db.docs.get(`salesOutreachDrafts/${saved.draftId}`)?.trackedLink, undefined);
});

test("with links off, a recorded draft is exactly as before", async () => {
  const f = fixture();
  f.deps.trackedLinks = false;
  await generateSalesOutreachDraft(f.deps, actor, sampleRequest);
  const [, stored] = [...f.db.docs.entries()].find(([key]) => key.startsWith("salesOutreachDrafts/"))!;
  assert.deepEqual([stored.trackedLink, stored.linkNotice], [undefined, undefined]);
  assert.equal([...f.db.docs.keys()].some((key) => key.startsWith("trackedLinks/")), false);
  const draftId = stored.draftId as string;
  const {contentHash, text: approvedText} = stored.draft as {contentHash: string; text: string};
  await reviewOutreachDraft(f.deps, actor, {requestId: "review-off", draftId,
    expectedContentHash: contentHash, factualValidity: "verified", tone: "approved",
    channelReadiness: "manual_copy_only"});
  assert.equal(f.db.docs.get(`salesOutreachQueue/${draftId}`)?.trackedLink, undefined);
  const copied = await copyOutreachDraft(f.deps, actor, {requestId: "copy-off", draftId,
    expectedContentHash: contentHash});
  assert.deepEqual([copied.text, copied.approvedText, copied.link], [approvedText, approvedText, null]);
});

test("a recorded draft carries one tracked link, and copying gives the message with it", async () => {
  const f = fixture();
  f.deps.trackedLinks = true;
  await generateSalesOutreachDraft(f.deps, actor, sampleRequest);
  const [, stored] = [...f.db.docs.entries()].find(([key]) => key.startsWith("salesOutreachDrafts/"))!;
  const draftId = stored.draftId as string;
  const tracked = stored.trackedLink as {linkId: string; url: string; expiresAt: string};
  assert.match(tracked.url, /^https:\/\/[a-z0-9.-]+\/go\/[A-Za-z0-9]{12}$/u);
  assert.equal(tracked.expiresAt, "2027-01-26T10:00:00.000Z");
  const links = [...f.db.docs.entries()].filter(([key]) => key.startsWith("trackedLinks/"));
  assert.equal(links.length, 1);
  const [linkKey, link] = links[0];
  assert.equal(linkKey, `trackedLinks/${tracked.linkId}`);
  assert.deepEqual([link.messageKey, link.subject, link.channel, link.recordedOpens],
    [draftId, {kind: "salesAccount", id: "org-one"}, "email", 0]);
  const linkRecord = JSON.parse(JSON.stringify(link));
  for (const [name, value] of [["SalesOutreachDraftsDocument", stored], ["TrackedLinkDocument", linkRecord]] as const) {
    const validate = contractValidator(name);
    assert.equal(validate(value), true, JSON.stringify(validate.errors));
  }
  const contentHash = (stored.draft as {contentHash: string; text: string}).contentHash;
  const approvedText = (stored.draft as {text: string}).text;
  const view = await getOutreachDraft(f.deps, actor, {draftId});
  assert.deepEqual([view.trackedLink, view.linkNotice, view.sendText],
    [tracked, null, `${approvedText}\n\n${tracked.url}`]);
  const validateView = contractValidator("AdminGetSalesOutreachDraftResponse");
  assert.equal(validateView(view), true, JSON.stringify(validateView.errors));
  await reviewOutreachDraft(f.deps, actor, {requestId: "review-link", draftId,
    expectedContentHash: contentHash, factualValidity: "verified", tone: "approved",
    channelReadiness: "manual_copy_only"});
  assert.deepEqual(f.db.docs.get(`salesOutreachQueue/${draftId}`)?.trackedLink,
    {linkId: tracked.linkId, url: tracked.url});
  const copied = await copyOutreachDraft(f.deps, actor, {requestId: "copy-link", draftId,
    expectedContentHash: contentHash});
  assert.deepEqual([copied.text, copied.approvedText, copied.link],
    [`${approvedText}\n\n${tracked.url}`, approvedText, tracked.url]);
  const receipts = JSON.stringify([...f.db.docs.entries()].filter(([key]) => key.startsWith("salesIntelligenceReceipts/")));
  assert.equal(receipts.includes(tracked.url.slice(-12)), false, "a receipt keeps the link's id, never its address");
  assert.deepEqual(await copyOutreachDraft(f.deps, actor, {requestId: "copy-link", draftId,
    expectedContentHash: contentHash}), copied);
  const linkDoc = f.db.docs.get(`trackedLinks/${tracked.linkId}`)!;
  f.db.docs.delete(`trackedLinks/${tracked.linkId}`);
  await assert.rejects(copyOutreachDraft(f.deps, actor, {requestId: "copy-link", draftId,
    expectedContentHash: contentHash}), /link has expired/u);
  f.db.docs.set(`trackedLinks/${tracked.linkId}`, linkDoc);
  // What an assistant reads about its drafts never holds the link.
  const outcomes = await listDraftOutcomes(f.deps, () => true, {limit: 5});
  assert.equal((outcomes.rows as unknown[]).length, 1);
  assert.equal(JSON.stringify(outcomes).includes(tracked.url.slice(-12)), false);
  // A link swapped after approval is refused, as the queue refuses it.
  f.db.docs.set(`salesOutreachDrafts/${draftId}`, {...f.db.docs.get(`salesOutreachDrafts/${draftId}`),
    trackedLink: {...tracked, linkId: "b".repeat(64)}});
  await assert.rejects(copyOutreachDraft(f.deps, actor, {requestId: "copy-swapped", draftId,
    expectedContentHash: contentHash}), /link changed since approval/u);
  const validateCopy = contractValidator("AdminCopySalesOutreachDraftResponse");
  assert.equal(validateCopy(copied), true, JSON.stringify(validateCopy.errors));
});

test("a clause saved from a template is approved; a founding one needs places left", async () => {
  const f = fixture();
  f.db.docs.set("salesSettings/outreachTemplates", {schemaVersion: 1,
    classification: "sales_private", revision: 1, updatedBy: "owner-one", updatedAt: started,
    templates: [{templateId: "founding-template", kind: "capability",
      text: "Example founding line.", offer: "founding_place"}]});
  const clause = {requestId: "clause-from-template", clauseId: "capability-two",
    organizerId: "org-one", expectedRevision: 0, kind: "capability",
    text: "Example founding line.", evidenceIds: ["capability-evidence"],
    validUntil: "2026-11-01T00:00:00.000Z", permission: "not_required",
    templateId: "founding-template"};
  await assert.rejects(saveIntelligenceClause(f.deps, actor,
    {...clause, requestId: "clause-off-template", text: "Example other line."}),
  /doesn't match a current template/u);
  await saveIntelligenceClause(f.deps, actor, clause);
  const saved = f.db.docs.get("salesIntelligenceClauses/capability-two");
  assert.deepEqual([saved?.state, saved?.reviewedBy, saved?.offer, saved?.template],
    ["approved", "owner-one", "founding_place", {templateId: "founding-template", revision: 1}]);

  const request = {requestId: "draft-request-456", sourceRequest: {
    ...sampleRequest.sourceRequest, capabilityIds: ["capability-two"]}};
  f.db.docs.set("organizers/org-one", {name: "Example Collective", locationMarketId: "in-mh-mumbai"});
  await assert.rejects(buildOutreachInput(f.deps, actor, request.sourceRequest),
    /no founding places left/u, "no offer in the city");
  f.db.docs.set("foundingHostOffers/in-mh-mumbai", {schemaVersion: 1, marketId: "in-mh-mumbai",
    revision: 1, cap: 50, endsAtMillis: null, trialDays: 90, takenCount: 3, openedAtMillis: 1,
    lastPlaceAtMillis: 2, reason: "Example reason", updatedByUid: "owner-one", updatedAtMillis: 1});
  await generateSalesOutreachDraft(f.deps, actor, request);
  const [, stored] = [...f.db.docs.entries()].find(([key]) => key.startsWith("salesOutreachDrafts/"))!;
  await reviewOutreachDraft(f.deps, actor, {requestId: "review-founding", draftId: stored.draftId,
    expectedContentHash: (stored.draft as {contentHash: string}).contentHash,
    factualValidity: "verified", tone: "approved", channelReadiness: "manual_copy_only"});
  assert.equal(f.db.docs.get(`salesOutreachQueue/${stored.draftId}`)?.foundingOffer, true);

  f.db.docs.set("salesSettings/outreachTemplates", {...f.db.docs.get("salesSettings/outreachTemplates"),
    revision: 2, templates: []});
  await assert.rejects(buildOutreachInput(f.deps, actor, request.sourceRequest),
    /no longer eligible/u, "removing the template withdraws its clauses");
});


test("a delegated agent saves clauses and asks for drafts, but approves nothing", async () => {
  const f = fixture();
  f.db.docs.set("salesSettings/outreachTemplates", {schemaVersion: 1,
    classification: "sales_private", revision: 1, updatedBy: "owner-one", updatedAt: started,
    templates: [{templateId: "cta-template", kind: "cta", text: "Example closing line.", offer: null}]});
  const principal = {uid: "employee-one", roles: ["admin", "adminOwner"], clientId: "agent-one",
    clientAuthUid: "agent-auth", delegationId: "delegation-one", organizerIds: ["org-one", "org-two"],
    allowedActions: [...DRAFTING_ACTIONS], fieldIds: [], readEndpoints: false as const};
  let revoked = false;
  const checked: Array<string | null> = [];
  const authorization = {
    authorizeInTransaction: async () => undefined,
    authorizeRead: async (_db: unknown, _principal: unknown, _action: string, organizerId: string | null) => {
      checked.push(organizerId);
      if (revoked) throw new Error("Delegation changed before execution.");
    },
  };
  const run = (action: string, payload: Record<string, unknown>) => executeDrafting(
    f.db as unknown as FirebaseFirestore.Firestore, principal, action, payload,
    () => new Date(started), authorization);

  await assert.rejects(run("drafting.catalog", {organizerId: "org-three"}), /outside delegation/u);
  const catalog = await run("drafting.catalog", {organizerId: "org-one"}) as {clauses: unknown[]};
  assert.equal(catalog.clauses.length, 3);
  assert.ok(checked.length > 0 && checked.every((organizerId) => organizerId === "org-one"));

  const clause = {clauseId: "cta-agent", organizerId: "org-one", expectedRevision: 0, kind: "cta",
    text: "An agent's own closing line.", evidenceIds: [], validUntil: "2026-11-01T00:00:00.000Z",
    permission: "not_required"};
  await run("drafting.saveClause", {...clause, requestId: "agent-clause-1"});
  assert.equal(f.db.docs.get("salesIntelligenceClauses/cta-agent")?.state, "draft",
    "the agent's own wording waits for an employee");
  await run("drafting.saveClause", {...clause, clauseId: "cta-template-copy",
    text: "Example closing line.", templateId: "cta-template", requestId: "agent-clause-2"});
  assert.equal(f.db.docs.get("salesIntelligenceClauses/cta-template-copy")?.state, "approved");

  const draft = await run("drafting.generate", {requestId: "agent-draft-1",
    sourceRequest: {...sampleRequest.sourceRequest, ctaIds: ["cta-template-copy"]}}) as {status: string};
  assert.equal(draft.status, "completed");
  const job = await run("drafting.job", {organizerId: "org-one", requestId: "agent-draft-1"}) as
    {status: string; result: {draftId: string}};
  assert.equal(job.status, "completed");
  assert.equal(f.db.docs.get(`salesOutreachDrafts/${job.result.draftId}`)?.status, "pending_review",
    "the draft waits for an employee's review");
  await assert.rejects(run("drafting.job", {organizerId: "org-two", requestId: "agent-draft-1"}),
    /not found/u, "a job is read only under its own organizer");
  await assert.rejects(getDraftJob(f.deps, actor, {requestId: "agent-draft-1"}), /not found/u,
    "the agent's request IDs never meet the employee's");

  revoked = true;
  await assert.rejects(run("drafting.generate", {requestId: "agent-draft-2",
    sourceRequest: sampleRequest.sourceRequest}), /Delegation changed/u);
});

/** One waiting direct message, and the decisions a person can make on it. */
async function waitingMessage() {
  const f = fixture();
  f.db.docs.set("organizers/org-one", {name: "Example Collective", instagramHandle: "example.collective"});
  await generateSalesOutreachDraft(f.deps, actor, {...sampleRequest,
    sourceRequest: {...sampleRequest.sourceRequest, channel: "message"}});
  const queue = async () => await listOutreachDrafts(f.deps, actor, {}) as
    {approvals: Array<Record<string, unknown> & {draftId: string; contentHash: string}>; waiting: number};
  const [card] = (await queue()).approvals;
  const decide = (requestId: string, more: Record<string, unknown>, who = actor) =>
    reviewOutreachDraft(f.deps, who, {requestId, draftId: card.draftId,
      expectedContentHash: card.contentHash, ...more}) as Promise<{exactContentHash: string}>;
  const approve = (requestId: string, more: Record<string, unknown> = {}) => decide(requestId, {
    factualValidity: "verified", tone: "approved", channelReadiness: "manual_copy_only",
    recipient: "example.collective", ...more});
  const entry = () => f.db.docs.get(`salesOutreachQueue/${card.draftId}`);
  return {...f, card, queue, decide, approve, entry};
}

test("the approval queue shows the exact message, who gets it and what it rests on", async () => {
  const f = await waitingMessage();
  const {waiting} = await f.queue();
  assert.equal(waiting, 1);
  assert.equal(f.card.problem, null);
  assert.match(String(f.card.text), /applications/u);
  assert.equal(f.card.recipient, "example.collective");
  assert.equal(f.card.channel, "instagram_dm");
  assert.ok((f.card.evidence as unknown[]).length > 0);
  // Approving would refuse this now, so the card says so instead of failing late.
  f.db.docs.set("organizerSalesAccounts/org-one", {
    ...f.db.docs.get("organizerSalesAccounts/org-one"), suppressionStatus: "held"});
  assert.equal(typeof (await f.queue()).approvals[0].problem, "string");
  await assert.rejects(f.approve("queue-held-01"), /blocks drafting|changed/u);
  assert.equal(f.entry(), undefined);
});

test("reviewers see whether a message has a tracked link, and its opens", async () => {
  const listed = contractValidator("AdminListSalesOutreachDraftsResponse");
  const check = (value: unknown) => assert.equal(listed(value), true, JSON.stringify(listed.errors));
  type Linked = {link: string | null; linkNotice: string | null; linkOpens?: unknown};
  const rows = async (f: ReturnType<typeof fixture>) => {
    const list = await listOutreachDrafts(f.deps, actor, {organizerId: "org-one"});
    check(list);
    return list.rows as Linked[];
  };
  const waiting = async (f: ReturnType<typeof fixture>) => {
    const list = await listOutreachDrafts(f.deps, actor, {});
    check(list);
    return (list.approvals as Linked[])[0];
  };
  const none = fixture();
  none.deps.trackedLinks = false;
  await generateSalesOutreachDraft(none.deps, actor, sampleRequest);
  assert.deepEqual([(await rows(none))[0].link, (await rows(none))[0].linkOpens, (await waiting(none)).link,
    (await waiting(none)).linkNotice], [null, null, null, null]);

  const f = fixture();
  f.deps.trackedLinks = true;
  await generateSalesOutreachDraft(f.deps, actor, sampleRequest);
  const [key, stored] = [...f.db.docs.entries()].find(([path]) => path.startsWith("salesOutreachDrafts/"))!;
  const {linkId, url} = stored.trackedLink as {linkId: string; url: string};
  assert.equal((await waiting(f)).link, url);
  const results = () => listDraftOutcomes(f.deps, () => true, {limit: 5});
  const before = await results();
  f.db.docs.set(`trackedLinks/${linkId}/trackedLinkEvents/open-1`, {type: "opened",
    kind: "person_likely", sendState: "confirmed", occurredAt: started});
  f.db.docs.set(`trackedLinks/${linkId}/trackedLinkEvents/open-2`, {type: "opened",
    kind: "automated", sendState: "unconfirmed", occurredAt: started});
  assert.deepEqual((await rows(f))[0].linkOpens, {person: 1, automatic: 1, unclear: 0, beforeSent: 0,
    lastPersonAt: started, capped: false});
  // An open is a hint for a person to follow up. An assistant's results don't know about it.
  assert.deepEqual(await results(), before);

  f.db.docs.set(key, {...stored, trackedLink: undefined, linkNotice: "too_long"});
  assert.deepEqual([(await rows(f))[0].linkNotice, (await waiting(f)).linkNotice], ["too_long", "too_long"]);
});

test("approval binds the text, the recipient and the channel that were read", async () => {
  const f = await waitingMessage();
  await assert.rejects(f.approve("bind-text-001", {expectedContentHash: "0".repeat(64)}),
    /changed since review/u);
  f.db.docs.set("organizers/org-one", {name: "Example Collective", instagramHandle: "someone.else"});
  await assert.rejects(f.approve("bind-handle-01"), /recipient changed/iu);
  assert.equal(f.entry(), undefined, "nothing is queued by a refused approval");
  f.db.docs.set("organizers/org-one", {name: "Example Collective", instagramHandle: "example.collective"});
  await f.approve("bind-ok-00001");
  const entry = f.entry();
  assert.deepEqual([entry?.contentHash, entry?.recipientHandle, entry?.draftChannel, entry?.state],
    [f.card.contentHash, "example.collective", "message", "ready"]);
  assert.equal((await f.queue()).waiting, 0);
});

test("an edit keeps the new words, and always needs approval again", async () => {
  const f = await waitingMessage();
  await f.approve("edit-approve-1");
  assert.equal(f.entry()?.state, "ready");
  const words = "Your event uses applications.\n\nWould a walkthrough help?";
  const edited = await f.decide("edit-change-01", {decision: "edit", text: `${words}\r\n`});
  assert.equal(f.entry(), undefined, "the approved message is withdrawn");
  const [card] = (await f.queue()).approvals;
  assert.deepEqual([card.text, card.contentHash], [words, edited.exactContentHash]);
  assert.match(String(f.db.docs.get(`salesOutreachDrafts/${card.draftId}`)?.draft &&
    (f.db.docs.get(`salesOutreachDrafts/${card.draftId}`)?.draft as {text: string}).text), /applications/u);
  await assert.rejects(f.approve("edit-approve-2"), /changed since review/u,
    "the old words can't be approved any more");
  await assert.rejects(f.decide("edit-same-0001", {decision: "edit", text: words,
    expectedContentHash: edited.exactContentHash}), /same/u);
  await assert.rejects(f.decide("edit-control-1", {decision: "edit", text: "Bad\u0007text",
    expectedContentHash: edited.exactContentHash}), /Invalid reviewed text/u);
  await f.approve("edit-approve-3", {expectedContentHash: edited.exactContentHash});
  assert.equal(f.entry()?.contentHash, edited.exactContentHash);
});

test("a rejection keeps its reason for whoever drafted it", async () => {
  const f = await waitingMessage();
  await assert.rejects(f.decide("reject-blank-1", {decision: "reject"}), /reviewed text/u,
    "a rejection says why");
  const rejection = {decision: "reject", reason: "Mention their next event."};
  const first = await f.decide("reject-ok-0001", rejection);
  assert.deepEqual(await f.decide("reject-ok-0001", rejection), first);
  assert.equal((await f.queue()).waiting, 0);
  await assert.rejects(f.approve("reject-approve"), /changed since review/u);
  const outcomes = async (inScope: boolean) => (await listDraftOutcomes(f.deps,
    () => inScope, {status: "rejected", limit: 10})).rows as Array<{reason: string}>;
  assert.deepEqual((await outcomes(true)).map((row) => row.reason), [rejection.reason]);
  assert.deepEqual(await outcomes(false), [], "never a host outside the caller's scope");
});

test("a message already handed out can't be edited or pulled back", async () => {
  const f = await waitingMessage();
  await f.approve("handed-ok-0001");
  f.db.docs.set(`salesOutreachQueue/${f.card.draftId}`, {...f.entry(), state: "leased"});
  await assert.rejects(f.decide("handed-reject1", {decision: "reject", reason: "Too late."}),
    /already handed out/u);
  await assert.rejects(f.decide("handed-edit-01", {decision: "edit", text: "Other words."}),
    /already handed out/u);
});

test("no assistant decides on a message, whatever its delegation says", async () => {
  const f = await waitingMessage();
  const agent = {...actor, clientId: "agent-one", allHosts: true,
    allowedActions: [...DRAFTING_ACTIONS]} as SalesPrincipal;
  for (const [index, more] of [{decision: "reject", reason: "No."}, {decision: "edit", text: "Mine."},
    {factualValidity: "verified", tone: "approved", channelReadiness: "manual_copy_only"}].entries()) {
    await assert.rejects(f.decide(`agent-decides-${index}`, more, agent), {code: "permission-denied"});
  }
  await assert.rejects(listOutreachDrafts(f.deps, agent, {}), {code: "permission-denied"});
  assert.equal((await f.queue()).waiting, 1);
});
