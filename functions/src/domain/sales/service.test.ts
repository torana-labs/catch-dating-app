import {commercialQuoteId} from "./salesCommercial/ids";
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import path from "node:path";
import Ajv from "ajv";
import addFormats from "ajv-formats";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import {assertSalesFinanceAuthority, executeSalesAction,
  executeSalesRead} from "./service";
import {evaluateQualification, matchingHold, qualificationPolicyHash} from
  "./qualificationPolicy";
import type {HostHold} from "./hostDirectory";
import type {SalesServiceDeps} from "./service";
import type {SalesPrincipal} from "./types";
import {dailyNewThreadCap, localDate, QUEUE_WIDE_ACTIONS,
  queueEntryForApprovedDraft} from "./outreach";
import {personalLinkId} from "../../platform/links/siteLinks";
import {salesErrorDetails} from "./errors";
import {outreachWordingHash} from "./outreachApprovals";
import {salesRelationshipId} from "./records";
import {seededRecord} from "../../platform/testing/storedRecord";

type Doc = Record<string, unknown>;
class FakeRef {
  constructor(
    readonly db: FakeDb,
    readonly path: string,
  ) {}
  get id() {
    return this.path.split("/").at(-1) ?? "";
  }
  collection(name: string) {
    return new FakeCollection(this.db, `${this.path}/${name}`);
  }
  async get() {
    const data = this.db.docs.get(this.path);
    return {ref: this, exists: data !== undefined,
      data: () => cloneDoc(data)};
  }
}
class FakeCollection {
  constructor(
    readonly db: FakeDb,
    readonly path: string,
  ) {}
  doc(id?: string) {
    return new FakeRef(this.db, `${this.path}/${id ?? `auto${++this.db.seq}`}`);
  }
  where(field: string, op: string, value: unknown) {
    return new FakeQuery(this.db, this.path, [[String(field), op, value]]);
  }
  limit(value: number) {
    return new FakeQuery(this.db, this.path, []).limit(value);
  }
  orderBy() {
    return new FakeQuery(this.db, this.path, []);
  }
}
class FakeQuery {
  private max = 1000;
  constructor(
    readonly db: FakeDb,
    readonly path: string,
    readonly filters: Array<[string, string, unknown]>,
  ) {}
  where(field: string, op: string, value: unknown) {
    return new FakeQuery(this.db, this.path,
      [...this.filters, [String(field), op, value]]);
  }
  limit(value: number) {
    this.max = value;
    return this;
  }
  orderBy() {
    return this;
  }
  async get() {
    const docs = [...this.db.docs.entries()]
      .filter(
        ([path, data]) =>
          path.startsWith(`${this.path}/`) &&
          path.slice(this.path.length + 1).indexOf("/") === -1 &&
          this.filters.every(([field, op, value]) => {
            const actual = field === "__name__" ?
              path.split("/").at(-1) : data[field];
            if (op === "in") return (value as unknown[]).includes(actual);
            if (op === "array-contains") {
              return Array.isArray(actual) && actual.includes(value);
            }
            if (op === "array-contains-any") {
              return Array.isArray(actual) &&
                actual.some((item) => (value as unknown[]).includes(item));
            }
            return actual === value;
          }),
      )
      .slice(0, this.max)
      .map(([path, data]) => ({
        id: path.split("/").at(-1),
        data: () => structuredClone(data),
      }));
    return {size: docs.length, docs};
  }
}
class FakeDb {
  seq = 0;
  readonly docs = new Map<string, Doc>();
  doc(path: string) {
    return new FakeRef(this, path);
  }
  collection(name: string) {
    return new FakeCollection(this, name);
  }
  async getAll(...refs: FakeRef[]) {
    return Promise.all(refs.map((ref) => ref.get()));
  }
  async runTransaction<T>(run: (tx: FakeTx) => Promise<T>) {
    const tx = new FakeTx(this);
    const result = await run(tx);
    tx.commit();
    return result;
  }
}
// Copies a stored document as Firestore would return it: Timestamps stay
// Timestamps, which structuredClone alone would flatten.
function cloneDoc<T>(value: T): T {
  if (value instanceof Timestamp) return value;
  if (Array.isArray(value)) return value.map(cloneDoc) as T;
  if (value && typeof value === "object") {
    return Object.fromEntries(Object.entries(value)
      .map(([key, entry]) => [key, cloneDoc(entry)])) as T;
  }
  return value;
}
class FakeTx {
  private writes: Array<() => void> = [];
  constructor(readonly db: FakeDb) {}
  async get(ref: FakeRef | FakeQuery) {
    if (this.writes.length > 0) throw new Error("Firestore read after write");
    if (ref instanceof FakeQuery) return ref.get();
    const data = this.db.docs.get(ref.path);
    return {ref, exists: data !== undefined, data: () => cloneDoc(data)};
  }
  update(ref: FakeRef, patch: Doc) {
    this.writes.push(() => this.db.docs.set(ref.path, {
      ...this.db.docs.get(ref.path), ...structuredClone(patch)}));
  }
  create(ref: FakeRef, value: Doc) {
    this.writes.push(() => {
      if (this.db.docs.has(ref.path)) throw new Error("duplicate create");
      this.db.docs.set(ref.path, structuredClone(value));
    });
  }
  set(ref: FakeRef, value: Doc) {
    this.writes.push(() => {
      if (ref.path === "salesFitQueueMeta/current") {
        const current = this.db.docs.get(ref.path) ?? {};
        this.db.docs.set(ref.path, {...value,
          generation: Number(current.generation ?? 0) + 1});
      } else this.db.docs.set(ref.path, structuredClone(value));
    });
  }
  delete(ref: FakeRef) {
    this.writes.push(() => {
      this.db.docs.delete(ref.path);
    });
  }
  commit() {
    for (const write of this.writes) write();
  }
}

const employee: SalesPrincipal = {uid: "admin-1", roles: ["admin"]};
const support: SalesPrincipal = {uid: "support-1", roles: ["support"]};
function fixture() {
  const db = new FakeDb();
  db.docs.set("organizers/org-1", seededRecord("organizers/org-1", {name: "Example Host", cityName: "Delhi"}));
  const deps: SalesServiceDeps = {
    firestore: () => db as unknown as FirebaseFirestore.Firestore,
    now: () => new Date("2026-09-28T00:00:00.000Z"),
  };
  return {db, deps};
}
const create = {organizerId: "org-1", requestId: "req-create-0001"};

test("staff edits and replay require current assignment and Auth", async () => {
  const {db, deps} = fixture();
  await executeSalesAction(employee, "hosts.create", create, deps);
  const account = db.docs.get("organizerSalesAccounts/org-1")!;
  db.docs.set("organizerSalesAccounts/org-1", seededRecord("organizerSalesAccounts/org-1", {
    ...account, assignedOwnerUid: "staff-1"}));
  db.docs.set("organizerSalesAccounts/org-other", seededRecord("organizerSalesAccounts/org-other", {
    ...account, organizerId: "org-other", assignedOwnerUid: "other"}));
  const staff: SalesPrincipal = {uid: "staff-1", roles: ["salesStaff"],
    organizerIds: ["org-1"]};
  let current = true;
  let checks = 0;
  deps.authorizeInTransaction = async () => {
    checks++;
    if (!current) throw new HttpsError("permission-denied", "Staff revoked");
  };
  deps.authorizeRead = async () => {
    if (!current) throw new HttpsError("permission-denied", "Staff revoked");
  };
  db.docs.set("organizerGrowthFacts/org-1", seededRecord("organizerGrowthFacts/org-1", {milestones: {
    listedAt: Timestamp.fromDate(new Date("2026-09-01T00:00:00.000Z")),
    claimRequestedAt: null,
    claimedAt: Timestamp.fromDate(new Date("2026-09-04T00:00:00.000Z")),
    firstEventAt: null, firstPaidBookingAt: null}}));
  const list = await executeSalesRead(staff, "hosts.search", {}, deps);
  assert.deepEqual((list.rows as Array<{organizerId: string}>)
    .map((row) => row.organizerId), ["org-1"]);
  const claimed = {stage: "claimed", since: "2026-09-04T00:00:00.000Z"};
  assert.deepEqual((list.rows as Array<{lifecycle: unknown}>)[0].lifecycle,
    claimed, "a row shows what the organizer has done");
  const host = await executeSalesRead(staff, "hosts.get",
    {organizerId: "org-1"}, deps);
  assert.deepEqual((host.organizerSummary as {lifecycle: unknown}).lifecycle,
    claimed);
  await assert.rejects(executeSalesRead(staff, "hosts.get",
    {organizerId: "org-other"}, deps),
  (error: unknown) =>
    error instanceof HttpsError && error.code === "permission-denied");
  const update = {organizerId: "org-1", requestId: "staff-summary-0001",
    expectedRevision: 1, patch: {summary: "Synthetic sourced working note",
      nextAction: "Ask Owner to review"}};
  const result = await executeSalesAction(staff, "hosts.update", update, deps);
  assert.equal((result.account as Doc).summary, update.patch.summary);
  assert.deepEqual(
    await executeSalesAction(staff, "hosts.update", update, deps), result);
  assert(checks >= 2);
  const deny = (error: unknown) =>
    error instanceof HttpsError && error.code === "permission-denied";
  for (const patch of [
    {assignedOwnerUid: "other"}, {researchStatus: "qualified"},
    {researchStatus: "needs_research"}, {researchStatus: "ready_for_review"},
  ]) {
    await assert.rejects(executeSalesAction(staff, "hosts.update",
      {...update, requestId: "staff-forbidden-0001", patch}, deps), deny);
  }
  await assert.rejects(executeSalesAction(staff, "hosts.create",
    {...create, requestId: "staff-create-0001"}, deps), deny);
  await assert.rejects(executeSalesAction(staff, "hosts.update",
    {...update, organizerId: "org-other"}, deps), deny);
  current = false;
  await assert.rejects(executeSalesRead(staff, "hosts.search", {}, deps), deny);
  await assert.rejects(
    executeSalesAction(staff, "hosts.update", update, deps), deny);
  current = true;
  db.docs.set("organizerSalesAccounts/org-1", seededRecord("organizerSalesAccounts/org-1", {
    ...db.docs.get("organizerSalesAccounts/org-1"), assignedOwnerUid: "other"}));
  await assert.rejects(executeSalesRead(staff, "hosts.search", {}, deps), deny);
  await assert.rejects(
    executeSalesAction(staff, "hosts.update", update, deps), deny);
  assert.equal(db.docs.get("organizerSalesAccounts/org-1")?.revision, 2);
});

test("a private field takes only values of its own type", async () => {
  const {db, deps} = fixture();
  await executeSalesAction(employee, "hosts.create", create, deps);
  const cases: Array<[string, unknown[], unknown[], string[]?]> = [
    ["string", ["Notes", null], [4, "x".repeat(501)]],
    ["number", [3], ["3", Number.POSITIVE_INFINITY]],
    ["boolean", [false], ["no"]],
    ["date", ["2026-12-25"], ["25 Dec", "2026-02-30", 20261225]],
    ["enum", ["warm"], ["hot"], ["warm", "cold"]],
  ];
  for (const [type, good, bad, enumOptions] of cases) {
    const fieldId = `sales.synthetic_${type}`;
    await executeSalesAction(employee, "fields.create", {
      requestId: `req-field-${type}-0001`,
      field: {fieldId, label: `Synthetic ${type}`, type, recordType: "account",
        ...(enumOptions ? {enumOptions} : {})}}, deps);
    let expectedRevision = 0;
    for (const [index, value] of good.entries()) {
      await executeSalesAction(employee, "fields.setValue", {
        requestId: `req-good-${type}-000${index}`, organizerId: "org-1",
        fieldId, value, expectedRevision: expectedRevision++}, deps);
      assert.deepEqual(db.docs.get(
        `organizerSalesAccounts/org-1/customValues/${fieldId}`)?.value, value);
    }
    for (const [index, value] of bad.entries()) {
      await assert.rejects(executeSalesAction(employee, "fields.setValue", {
        requestId: `req-wrong-${type}-000${index}`, organizerId: "org-1",
        fieldId, value, expectedRevision}, deps),
      (error: unknown) => error instanceof HttpsError &&
        error.code === "invalid-argument", `${type} ${String(value)}`);
    }
  }
});

test("staff needs operation-specific fresh Auth hooks", async () => {
  const {deps} = fixture();
  const staff: SalesPrincipal = {uid: "staff-1", roles: ["salesStaff"],
    organizerIds: []};
  const deny = (error: unknown) =>
    error instanceof HttpsError && error.code === "permission-denied";
  await assert.rejects(executeSalesRead(staff, "hosts.search", {}, deps), deny);
  deps.authorizeInTransaction = async () => undefined;
  await assert.rejects(executeSalesRead(staff, "hosts.search", {}, deps), deny);
  deps.authorizeRead = async () => undefined;
  assert.deepEqual(await executeSalesRead(staff, "hosts.search", {}, deps),
    {rows: [], nextCursor: null});
  deps.authorizeInTransaction = undefined;
  await assert.rejects(executeSalesAction({...staff, organizerIds: ["org-1"]},
    "hosts.update", {organizerId: "org-1", requestId: "staff-no-hook-0001",
      expectedRevision: 1, patch: {summary: "Synthetic"}}, deps), deny);
});

test("compensation rechecks current Owner on apply and receipt replay",
  async () => {
    const {db, deps} = fixture();
    const owner: SalesPrincipal = {uid: "owner-1", roles: ["adminOwner"]};
    const packet = {sourceId: "source-a", contentHash: "a".repeat(64),
      mappingVersion: "review-v1", rows: [{sourceRowId: "source-a:1",
        organizerId: "org-1", name: "Example Host", researchStatus: "new",
        cohortIds: ["cohort-a"]}]};
    const importPreview = await executeSalesRead(employee, "imports.preview",
      packet, deps);
    const imported = await executeSalesAction(employee, "imports.apply",
      {...packet, requestId: "request-import-0001",
        previewHash: importPreview.previewHash}, deps);
    const input = {importId: imported.importId, organizerId: "org-1"};
    const plan = await executeSalesRead(owner,
      "imports.compensation.preview", input, deps);
    let currentOwner = true;
    const checked: SalesServiceDeps = {...deps,
      authorizeInTransaction: async (_tx, _db, _principal, action) => {
        assertSalesFinanceAuthority({uid: owner.uid,
          roles: currentOwner ? ["adminOwner"] : ["admin"]},
      action as Parameters<typeof assertSalesFinanceAuthority>[1], input);
      }};
    const payload = {...input, requestId: "request-compensate-0001",
      previewHash: plan.previewHash, reason: "Reviewed source correction"};
    currentOwner = false;
    await assert.rejects(executeSalesAction(owner,
      "imports.compensation.apply", payload, checked),
    /Admin Owner finance authority/);
    currentOwner = true;
    await executeSalesAction(owner, "imports.compensation.apply",
      payload, checked);
    currentOwner = false;
    await assert.rejects(executeSalesAction(owner,
      "imports.compensation.apply", payload, checked),
    /Admin Owner finance authority/);
    await assert.rejects(executeSalesRead({...owner, roles: ["admin"]},
      "receipts.get", {requestId: payload.requestId}, deps),
    /Admin Owner finance authority/);
    assert.equal(db.docs.get("organizerSalesAccounts/org-1")?.researchStatus,
      "archived");
    await assert.rejects(executeSalesAction(employee, "tasks.upsert", {
      organizerId: "org-1", requestId: "request-task-0001",
      expectedRevision: 2, task: {kind: "research", title: "Research",
        dueAt: null, ownerUid: employee.uid, status: "open"}}, deps),
    /Archived Sales companion/);
    const reopen = {organizerId: "org-1", requestId: "request-reopen-0001",
      expectedRevision: 2, patch: {researchStatus: "needs_research"}};
    const reopened = await executeSalesAction(employee, "hosts.update",
      reopen, deps);
    assert.equal((reopened.account as Doc).researchStatus, "needs_research");
    assert.deepEqual(await executeSalesAction(employee, "hosts.update",
      reopen, deps), reopened);
    assert.equal(db.docs.get("salesFitQueueMeta/current")?.generation, 3);
  });

test("requires admin and canonical organizer", async () => {
  const {db, deps} = fixture();
  await assert.rejects(
    executeSalesAction(support, "hosts.create", create, deps),
    (error: unknown) =>
      error instanceof HttpsError && error.code === "permission-denied",
  );
  assert.equal(db.docs.size, 1);
  await assert.rejects(
    executeSalesAction(
      employee,
      "hosts.create",
      {...create, organizerId: "missing"},
      deps,
    ),
    (error: unknown) =>
      error instanceof HttpsError && error.code === "not-found",
  );
});

test("import accounts for rows without public writes", async () => {
  const {db, deps} = fixture();
  const packet = {
    sourceId: "sheet-a",
    contentHash: "a".repeat(64),
    mappingVersion: "mapping-v1",
    rows: [
      {
        sourceRowId: "sheet-a:1",
        organizerId: "org-1",
        name: "Example Host",
        researchStatus: "qualified",
        originalScore: {model: "legacy", score: 72},
      },
      {
        sourceRowId: "sheet-a:1",
        organizerId: "org-1",
        name: "Example Host",
        researchStatus: "qualified",
      },
      {
        sourceRowId: "sheet-a:2",
        organizerId: null,
        name: "Unknown Host",
        researchStatus: "new",
      },
    ],
  };
  const preview = await executeSalesRead(
    employee,
    "imports.preview",
    packet,
    deps,
  );
  assert.deepEqual(preview.counts, {
    created: 1,
    matched: 0,
    duplicate: 1,
    unresolved: 1,
    rejected: 0,
  });
  assert.equal(preview.effectsApplied, false);
  const applied = await executeSalesAction(
    employee,
    "imports.apply",
    {
      ...packet,
      requestId: "req-import-0001",
      previewHash: preview.previewHash,
    },
    deps,
  );
  assert.equal((applied.counts as Doc).created, 1);
  assert.equal(
    db.docs.get("organizerSalesAccounts/org-1")?.researchStatus,
    "needs_research",
  );
  assert.equal(db.docs.get("organizers/org-1")?.name, "Example Host");
  const second = await executeSalesRead(
    employee,
    "imports.preview",
    packet,
    deps,
  );
  assert.equal((second.counts as Doc).duplicate, 2);
  assert.equal((second.counts as Doc).unresolved, 1);
});

test("import rejects state change after preview", async () => {
  const {db, deps} = fixture();
  const packet = {
    sourceId: "sheet-b",
    contentHash: "b".repeat(64),
    mappingVersion: "mapping-v1",
    rows: [
      {
        sourceRowId: "sheet-b:1",
        organizerId: "org-1",
        name: "Example Host",
        researchStatus: "new",
      },
    ],
  };
  const preview = await executeSalesRead(
    employee,
    "imports.preview",
    packet,
    deps,
  );
  await executeSalesAction(employee, "hosts.create", create, deps);
  await assert.rejects(
    executeSalesAction(
      employee,
      "imports.apply",
      {
        ...packet,
        requestId: "req-import-0002",
        previewHash: preview.previewHash,
      },
      deps,
    ),
    (error: unknown) => error instanceof HttpsError && error.code === "aborted",
  );
  assert.equal(
    [...db.docs.keys()].filter((key) => key.startsWith("salesImportJobs/"))
      .length,
    0,
  );
});

test("intent link creates private follow-up", async () => {
  const {db, deps} = fixture();
  db.docs.set("salesInboundIntents/intent-1", seededRecord("salesInboundIntents/intent-1", {
    schemaVersion: 1,
    classification: "sales_private",
    revision: 1,
    status: "needs_identity_review",
    organizerId: null,
    intentId: "intent-1",
    fullName: "Synthetic Person",
  }));
  const linked = await executeSalesAction(
    employee,
    "intents.link",
    {
      intentId: "intent-1",
      organizerId: "org-1",
      requestId: "req-link-0001",
      expectedRevision: 1,
    },
    deps,
  );
  assert.equal((linked.intent as Doc).status, "linked");
  assert.equal((linked.task as Doc).kind, "research");
  assert.equal(db.docs.get("organizers/org-1")?.name, "Example Host");
  assert.equal(
    db.docs.get("organizerSalesAccounts/org-1")?.classification,
    "sales_private",
  );
  assert.equal(
    (
      await executeSalesAction(
        employee,
        "intents.link",
        {
          intentId: "intent-1",
          organizerId: "org-1",
          requestId: "req-link-0001",
          expectedRevision: 1,
        },
        deps,
      )
    ).receipt !== undefined,
    true,
  );
});

test("linking an earlier partner enquiry credits its partner once",
  async () => {
    const {db, deps} = fixture();
    const at = (iso: string) => Timestamp.fromDate(new Date(iso));
    db.docs.set("organizers/org-1", seededRecord("organizers/org-1", {name: "Example Host",
      cityName: "Delhi", locationMarketId: "delhi",
      provenance: {origin: "userCreated"},
      createdAt: at("2026-09-20T00:00:00.000Z")}));
    const intent = (id: string, createdAt: string, partnerUid: string) => ({
      schemaVersion: 1, classification: "sales_private", revision: 1,
      status: "needs_identity_review", organizerId: null, intentId: id,
      source: "partner", partnerUid, createdAt: at(createdAt)});
    db.docs.set("salesInboundIntents/early",
      seededRecord("salesInboundIntents/early", intent("early", "2026-09-10T00:00:00.000Z", "partner-early")));
    db.docs.set("salesInboundIntents/second",
      seededRecord("salesInboundIntents/second", intent("second", "2026-09-12T00:00:00.000Z", "partner-second")));
    const link = (intentId: string, requestId: string) => executeSalesAction(
      employee, "intents.link", {intentId, organizerId: "org-1", requestId,
        expectedRevision: 1}, deps);
    await link("early", "req-link-early1");
    const facts = db.docs.get("organizerGrowthFacts/org-1")!;
    assert.equal(facts.channel, "partner");
    assert.deepEqual((facts.nominator as Doc).uid, "partner-early");
    assert.deepEqual(facts.channelSource, {kind: "provenance",
      requestId: "early", originKind: "userCreated", campaign: null},
    "a self-set-up organizer still counts as one");
    assert.equal(facts.marketId, "delhi");
    // The first link wins.
    await link("second", "req-link-second");
    assert.equal(((db.docs.get("organizerGrowthFacts/org-1")!)
      .nominator as Doc).uid, "partner-early");
  });

test("a later enquiry or a listing's channel is not replaced by a link",
  async () => {
    const {db, deps} = fixture();
    const at = (iso: string) => Timestamp.fromDate(new Date(iso));
    db.docs.set("organizers/org-1", seededRecord("organizers/org-1", {name: "Example Host",
      createdAt: at("2026-09-20T00:00:00.000Z")}));
    db.docs.set("organizers/org-2", seededRecord("organizers/org-2", {name: "Listed Host",
      createdAt: at("2026-09-20T00:00:00.000Z")}));
    const listed = {organizerId: "org-2", channel: "imported",
      channelSource: {kind: "supply_intake", requestId: "req-1",
        originKind: "discovery_run", campaign: null}, nominator: null};
    db.docs.set("organizerGrowthFacts/org-2", seededRecord("organizerGrowthFacts/org-2", listed));
    for (const [id, organizerId, createdAt] of [
      ["late", "org-1", "2026-09-25T00:00:00.000Z"],
      ["early", "org-2", "2026-09-10T00:00:00.000Z"]]) {
      db.docs.set(`salesInboundIntents/${id}`, seededRecord(`salesInboundIntents/${id}`, {schemaVersion: 1,
        classification: "sales_private", revision: 1,
        status: "needs_identity_review", organizerId: null, intentId: id,
        source: "partner", partnerUid: "partner-1", createdAt: at(createdAt)}));
      await executeSalesAction(employee, "intents.link", {intentId: id,
        organizerId, requestId: `req-link-${id}00`, expectedRevision: 1},
      deps);
    }
    assert.equal(db.docs.has("organizerGrowthFacts/org-1"), false,
      "an organizer already in the pipeline credits nobody");
    assert.deepEqual(db.docs.get("organizerGrowthFacts/org-2"), listed);
  });

test("create is private, idempotent and strict", async () => {
  const {db, deps} = fixture();
  const first = await executeSalesAction(
    employee,
    "hosts.create",
    create,
    deps,
  );
  assert.equal((first.account as Doc).revision, 1);
  assert.equal(db.docs.get("organizers/org-1")?.name, "Example Host");
  assert.equal(
    db.docs.get("organizerSalesAccounts/org-1")?.classification,
    "sales_private",
  );
  const replay = await executeSalesAction(
    employee,
    "hosts.create",
    create,
    deps,
  );
  assert.deepEqual(replay, first);
  await assert.rejects(
    executeSalesAction(
      employee,
      "hosts.create",
      {...create, organizerId: "org-2"},
      deps,
    ),
    (error: unknown) =>
      error instanceof HttpsError && error.code === "already-exists",
  );
  assert.equal(
    [...db.docs.keys()].filter((key) => key.startsWith("adminAuditLogs/"))
      .length,
    1,
  );
});

test("revision conflict and strict nested payload rejection", async () => {
  const {deps} = fixture();
  await executeSalesAction(employee, "hosts.create", create, deps);
  await assert.rejects(
    executeSalesAction(
      employee,
      "hosts.update",
      {
        organizerId: "org-1",
        requestId: "req-update-0001",
        expectedRevision: 0,
        patch: {summary: "Reviewed"},
      },
      deps,
    ),
    (error: unknown) => error instanceof HttpsError && error.code === "aborted",
  );
  await assert.rejects(
    executeSalesAction(
      employee,
      "hosts.update",
      {
        organizerId: "org-1",
        requestId: "req-update-0002",
        expectedRevision: 1,
        patch: {summary: "Reviewed", publicVisibility: true},
      },
      deps,
    ),
    (error: unknown) =>
      error instanceof HttpsError && error.code === "invalid-argument",
  );
});

test("delegated replay cannot cross identity", async () => {
  const {deps} = fixture();
  const scoped: SalesPrincipal = {
    ...employee,
    clientId: "client-1",
    delegationId: "grant-1",
    organizerIds: ["org-1"],
    allowedActions: ["hosts.create"],
  };
  const delegatedDeps: SalesServiceDeps = {
    ...deps,
    authorizeInTransaction: async () => undefined,
    authorizeRead: async () => undefined,
  };
  await executeSalesAction(scoped, "hosts.create", create, delegatedDeps);
  await assert.rejects(
    executeSalesAction(
      {...scoped, delegationId: "grant-2"},
      "hosts.create",
      create,
      delegatedDeps,
    ),
    (error: unknown) =>
      error instanceof HttpsError && error.code === "permission-denied",
  );
  await assert.rejects(
    executeSalesAction(
      {...scoped, organizerIds: []},
      "hosts.create",
      create,
      delegatedDeps,
    ),
    (error: unknown) =>
      error instanceof HttpsError && error.code === "permission-denied",
  );
});

test("revoked delegation blocks replay and writes", async () => {
  const {db, deps} = fixture();
  const scoped: SalesPrincipal = {
    ...employee,
    clientId: "client-1",
    clientAuthUid: "service-1",
    delegationId: "grant-1",
    organizerIds: ["org-1"],
    allowedActions: ["hosts.create", "hosts.update"],
  };
  let active = true;
  const delegatedDeps: SalesServiceDeps = {
    ...deps,
    authorizeInTransaction: async () => {
      if (!active) {
        throw new HttpsError("permission-denied", "Delegation revoked.");
      }
    },
    authorizeRead: async () => undefined,
  };
  await executeSalesAction(scoped, "hosts.create", create, delegatedDeps);
  active = false;
  await assert.rejects(
    executeSalesAction(scoped, "hosts.create", create, delegatedDeps),
    (error: unknown) =>
      error instanceof HttpsError && error.code === "permission-denied",
  );
  await assert.rejects(
    executeSalesAction(
      scoped,
      "hosts.update",
      {
        organizerId: "org-1",
        requestId: "req-update-0003",
        expectedRevision: 1,
        patch: {summary: "Should not commit"},
      },
      delegatedDeps,
    ),
    (error: unknown) =>
      error instanceof HttpsError && error.code === "permission-denied",
  );
  assert.equal(db.docs.get("organizerSalesAccounts/org-1")?.revision, 1);
});

test("qualification uses private policy and independent sources", async () => {
  const {db, deps} = fixture();
  await executeSalesAction(employee, "hosts.create", create, deps);
  const rules = [
    {
      ruleId: "example-a",
      claimKey: "identity",
      sourceTypes: ["first_party"],
      confidence: ["high"],
      minimumCount: 1,
      distinctSignalIds: false,
      distinctSourceRoots: false,
      maxAgeDays: 30,
    },
    {
      ruleId: "example-b",
      claimKey: "operation",
      sourceTypes: ["first_party"],
      confidence: ["high"],
      minimumCount: 2,
      distinctSignalIds: true,
      distinctSourceRoots: true,
      maxAgeDays: 30,
    },
  ];
  const policyId = "synthetic-test-policy";
  const version = "v1";
  db.docs.set("salesSettings/qualificationPolicy", seededRecord("salesSettings/qualificationPolicy", {
    schemaVersion: 1,
    classification: "sales_private",
    status: "active",
    policyId,
    version,
    rules,
    policyHash: qualificationPolicyHash({policyId, version, rules}),
  }));
  const base = {
    organizerId: "org-1",
    sourceType: "first_party",
    observedAt: "2026-09-27T00:00:00.000Z",
    confidence: "high",
  };
  for (const [index, claimKey] of [
    "identity",
    "recurrence",
    "operation",
    "operation",
  ].entries()) {
    await executeSalesAction(
      employee,
      "evidence.add",
      {
        ...base,
        claimKey,
        requestId: `req-evidence-${index}`,
        sourceRef: index < 2 ? `source-${index}` : "same-source",
        ...(index >= 2 ? {signalId: `signal-${index}`} : {}),
      },
      deps,
    );
  }
  const qualify = {
    organizerId: "org-1",
    requestId: "req-qualify-1",
    expectedRevision: 1,
    patch: {researchStatus: "qualified"},
  };
  await assert.rejects(
    executeSalesAction(employee, "hosts.update", qualify, deps),
    (error: unknown) =>
      error instanceof HttpsError && error.code === "failed-precondition",
  );
  await executeSalesAction(
    employee,
    "evidence.add",
    {
      ...base,
      claimKey: "operation",
      signalId: "signal-5",
      sourceRef: "new-source",
      requestId: "req-evidence-5",
    },
    deps,
  );
  const result = await executeSalesAction(
    employee,
    "hosts.update",
    qualify,
    deps,
  );
  assert.equal((result.account as Doc).researchStatus, "qualified");
  assert.equal(db.docs.get("organizerSalesAccounts/org-1")?.revision, 2);
});

test("contact read stays scoped and hides endpoints", async () => {
  const {db, deps} = fixture();
  db.docs.set("organizers/org-2", seededRecord("organizers/org-2", {name: "Other Host"}));
  await executeSalesAction(employee, "hosts.create", create, deps);
  await executeSalesAction(
    employee,
    "hosts.create",
    {organizerId: "org-2", requestId: "req-create-0002"},
    deps,
  );
  const created = await executeSalesAction(
    employee,
    "contacts.upsert",
    {
      organizerId: "org-1",
      requestId: "req-contact-1",
      expectedRevision: 0,
      contact: {displayName: "Synthetic Contact"},
      relationship: {
        role: "owner",
        decisionInfluence: "decision_maker",
        primary: true,
        endpoints: [
          {
            kind: "email",
            value: "contact@example.test",
            verificationStatus: "unverified",
          },
        ],
      },
    },
    deps,
  );
  const contactId = (created.contact as Doc).contactId;
  await executeSalesAction(
    employee,
    "contacts.upsert",
    {
      organizerId: "org-2",
      requestId: "req-contact-2",
      expectedRevision: 0,
      contactId,
      linkExisting: true,
      contact: {displayName: "Synthetic Contact"},
      relationship: {
        role: "advisor",
        decisionInfluence: "influencer",
        primary: false,
        endpoints: [
          {kind: "phone", value: "5550100", verificationStatus: "unverified"},
        ],
      },
    },
    deps,
  );
  const scoped: SalesPrincipal = {
    ...employee,
    clientId: "client-1",
    clientAuthUid: "service-1",
    delegationId: "grant-1",
    organizerIds: ["org-1"],
    allowedActions: ["contacts.list"],
    readEndpoints: false,
  };
  const delegatedDeps: SalesServiceDeps = {
    ...deps,
    authorizeInTransaction: async () => undefined,
    authorizeRead: async () => undefined,
  };
  const response = await executeSalesRead(
    scoped,
    "contacts.list",
    {organizerId: "org-1"},
    delegatedDeps,
  );
  assert.equal((response.rows as Doc[]).length, 1);
  assert.equal(
    ((response.rows as Doc[])[0].relationship as Doc).endpoints,
    undefined,
  );
  await assert.rejects(
    executeSalesRead(
      scoped,
      "contacts.list",
      {organizerId: "org-2"},
      delegatedDeps,
    ),
    (error: unknown) =>
      error instanceof HttpsError && error.code === "permission-denied",
  );
});

test("account suppression blocks outbound tasks", async () => {
  const {db, deps} = fixture();
  await executeSalesAction(employee, "hosts.create", create, deps);
  const held = await executeSalesAction(
    employee,
    "accounts.setSuppression",
    {
      organizerId: "org-1",
      requestId: "req-hold-0001",
      expectedRevision: 1,
      status: "suppressed",
      reason: "Business opt-out recorded by employee",
    },
    deps,
  );
  assert.equal((held.account as Doc).suppressionStatus, "suppressed");
  await assert.rejects(
    executeSalesAction(
      employee,
      "tasks.upsert",
      {
        organizerId: "org-1",
        requestId: "req-task-0001",
        expectedRevision: 0,
        task: {
          kind: "follow_up",
          title: "Do not schedule",
          dueAt: null,
          ownerUid: "admin-1",
          status: "open",
        },
      },
      deps,
    ),
    (error: unknown) =>
      error instanceof HttpsError && error.code === "failed-precondition",
  );
  assert.equal(
    [...db.docs.keys()].filter((key) =>
      key.startsWith("salesSuppressionDecisions/"),
    ).length,
    1,
  );
});

test("contact draft review needs linked evidence", async () => {
  const {db, deps} = fixture();
  await executeSalesAction(employee, "hosts.create", create, deps);
  const created = await executeSalesAction(
    employee,
    "contacts.upsert",
    {
      organizerId: "org-1",
      requestId: "req-contact-3",
      expectedRevision: 0,
      contact: {displayName: "Synthetic Contact"},
      relationship: {
        role: "operator",
        decisionInfluence: "operator",
        primary: true,
        endpoints: [
          {
            kind: "email",
            value: "safe@example.test",
            verificationStatus: "unverified",
          },
        ],
      },
    },
    deps,
  );
  const contactId = (created.contact as Doc).contactId as string;
  const evidence = await executeSalesAction(
    employee,
    "evidence.add",
    {
      organizerId: "org-1",
      contactId,
      requestId: "req-evidence-contact-1",
      claimKey: "identity",
      sourceType: "human_note",
      sourceRef: "synthetic:staff-review",
      observedAt: "2026-09-27T00:00:00Z",
      confidence: "medium",
    },
    deps,
  );
  const evidenceId = (evidence.evidence as Doc).evidenceId;
  await assert.rejects(
    executeSalesAction(
      employee,
      "contacts.setContactability",
      {
        organizerId: "org-1",
        contactId,
        requestId: "req-review-0001",
        expectedRevision: 1,
        status: "draft_reviewed",
        reason: "Reviewed for draft only",
        evidenceId: "evidence-missing",
      },
      deps,
    ),
    (error: unknown) =>
      error instanceof HttpsError && error.code === "failed-precondition",
  );
  const review = await executeSalesAction(
    employee,
    "contacts.setContactability",
    {
      organizerId: "org-1",
      contactId,
      requestId: "req-review-0002",
      expectedRevision: 1,
      status: "draft_reviewed",
      reason: "Reviewed for draft only",
      evidenceId,
    },
    deps,
  );
  assert.equal((review.relationship as Doc).sendAuthority, false);
  const task = await executeSalesAction(
    employee,
    "tasks.upsert",
    {
      organizerId: "org-1",
      requestId: "req-task-0002",
      expectedRevision: 0,
      task: {
        kind: "follow_up",
        title: "Prepare a manual draft",
        dueAt: null,
        ownerUid: "admin-1",
        status: "open",
        contactId,
      },
    },
    deps,
  );
  assert.equal((task.task as Doc).contactId, contactId);
  // Explicit removal must be checked as the final persisted value, rather
  // than validating the prior contact and then overwriting it with null.
  await assert.rejects(executeSalesAction(employee, "tasks.upsert", {
    organizerId: "org-1",
    taskId: (task.task as Doc).taskId,
    requestId: "req-task-remove-contact",
    expectedRevision: 1,
    task: {
      kind: "follow_up", title: "Keep reviewed contact", dueAt: null,
      ownerUid: "admin-1", status: "open", contactId: null,
    },
  }, deps), (error: unknown) =>
    error instanceof HttpsError && error.code === "failed-precondition");
  const storedTask = db.docs.get(`salesTasks/${(task.task as Doc).taskId}`);
  assert.equal(storedTask?.contactId, contactId);
  const retained = await executeSalesAction(employee, "tasks.upsert", {
    organizerId: "org-1",
    taskId: (task.task as Doc).taskId,
    requestId: "req-task-retain-contact",
    expectedRevision: 1,
    task: {
      kind: "follow_up", title: "Keep reviewed contact", dueAt: null,
      ownerUid: "admin-1", status: "open",
    },
  }, deps);
  assert.equal((retained.task as Doc).contactId, contactId);

  await executeSalesAction(
    employee,
    "contacts.setContactability",
    {
      organizerId: "org-1",
      contactId,
      requestId: "req-review-0003",
      expectedRevision: 2,
      status: "suppressed",
      reason: "Opted out",
    },
    deps,
  );
  await assert.rejects(
    executeSalesAction(
      employee,
      "tasks.upsert",
      {
        organizerId: "org-1",
        taskId: (task.task as Doc).taskId,
        requestId: "req-task-0003",
        expectedRevision: 2,
        task: {
          kind: "follow_up",
          title: "Blocked after opt-out",
          dueAt: null,
          ownerUid: "admin-1",
          status: "open",
          contactId,
        },
      },
      deps,
    ),
    (error: unknown) =>
      error instanceof HttpsError && error.code === "failed-precondition",
  );
  assert.equal(db.docs.get("organizers/org-1")?.name, "Example Host");
});

test("manual sent-elsewhere log has no provider effect", async () => {
  const {deps} = fixture();
  await executeSalesAction(employee, "hosts.create", create, deps);
  const before = (await executeSalesRead(employee, "hosts.get",
    {organizerId: "org-1"}, deps)).holds as HostHold[];
  assert.match(before.find(({code}) => code === "no_public_handle")!.remedy,
    /outreach\.propose/u);
  await assert.rejects(
    executeSalesAction(
      employee,
      "activities.log",
      {
        organizerId: "org-1",
        requestId: "req-manual-0001",
        type: "outreach_sent_manual",
        occurredAt: "2026-09-27T00:00:00Z",
        note: "Sent separately",
        channel: "email",
      },
      deps,
    ),
    (error: unknown) =>
      error instanceof HttpsError && error.code === "invalid-argument",
  );
  const logged = await executeSalesAction(
    employee,
    "activities.log",
    {
      organizerId: "org-1",
      requestId: "req-manual-0002",
      type: "outreach_sent_manual",
      occurredAt: "2026-09-27T00:00:00Z",
      note: "Sent separately",
      channel: "email",
      attestation: "sent_elsewhere_by_actor",
    },
    deps,
  );
  assert.equal((logged.activity as Doc).outcome, "actor_attested_sent");
  assert.equal((logged.activity as Doc).providerConfirmed, false);
  // Messaged once, a host can't be proposed again, so no hold says to.
  const holds = (await executeSalesRead(employee, "hosts.get",
    {organizerId: "org-1"}, deps)).holds as HostHold[];
  assert.ok(holds.length >= 3);
  assert.doesNotMatch(JSON.stringify(holds), /outreach\.propose/u);
});

test("assistant suggestions require review before qualification", async () => {
  const {db, deps} = fixture();
  await executeSalesAction(employee, "hosts.create", create, deps);
  const rules = [{ruleId: "synthetic-identity", claimKey: "identity",
    sourceTypes: ["first_party"], confidence: ["high"], minimumCount: 1,
    distinctSignalIds: false, distinctSourceRoots: false, maxAgeDays: 30}];
  const policy = {policyId: "synthetic-policy", version: "v1", rules};
  db.docs.set("salesSettings/qualificationPolicy", seededRecord("salesSettings/qualificationPolicy", {...policy,
    schemaVersion: 1, classification: "sales_private", status: "active",
    policyHash: qualificationPolicyHash(policy)}));
  const assistant: SalesPrincipal = {...employee, clientId: "helper",
    clientAuthUid: "service-1", delegationId: "grant-1",
    organizerIds: ["org-1"], allowedActions: ["evidence.propose",
      "evidence.add", "evidence.reviewProposal"]};
  const delegated = {...deps, authorizeRead: async () => undefined,
    authorizeInTransaction: async () => undefined};
  const input = {organizerId: "org-1", requestId: "proposal-request-1",
    claimKey: "identity", sourceType: "first_party",
    sourceRef: "https://example.test/about", observedAt: "2026-09-27T00:00:00Z",
    confidence: "high", excerpt: "Synthetic source observation"};
  const result = await executeSalesAction(assistant,
    "evidence.propose", input, delegated);
  const proposal = result.proposal as Doc;
  assert.equal(proposal.status, "pending");
  assert.equal(proposal.reviewerUid, null);
  assert.equal(proposal.clientId, "helper");
  assert.equal([...db.docs.keys()].filter((k) => k.startsWith("salesEvidence/"))
    .length, 0);
  assert.deepEqual(await executeSalesAction(assistant,
    "evidence.propose", input, delegated), result);
  await assert.rejects(executeSalesAction(assistant, "evidence.propose",
    {...input, organizerId: "org-2"}, delegated), /outside Sales scope/);
  await assert.rejects(executeSalesAction(assistant, "evidence.add",
    {...input, requestId: "direct-review-1"}, delegated), /employee session/);
  const qualify = {organizerId: "org-1", requestId: "qualify-proposal-1",
    expectedRevision: 1, patch: {researchStatus: "qualified"}};
  await assert.rejects(executeSalesAction(employee, "hosts.update", qualify,
    deps), /evidence is incomplete/);
  const review = {organizerId: "org-1", requestId: "review-proposal-1",
    proposalId: proposal.proposalId, expectedRevision: 1, decision: "accept",
    reason: "Checked source and dates"};
  await assert.rejects(executeSalesAction(assistant, "evidence.reviewProposal",
    review, delegated), /employee session/);
  await assert.rejects(executeSalesAction(employee, "evidence.reviewProposal",
    {...review, organizerId: "org-2"}, deps), /not found/);
  const accepted = await executeSalesAction(employee, "evidence.reviewProposal",
    review, deps);
  assert.equal((accepted.proposal as Doc).status, "accepted");
  assert.equal((accepted.evidence as Doc).reviewerUid, employee.uid);
  assert.deepEqual(await executeSalesAction(employee, "evidence.reviewProposal",
    review, deps), accepted);
  await assert.rejects(executeSalesAction(employee, "evidence.reviewProposal",
    {...review, requestId: "review-proposal-2"}, deps), /changed since review/);
  const qualified = await executeSalesAction(employee, "hosts.update", qualify,
    deps);
  assert.equal((qualified.account as Doc).researchStatus, "qualified");
  const ajv = new Ajv({strict: false});
  addFormats(ajv);
  for (const [collection, schema] of [
    ["salesEvidenceProposals", "sales_evidence_proposals"],
    ["salesEvidence", "sales_evidence"],
    ["salesActionReceipts", "sales_action_receipts"],
  ]) {
    const validate = ajv.compile(JSON.parse(readFileSync(path.resolve(__dirname,
      `../../../../contracts/firestore/${schema}.schema.json`), "utf8")));
    for (const [key, value] of db.docs) {
      if (key.startsWith(`${collection}/`)) {
        assert.ok(validate(value), ajv.errorsText(validate.errors));
      }
    }
  }
});

test("expired suggestions fail and rejection stays private", async () => {
  const {db, deps} = fixture();
  await executeSalesAction(employee, "hosts.create", create, deps);
  const proposed = await executeSalesAction(employee, "evidence.propose", {
    organizerId: "org-1", requestId: "expired-proposal-1", claimKey: "other",
    sourceType: "human_note", sourceRef: "synthetic:old-note",
    observedAt: "2026-09-20T00:00:00Z", validThrough: "2026-09-21T00:00:00Z",
    confidence: "low",
  }, deps);
  const review = {organizerId: "org-1", proposalId:
    (proposed.proposal as Doc).proposalId, requestId: "expired-review-1",
  expectedRevision: 1, decision: "accept", reason: "Reviewed"};
  await assert.rejects(executeSalesAction(employee, "evidence.reviewProposal",
    review, deps), /expired/);
  const rejected = await executeSalesAction(employee, "evidence.reviewProposal",
    {...review, decision: "reject"}, deps);
  assert.equal((rejected.proposal as Doc).status, "rejected");
  assert.equal(rejected.evidence, null);
  assert.equal([...db.docs.keys()].filter((k) => k.startsWith("salesEvidence/"))
    .length, 0);
});

test("commercial authority, receipts and stage gates", async () => {
  const {db, deps} = fixture();
  await executeSalesAction(employee, "hosts.create", create, deps);
  const base = {organizerId: "org-1", requestId: "commercial-opportunity-1",
    expectedRevision: 0, fields: {motion: "synthetic", stage: "new_enquiry",
      ownerUid: employee.uid, nextStep: null, nextStepAt: null}};
  const created = await executeSalesAction(employee,
    "opportunities.upsert",
    base, deps);
  const opportunityId = (created.opportunity as Doc).opportunityId as string;
  const pilot = {organizerId: "org-1", opportunityId,
    requestId: "commercial-pilot-1", expectedRevision: 0,
    plan: {status: "draft", workflowId: "synthetic-forms",
      objective: "Test form",
      successMeasures: ["One reviewed form"], startsAt: null, endsAt: null,
      reviewEvidence: null, outcomeEvidence: null}};
  const first = await executeSalesAction(employee,
    "commercial.pilots.upsert",
    pilot, deps);
  assert.deepEqual(
    await executeSalesAction(employee,
      "commercial.pilots.upsert",
      pilot, deps), first);
  assert.equal((first.receipt as Doc).revision, 1);
  await assert.rejects(executeSalesAction(employee, "commercial.pilots.upsert",
    {...pilot, plan: {...pilot.plan,
      objective: "Changed"}}, deps),
  /different sales action material/);
  const delegated = {...employee, clientId: "helper", delegationId: "grant-1",
    organizerIds: ["org-1"], allowedActions: ["commercial.pilots.upsert"]};
  await assert.rejects(executeSalesAction(delegated, "commercial.pilots.upsert",
    pilot, {...deps, authorizeInTransaction: async () => undefined}),
  /employee session/);
  await assert.rejects(executeSalesAction(employee,
    "commercial.pilots.upsert", pilot,
    {...deps, authorizeInTransaction: async () => {
      throw new Error("role revoked");
    }}), /role revoked/);
  await assert.rejects(executeSalesAction(employee,
    "opportunities.upsert", {...base,
      opportunityId, requestId: "pilot-bypass-1", expectedRevision: 1,
      fields: {...base.fields, stage: "pilot_running", nextStep: "Review",
        nextStepAt: "2026-09-29T00:00:00Z"}}, deps),
  /current reviewed or active plan/);
  const lost = {...base, opportunityId, requestId: "lost-opportunity-1",
    expectedRevision: 1, transitionReason: "Timing",
    fields: {...base.fields, stage: "closed_lost"}};
  await executeSalesAction(employee, "opportunities.upsert", lost, deps);
  const reopen = {...base, opportunityId, requestId: "reopen-opportunity-1",
    expectedRevision: 2, transitionReason: "Asked to revisit"};
  await assert.rejects(executeSalesAction(employee,
    "opportunities.upsert", reopen, deps),
  /dated next step/);
  await executeSalesAction(employee, "opportunities.upsert", {...reopen,
    fields: {...base.fields, nextStep: "Arrange call",
      nextStepAt: "2026-09-29T00:00:00Z"}}, deps);
  assert.equal([...db.docs.keys()]
    .filter((k) => k.startsWith("salesOpportunityStageHistory/")).length, 3);
});

test("finance close binds authority, terms and replay", async () => {
  const {db, deps} = fixture();
  const owner = {...employee, roles: ["adminOwner"]};
  await executeSalesAction(owner, "hosts.create", create, deps);
  const fields = {motion: "synthetic", stage: "commercial_discussion",
    ownerUid: owner.uid, nextStep: "Review settlement",
    nextStepAt: "2026-09-29T00:00:00Z"};
  const created = await executeSalesAction(owner, "opportunities.upsert", {
    organizerId: "org-1", opportunityId: "finance-opp",
    requestId: "finance-opportunity-create",
    expectedRevision: 0, fields}, deps);
  const opportunityId = (created.opportunity as Doc).opportunityId as string;
  const quoteId = commercialQuoteId(opportunityId);
  const scope = {classification: "sales_private", organizerId: "org-1",
    opportunityId, quoteId, termVersion: 1};
  db.docs.set(`salesQuotes/${quoteId}`, seededRecord(`salesQuotes/${quoteId}`, {...scope, revision: 3,
    status: "accepted_reviewed", acceptedDecisionId: "finance-acceptance"}));
  db.docs.set(`salesQuoteVersions/${quoteId}-v1`, seededRecord(`salesQuoteVersions/${quoteId}-v1`, {...scope,
    termsHash: "a".repeat(64), terms: {amountMinor: 120000,
      currency: "INR", billingCadence: "one_time"}}));
  db.docs.set("salesCommercialDecisions/finance-acceptance", seededRecord("salesCommercialDecisions/finance-acceptance", {...scope,
    kind: "terms_acceptance_reviewed", termsHash: "a".repeat(64)}));
  db.docs.set("salesEvidence/finance-confirmation", seededRecord("salesEvidence/finance-confirmation", {
    classification: "sales_private", organizerId: "org-1",
    evidenceId: "finance-confirmation", reviewerUid: owner.uid,
    sourceType: "first_party", sourceRef: "synthetic:bank-confirmation",
    observedAt: "2026-09-27T00:00:00Z", validThrough: null}));
  const close = {organizerId: "org-1", opportunityId,
    requestId: "finance-close-request", expectedRevision: 1,
    fields: {...fields, stage: "closed_won", nextStep: null, nextStepAt: null}};
  await assert.rejects(executeSalesAction(owner, "opportunities.upsert",
    close, deps), /finance attestation/);
  const settle = {organizerId: "org-1", opportunityId,
    requestId: "finance-settlement-request", expectedQuoteRevision: 3,
    termVersion: 1, amountMinor: 120000, currency: "INR",
    purpose: "host_subscription", receivedAt: "2026-09-27T00:00:00Z",
    settlementMethod: "bank_transfer", servicePeriod: null,
    settlementReference: "synthetic-bank-123",
    recipientAccountScope: "synthetic-catch-bank",
    evidence: {evidenceId: "finance-confirmation"}};
  const result = await executeSalesAction(owner, "commercial.finance.attest",
    settle, deps);
  assert.deepEqual(await executeSalesAction(owner, "commercial.finance.attest",
    settle, deps), result);
  await assert.rejects(executeSalesAction(employee, "commercial.finance.attest",
    settle, deps), /Owner finance authority/);
  const attestationId = (result.attestation as Doc).attestationId;
  const wonRequest = {...close, financeAttestationId: attestationId};
  const won = await executeSalesAction(owner, "opportunities.upsert",
    wonRequest, deps);
  assert.equal((won.opportunity as Doc).stage, "closed_won");
  assert.deepEqual(await executeSalesAction(owner, "opportunities.upsert",
    wonRequest, deps), won);
  await assert.rejects(executeSalesAction(employee, "opportunities.upsert",
    wonRequest, deps), /Owner finance authority/);
  await assert.rejects(executeSalesAction(owner, "opportunities.upsert",
    wonRequest, {...deps, authorizeInTransaction: async () => {
      throw new HttpsError("permission-denied", "Fresh role revoked");
    }}), /Fresh role revoked/);
  const history = [...db.docs.entries()].filter(([key]) =>
    key.startsWith("salesOpportunityStageHistory/")).map(([, data]) => data);
  assert.equal(history.length, 2);
  assert.equal(history.find((row) => row.toStage === "closed_won")?.reason,
    `manual_host_settlement:${attestationId}`);
  await assert.rejects(executeSalesAction(owner, "opportunities.upsert", {
    ...wonRequest, requestId: "finance-proof-wrong-stage", expectedRevision: 2,
    fields}, deps), /applies only to closed won/);
});

test("privacy restriction blocks replay, reads and recreation", async () => {
  const {db, deps} = fixture();
  await executeSalesAction(employee, "hosts.create", create, deps);
  db.docs.set("salesPrivacyRestrictions/org-1", seededRecord("salesPrivacyRestrictions/org-1", {status: "restricted"}));
  await assert.rejects(
    executeSalesAction(employee, "hosts.create", create, deps),
    /Sales processing is restricted/u);
  await assert.rejects(executeSalesRead(employee, "receipts.get",
    {requestId: create.requestId}, deps), /Sales processing is restricted/u);
  db.docs.delete("organizerSalesAccounts/org-1");
  await assert.rejects(executeSalesAction(employee, "hosts.create",
    {...create, requestId: "new-after-deletion"}, deps),
  /Sales processing is restricted/u);
  assert.equal(db.docs.has("organizerSalesAccounts/org-1"), false);
});


test("history promotion rechecks Owner, account state and replay scope",
  async () => {
    const {db, deps} = fixture();
    const owner = {...employee, roles: ["adminOwner"]};
    const packet = {sourceId: "history-source", contentHash: "a".repeat(64),
      mappingVersion: "history-v1", rows: [{sourceRowId: "row-1",
        organizerId: "org-1", name: "Example Host", researchStatus: "new",
        originalCells: [{column: "Notes", value: "Prior conversation"}]}]};
    const preview = await executeSalesRead(owner, "imports.preview",
      packet, deps);
    const imported = await executeSalesAction(owner, "imports.apply",
      {...packet, requestId: "history-source-import",
        previewHash: preview.previewHash}, deps);
    const history = {sourceId: packet.sourceId, contentHash: packet.contentHash,
      mappingVersion: packet.mappingVersion, promotionVersion: "review-v1",
      rows: [{importId: imported.importId, sourceRowId: "row-1",
        organizerId: "org-1", disposition: "promoted", reason: "Reviewed cell",
        entries: [{sourceColumn: "Notes", sourceValue: "Prior conversation",
          kind: "observation", occurredAt: null, dateSourceColumn: null,
          dateSourceValue: null}]}]};
    const plan = await executeSalesRead(owner, "imports.history.preview",
      history, deps);
    const payload = {...history, requestId: "history-apply-reviewed",
      previewHash: plan.previewHash};
    const result = await executeSalesAction(owner, "imports.history.apply",
      payload, deps);
    assert.equal(result.recordsCreated, 1);
    assert.deepEqual(await executeSalesAction(owner, "imports.history.apply",
      payload, deps), result);
    await assert.rejects(executeSalesAction(employee, "imports.history.apply",
      payload, deps), /Admin Owner finance authority/u);
    await assert.rejects(executeSalesRead(employee, "receipts.get",
      {requestId: payload.requestId}, deps), /Admin Owner finance authority/u);
    await assert.rejects(executeSalesAction(owner, "imports.history.apply",
      payload, {...deps, authorizeInTransaction: async () => {
        assertSalesFinanceAuthority(employee, "imports.history.apply", null);
      }}), /Admin Owner finance authority/u);
    const compensation = await executeSalesRead(owner,
      "imports.compensation.preview",
      {organizerId: "org-1", importId: imported.importId}, deps);
    assert.equal(compensation.mode, "blocked");
    const account = db.docs.get("organizerSalesAccounts/org-1")!;
    for (const state of [{researchStatus: "archived"},
      {suppressionStatus: "held"}]) {
      db.docs.set("organizerSalesAccounts/org-1", seededRecord("organizerSalesAccounts/org-1", {...account, ...state}));
      await assert.rejects(executeSalesAction(owner, "imports.history.apply",
        payload, deps), /active private Sales account/u);
      await assert.rejects(executeSalesRead(owner, "receipts.get",
        {requestId: payload.requestId}, deps), /active private Sales account/u);
    }
    db.docs.set("organizerSalesAccounts/org-1", seededRecord("organizerSalesAccounts/org-1", account));
    db.docs.set("salesPrivacyRestrictions/org-1", seededRecord("salesPrivacyRestrictions/org-1", {status: "restricted"}));
    await assert.rejects(executeSalesAction(owner, "imports.history.apply",
      payload, deps), /Sales processing is restricted/u);
    assert.equal([...db.docs.keys()].filter((key) =>
      key.startsWith("salesImportHistoryRecords/")).length, 1);
  });

// The outreach queue (outreach.ts): leases under the private daily cap, and
// confirmations that log the send and open the follow-up.
const owner: SalesPrincipal = {uid: "owner-1", roles: ["adminOwner"]};
const clearList = async () => ({state: "clear" as const});
function outreachFixture(organizers = 3) {
  const {db, deps} = fixture();
  deps.now = () => new Date("2026-12-21T05:00:00.000Z");
  deps.outreachSuppression = clearList;
  const rules = [{ruleId: "activity", claimKey: "recurrence",
    sourceTypes: ["public_web"], confidence: ["high"], minimumCount: 1,
    distinctSignalIds: false, distinctSourceRoots: false, maxAgeDays: 30}];
  const qualification = {policyId: "synthetic-outreach", version: "v1",
    policyHash: qualificationPolicyHash({policyId: "synthetic-outreach",
      version: "v1", rules})};
  db.docs.set("salesSettings/qualificationPolicy", seededRecord("salesSettings/qualificationPolicy", {schemaVersion: 1,
    classification: "sales_private", status: "active", rules,
    ...qualification}));
  for (let index = 1; index <= organizers; index++) {
    const organizerId = `org-${index}`;
    db.docs.set(`salesEvidence/activity-${index}`, seededRecord(`salesEvidence/activity-${index}`, {
      classification: "sales_private", evidenceId: `activity-${index}`,
      organizerId, contactId: null, claimKey: "recurrence",
      sourceType: "public_web", sourceRef: "https://example.com/events",
      confidence: "high", observedAt: "2026-12-15T00:00:00.000Z",
      validThrough: null}));
    db.docs.set(`organizers/${organizerId}`, seededRecord(`organizers/${organizerId}`, {name: `Lantern Club ${index}`,
      instagramHandle: `lantern.club${index}`}));
    db.docs.set(`organizerSalesAccounts/${organizerId}`, seededRecord(`organizerSalesAccounts/${organizerId}`, {
      classification: "sales_private", organizerId, revision: 1,
      researchStatus: "qualified", suppressionStatus: "clear",
      duplicateReviewRequired: false, qualificationPolicy: qualification}));
    db.docs.set(`salesContactRelationships/${salesRelationshipId(organizerId,
      "contact-1")}`, seededRecord(`salesContactRelationships/${salesRelationshipId(organizerId,
      "contact-1")}`, {classification: "sales_private", organizerId,
      contactId: "contact-1", contactabilityStatus: "draft_reviewed",
      draftReviewEvidenceId: `evidence-${index}`,
      endpoints: [{kind: "email", value: `host${index}@example.com`,
        verificationStatus: "unverified"}]}));
    db.docs.set(`salesEvidence/evidence-${index}`, seededRecord(`salesEvidence/evidence-${index}`, {
      classification: "sales_private", organizerId, contactId: "contact-1",
      observedAt: "2026-12-01T00:00:00.000Z", validThrough: null}));
    db.docs.set(`salesOpportunities/opp-${index}`, seededRecord(`salesOpportunities/opp-${index}`, {schemaVersion: 1,
      classification: "sales_private", opportunityId: `opp-${index}`,
      organizerId, revision: 1, motion: "host", stage: "ready_to_contact",
      ownerUid: "admin-1", nextStep: null, nextStepAt: null,
      stageEnteredAt: "2026-12-01T00:00:00.000Z",
      createdAt: "2026-12-01T00:00:00.000Z",
      updatedAt: "2026-12-01T00:00:00.000Z", updatedBy: "admin-1"}));
    const contentHash = outreachWordingHash(null, `Hello, club ${index}.`);
    db.docs.set(`salesOutreachDrafts/draft-${index}`, seededRecord(`salesOutreachDrafts/draft-${index}`, {
      classification: "sales_private", draftId: `draft-${index}`, organizerId,
      status: "approved", draft: {channel: "message", subject: null,
        text: `Hello, club ${index}.`, contentHash}}));
    db.docs.set(`salesOutreachQueue/draft-${index}`,
      queueEntryForApprovedDraft({draftId: `draft-${index}`, organizerId,
        contactId: "contact-1", opportunityId: `opp-${index}`,
        channel: "message", contentHash},
      `2026-12-20T0${index}:00:00.000Z`, false, null,
      `lantern.club${index}`) as unknown as Doc);
  }
  return {db, deps};
}
const policy = {timeZone: "Asia/Kolkata", rampStartsOn: "2026-12-14",
  startingDailyCap: 1, weeklyIncrease: 1, maximumDailyCap: 5,
  followUpDays: 3};

test("the ramp grows weekly up to its maximum, and is zero before it starts",
  () => {
    assert.equal(dailyNewThreadCap(policy, "2026-12-13"), 0);
    assert.equal(dailyNewThreadCap(policy, "2026-12-14"), 1);
    assert.equal(dailyNewThreadCap(policy, "2026-12-21"), 2);
    assert.equal(dailyNewThreadCap(policy, "2027-06-01"), 5);
    assert.equal(localDate(new Date("2026-12-20T20:00:00.000Z"),
      "Asia/Kolkata"), "2026-12-21");
  });

test("the status counts what holds each message back, and says what to do next",
  async () => {
    const {db, deps} = outreachFixture(4);
    const status = async () => await executeSalesRead(employee,
      "outreach.status", {}, deps) as unknown as {sendable: number;
      blockers: Array<{reason: string; count: number; remedy: string}>;
      next: {reason: string; remedy: string}};
    assert.equal((await status()).next.reason, "policy_not_set");
    await executeSalesAction(owner, "outreach.policy.save", {policy,
      requestId: "req-policy-st", expectedRevision: 0}, deps);
    db.docs.get("organizerSalesAccounts/org-1")!.suppressionStatus =
      "suppressed";
    db.docs.get("organizerSalesAccounts/org-2")!.suppressionStatus = "held";
    db.docs.get("organizers/org-3")!.instagramHandle = "someone.else";
    db.docs.get("salesEvidence/activity-4")!.observedAt =
      "2026-01-01T00:00:00.000Z";
    const held = await status();
    assert.equal(held.sendable, 0);
    assert.deepEqual(held.blockers.map(({reason, count}) => [reason, count])
      .sort(), [["account_suppressed", 2], ["qualification_expired", 1],
      ["recipient_changed", 1]]);
    assert.ok(held.blockers.every((blocker) => blocker.remedy));
    assert.equal(held.next.reason, "waiting_held");
    const {items} = await executeSalesAction(employee, "outreach.next",
      {requestId: "req-next-held", limit: 5}, deps);
    assert.deepEqual(items, [], "a held message is never handed out");
  });

test("a new address needs another review, but never lifts a do-not-contact",
  async () => {
    const {db, deps} = outreachFixture(1);
    const path = `salesContactRelationships/${
      salesRelationshipId("org-1", "contact-1")}`;
    const edit = (requestId: string, value: string) =>
      executeSalesAction(employee, "contacts.upsert", {organizerId: "org-1",
        contactId: "contact-1", requestId, contact: {displayName: "Person"},
        expectedRevision: Number(db.docs.get(path)!.revision),
        relationship: {role: "Founder", decisionInfluence: "unknown",
          primary: true, endpoints: [{kind: "instagram", value,
            verificationStatus: "unverified"}]}}, deps);
    Object.assign(db.docs.get(path)!, {revision: 1, role: "Founder"});
    db.docs.set("salesContacts/contact-1", seededRecord("salesContacts/contact-1", {classification: "sales_private",
      contactId: "contact-1", displayName: "Person", revision: 1}));
    await edit("req-address-1", "https://instagram.com/New.Sample/");
    const changed = db.docs.get(path)!;
    assert.deepEqual([changed.contactabilityStatus,
      changed.draftReviewEvidenceId], ["unknown", null]);
    assert.equal((changed.endpoints as Doc[])[0].value, "new.sample");
    for (const status of ["held", "suppressed"]) {
      Object.assign(db.docs.get(path)!, {contactabilityStatus: status,
        contactabilityReason: "Asked us to stop."});
      await edit(`req-address-${status}`, `person.${status}`);
      const kept = db.docs.get(path)!;
      assert.deepEqual([kept.contactabilityStatus, kept.contactabilityReason],
        [status, "Asked us to stop."]);
    }
  });

test("no policy, no messages; only the Admin Owner saves one", async () => {
  const {db, deps} = outreachFixture();
  await assert.rejects(executeSalesAction(employee, "outreach.next",
    {requestId: "req-next-0001", limit: 5}, deps),
  /outreach policy isn't set/u);
  await assert.rejects(executeSalesAction(employee, "outreach.policy.save",
    {requestId: "req-policy-01", expectedRevision: 0, policy}, deps),
  /Admin Owner/u);
  await assert.rejects(executeSalesAction({...owner, clientId: "cli",
    delegationId: "d", allowedActions: ["outreach.policy.save"],
    organizerIds: []}, "outreach.policy.save",
  {requestId: "req-policy-02", expectedRevision: 0, policy}, deps),
  /Admin Owner|delegation/u);
  await executeSalesAction(owner, "outreach.policy.save",
    {requestId: "req-policy-03", expectedRevision: 0, policy}, deps);
  assert.equal((db.docs.get("salesSettings/outreachPolicy")?.outreach as
    Doc).maximumDailyCap, 5);
  await assert.rejects(executeSalesAction(owner, "outreach.policy.save",
    {requestId: "req-policy-04", expectedRevision: 0, policy}, deps),
  /changed since review/u);
});

test("next hands out the text to send, link included, and holds a changed link",
  async () => {
    const {db, deps} = outreachFixture();
    const url = "https://example.test/go/Ab3dEf6hIj9k";
    const linkId = personalLinkId("salesOutreach", "draft-1");
    const trackedLink = {linkId, url};
    db.docs.set(`trackedLinks/${linkId}`, seededRecord(`trackedLinks/${linkId}`, {audience: "personal",
      token: "Ab3dEf6hIj9k", expiresAt: "2027-04-19T00:00:00.000Z"}));
    db.docs.set("salesOutreachDrafts/draft-1", seededRecord("salesOutreachDrafts/draft-1", {
      ...db.docs.get("salesOutreachDrafts/draft-1"),
      trackedLink: {...trackedLink, expiresAt: "2027-04-19T00:00:00.000Z"}}));
    db.docs.set("salesOutreachQueue/draft-1", seededRecord("salesOutreachQueue/draft-1", {
      ...db.docs.get("salesOutreachQueue/draft-1"), trackedLink}));
    // Draft 2's link was swapped after approval.
    db.docs.set("salesOutreachDrafts/draft-2", seededRecord("salesOutreachDrafts/draft-2", {
      ...db.docs.get("salesOutreachDrafts/draft-2"),
      trackedLink: {linkId: "b".repeat(64),
        url: "https://example.test/go/Zz3dEf6hIj9k",
        expiresAt: "2027-04-19T00:00:00.000Z"}}));
    await executeSalesAction(owner, "outreach.policy.save",
      {requestId: "req-policy-01", expectedRevision: 0, policy}, deps);
    const next = await executeSalesAction(employee, "outreach.next",
      {requestId: "req-next-0001", limit: 5}, deps);
    const items = next.items as Doc[];
    assert.deepEqual([items[0].text, items[0].approvedText, items[0].link],
      [`Hello, club 1.\n\n${url}`, "Hello, club 1.", url]);
    assert.deepEqual((next.held as Doc[]).find((row) =>
      row.draftId === "draft-2")?.reason, "draft_changed");
    // A draft recorded before links carries none and still goes out.
    assert.deepEqual([items[1].draftId, items[1].text, items[1].link],
      ["draft-3", "Hello, club 3.", null]);

    // The receipt keeps the link's id, never its address. While the link's
    // record is kept, reading or repeating the request gives the link again.
    const receipts = () => JSON.stringify([...db.docs.entries()].filter(
      ([key]) => key.startsWith("salesActionReceipts/")));
    assert.equal(receipts().includes("Ab3dEf6hIj9k"), false);
    const again = async () => [
      (await executeSalesAction(employee, "outreach.next",
        {requestId: "req-next-0001", limit: 5}, deps)).items as Doc[],
      ((await executeSalesRead(employee, "receipts.get",
        {requestId: "req-next-0001"}, deps)).receipt as Doc).items as Doc[]];
    for (const kept of await again()) {
      assert.match(String(kept[0].link), /\/go\/Ab3dEf6hIj9k$/u);
      assert.equal(kept[0].text, `Hello, club 1.\n\n${kept[0].link}`);
      assert.equal("linkId" in kept[0], false);
      assert.deepEqual(kept[1], items[1]);
    }
    db.docs.delete(`trackedLinks/${linkId}`);
    for (const kept of await again()) {
      assert.deepEqual([kept[0].text, kept[0].link, kept[0].linkDeleted],
        [null, null, true], "nothing to send without its link");
      assert.deepEqual(kept[1], items[1]);
    }

    // Status shows the link only to whoever holds the message.
    const status = await executeSalesRead(employee, "outreach.status", {},
      deps);
    const other = await executeSalesRead({uid: "admin-2", roles: ["admin"]},
      "outreach.status", {}, deps);
    assert.equal(JSON.stringify(other).includes("Ab3dEf6hIj9k"), false);
    // Its holder can pick the message up again, unless it may no longer send.
    assert.equal((status.inHand as Doc[])[0].link, url);
    const drafter = await executeSalesRead({...employee,
      allowedActions: ["outreach.status"]}, "outreach.status", {}, deps);
    assert.deepEqual((drafter.inHand as Doc[]).map((row) =>
      [row.draftId, row.leaseExpired, row.text]),
    [["draft-1", true, undefined], ["draft-3", true, undefined]]);
    assert.equal(JSON.stringify(drafter).includes("Ab3dEf6hIj9k"), false);
    const confirmed = await executeSalesAction(employee, "outreach.confirm",
      {requestId: "req-confirm-1", organizerId: "org-1", draftId: "draft-1",
        outcome: "sent", occurredAt: "2026-12-21T04:59:00.000Z"}, deps);
    assert.equal(JSON.stringify(confirmed).includes("Ab3dEf6hIj9k"), false);
    // Sent, its activity logged and its deal moved: only the draft and its
    // queue entry hold the address.
    assert.deepEqual([...db.docs.entries()].filter(([, doc]) =>
      JSON.stringify(doc).includes("Ab3dEf6hIj9k")).map(([key]) => key).sort(),
    ["salesOutreachDrafts/draft-1", "salesOutreachQueue/draft-1"]);
  });

test("a held message shows only to its holder, while the lease lasts",
  async () => {
    const {db, deps} = outreachFixture(1);
    const url = "https://example.test/go/Ab3dEf6hIj9k";
    const trackedLink = {linkId: personalLinkId("salesOutreach", "draft-1"),
      url};
    for (const path of ["salesOutreachDrafts/draft-1",
      "salesOutreachQueue/draft-1"]) {
      db.docs.set(path, {...db.docs.get(path), trackedLink: {...trackedLink,
        expiresAt: "2027-04-19T00:00:00.000Z"}});
    }
    await executeSalesAction(owner, "outreach.policy.save",
      {requestId: "req-policy-01", expectedRevision: 0, policy}, deps);
    const {items} = await executeSalesAction(employee, "outreach.next",
      {requestId: "req-next-0001", limit: 1}, deps);
    const until = Date.parse(String((items as Doc[])[0].leaseExpiresAt));
    const inHand = async (principal: SalesPrincipal, at: number) =>
      (await executeSalesRead(principal, "outreach.status", {},
        {...deps, now: () => new Date(at)})).inHand as Doc[];
    const shown = (rows: Doc[]) => rows.map((row) =>
      [row.draftId, row.text, row.link, row.leaseExpired]);

    assert.deepEqual(shown(await inHand(employee, until - 1000)),
      [["draft-1", `Hello, club 1.\n\n${url}`, url, false]]);
    // Access removed mid-lease, then the lease ended: still to be reported,
    // with nothing left to send.
    const report = [["draft-1", undefined, undefined, true]];
    assert.deepEqual(shown(await inHand({...employee,
      allowedActions: ["outreach.status"]}, until - 1000)), report);
    assert.deepEqual(shown(await inHand(employee, until + 1000)), report);
    // Held by someone else.
    assert.deepEqual(await inHand({uid: "admin-2", roles: ["admin"]},
      until - 1000), []);
  });

test("a receipt with a link needs the permission to send", async () => {
  const {deps} = outreachFixture();
  await executeSalesAction(owner, "outreach.policy.save",
    {requestId: "req-policy-01", expectedRevision: 0, policy}, deps);
  await executeSalesAction(employee, "outreach.next",
    {requestId: "req-next-0001", limit: 5}, deps);
  const read = (allowedActions: string[]) => executeSalesRead(
    {...employee, allowedActions}, "receipts.get",
    {requestId: "req-next-0001"}, deps);
  await assert.rejects(read(["receipts.get"]), /outside delegation/u);
  assert.ok((await read(["receipts.get", "outreach.next"])).receipt);
});

test("next leases up to the cap of new conversations, one per organizer",
  async () => {
    const {db, deps} = outreachFixture();
    await executeSalesAction(owner, "outreach.policy.save",
      {requestId: "req-policy-01", expectedRevision: 0, policy}, deps);
    const first = await executeSalesAction(employee, "outreach.next",
      {requestId: "req-next-0001", limit: 5}, deps);
    const items = first.items as Doc[];
    assert.deepEqual(items.map((item) => [item.draftId, item.channel,
      item.instagramHandle, item.newThread]), [
      ["draft-1", "instagram_dm", "lantern.club1", true],
      ["draft-2", "instagram_dm", "lantern.club2", true],
    ], "the cap on 21 Dec is two new conversations");
    assert.equal(items[0].text, "Hello, club 1.");
    assert.deepEqual((first.held as Doc[]).map((row) => row.reason),
      ["daily_cap_reached"]);
    assert.deepEqual(first.quota, {date: "2026-12-21",
      timeZone: "Asia/Kolkata", cap: 2, used: 2, left: 0});
    assert.equal(db.docs.get("salesOutreachQueue/draft-1")?.state, "leased");

    // A second agent sees nothing new: the leases hold and the cap is spent.
    const other = await executeSalesAction({uid: "admin-2", roles: ["admin"]},
      "outreach.next", {requestId: "req-next-0002", limit: 5}, deps);
    assert.deepEqual(other.items, []);

    // Replaying the same request returns the same lease, writing nothing.
    const replay = await executeSalesAction(employee, "outreach.next",
      {requestId: "req-next-0001", limit: 5}, deps);
    assert.deepEqual(replay.items, first.items);
  });

test("a send logs the activity, opens the follow-up and moves the stage",
  async () => {
    const {db, deps} = outreachFixture(1);
    await executeSalesAction(owner, "outreach.policy.save",
      {requestId: "req-policy-01", expectedRevision: 0, policy}, deps);
    await executeSalesAction(employee, "outreach.next",
      {requestId: "req-next-0001", limit: 1}, deps);
    await assert.rejects(executeSalesAction({uid: "admin-2", roles: ["admin"]},
      "outreach.confirm", {requestId: "req-confirm-1", organizerId: "org-1",
        draftId: "draft-1", outcome: "sent",
        occurredAt: "2026-12-21T04:59:00.000Z"}, deps),
    /isn't leased to you/u);
    const result = await executeSalesAction(employee, "outreach.confirm",
      {requestId: "req-confirm-2", organizerId: "org-1", draftId: "draft-1",
        outcome: "sent", occurredAt: "2026-12-21T04:59:00.000Z"}, deps);
    const message = result.message as Doc;
    assert.equal(message.state, "sent");
    assert.equal(message.opportunityStage, "contacted");
    const activity = db.docs.get(`salesActivities/${message.activityId}`);
    assert.deepEqual([activity?.type, activity?.channel, activity?.draftId,
      activity?.recipientType, activity?.providerConfirmed], [
      "outreach_sent_manual", "instagram_dm", "draft-1",
      "organizer_account", false]);
    const task = db.docs.get(`salesTasks/${message.followUpTaskId}`);
    assert.deepEqual([task?.kind, task?.status, task?.dueAt], ["follow_up",
      "open", "2026-12-24T04:59:00.000Z"]);
    const opportunity = db.docs.get("salesOpportunities/opp-1");
    assert.deepEqual([opportunity?.stage, opportunity?.nextStepAt],
      ["contacted", "2026-12-24T04:59:00.000Z"]);
    assert.equal([...db.docs.keys()].filter((key) =>
      key.startsWith("salesOpportunityStageHistory/")).length, 1);
    await assert.rejects(executeSalesAction(employee, "outreach.confirm",
      {requestId: "req-confirm-3", organizerId: "org-1", draftId: "draft-1",
        outcome: "sent", occurredAt: "2026-12-21T04:59:00.000Z"}, deps),
    /isn't leased to you/u, "a message is confirmed once");

    // A later draft to the same organizer is a follow-up, outside the cap.
    db.docs.set("salesOutreachDrafts/draft-9", seededRecord("salesOutreachDrafts/draft-9", {
      classification: "sales_private", draftId: "draft-9",
      organizerId: "org-1", status: "approved", draft: {channel: "message",
        subject: null, text: "A second note.",
        contentHash: outreachWordingHash(null, "A second note.")}}));
    db.docs.set("salesOutreachQueue/draft-9", queueEntryForApprovedDraft({
      draftId: "draft-9", organizerId: "org-1", contactId: "contact-1",
      opportunityId: "opp-1", channel: "message",
      contentHash: outreachWordingHash(null, "A second note."),
    }, "2026-12-21T05:00:00.000Z", false, null, "lantern.club1") as
      unknown as Doc);
    const next = await executeSalesAction(employee, "outreach.next",
      {requestId: "req-next-0002", limit: 1}, deps);
    assert.deepEqual((next.items as Doc[]).map((item) =>
      [item.draftId, item.newThread]), [["draft-9", false]]);
  });

test("not sending gives the place back; an unreported message is never re-sent",
  async () => {
    const {deps} = outreachFixture(2);
    await executeSalesAction(owner, "outreach.policy.save", {
      requestId: "req-policy-01", expectedRevision: 0,
      policy: {...policy, weeklyIncrease: 0}}, deps);
    const first = await executeSalesAction(employee, "outreach.next",
      {requestId: "req-next-0001", limit: 5}, deps);
    assert.deepEqual((first.items as Doc[]).map((item) => item.draftId),
      ["draft-1"]);
    await assert.rejects(executeSalesAction(employee, "outreach.confirm",
      {requestId: "req-confirm-1", organizerId: "org-1", draftId: "draft-1",
        outcome: "not_sent", occurredAt: "2026-12-21T04:59:00.000Z"}, deps),
    /reason goes with not_sent/u);
    await executeSalesAction(employee, "outreach.confirm",
      {requestId: "req-confirm-2", organizerId: "org-1", draftId: "draft-1",
        outcome: "not_sent", reason: "recipient_unavailable",
        occurredAt: "2026-12-21T04:59:00.000Z"}, deps);
    const second = await executeSalesAction(employee, "outreach.next",
      {requestId: "req-next-0002", limit: 5}, deps);
    assert.deepEqual((second.items as Doc[]).map((item) => item.draftId),
      ["draft-2"], "the place draft-1 gave back goes to draft-2");

    deps.now = () => new Date("2026-12-21T06:00:00.000Z");
    const colleague: SalesPrincipal = {uid: "admin-2", roles: ["admin"]};
    const later = await executeSalesAction(colleague, "outreach.next",
      {requestId: "req-next-0003", limit: 5}, deps);
    assert.deepEqual(later.items, [], "it may have been sent already");
    assert.equal((later.quota as Doc).used, 1, "its place stays taken");
    const status = await executeSalesRead(colleague, "outreach.status", {},
      deps) as Doc;
    assert.deepEqual([status.waiting, status.leased], [0, 0]);
    assert.deepEqual(status.unconfirmed, {count: 1, items: [{
      draftId: "draft-2", organizerId: "org-2",
      organizerName: "Lantern Club 2", instagramHandle: "lantern.club2",
      channel: "instagram_dm", leasedAt: "2026-12-21T05:00:00.000Z"}]});
  });

/** One message handed to an agent whose lease has since run out. */
async function unreportedFixture() {
  const {db, deps} = outreachFixture(1);
  deps.authorizeInTransaction = async () => undefined;
  deps.authorizeRead = async () => undefined;
  await executeSalesAction(owner, "outreach.policy.save",
    {requestId: "req-policy-01", expectedRevision: 0, policy}, deps);
  await executeSalesAction(queueAgent, "outreach.next",
    {requestId: "req-next-0001", limit: 1}, deps);
  const message = {organizerId: "org-1", draftId: "draft-1",
    occurredAt: "2026-12-21T05:00:00.000Z"};
  await assert.rejects(executeSalesAction(employee, "outreach.confirm",
    {...message, requestId: "req-early-001", outcome: "send_again"}, deps),
  /isn't leased to you/u, "the agent still has time to report");
  deps.now = () => new Date("2026-12-21T06:00:00.000Z");
  return {db, deps, message};
}

test("an employee who finds an unreported message was sent records it",
  async () => {
    const {db, deps, message} = await unreportedFixture();
    const sent = (await executeSalesAction(employee, "outreach.confirm",
      {...message, requestId: "req-check-001", outcome: "sent"}, deps))
      .message as Doc;
    assert.equal(sent.state, "sent");
    const activity = db.docs.get(`salesActivities/${sent.activityId}`);
    assert.equal(activity?.occurredAt, "2026-12-21T05:00:00.000Z");
    assert.match(String(activity?.note), /employee checked and recorded it/u);
  });

test("only an employee puts an unreported message back in the queue",
  async () => {
    const {db, deps, message} = await unreportedFixture();
    await assert.rejects(executeSalesAction(queueAgent, "outreach.confirm",
      {...message, requestId: "req-again-001", outcome: "send_again"}, deps),
    /Only an employee can send a message again/u);
    const status = await executeSalesRead(queueAgent, "outreach.status", {},
      deps) as Doc;
    assert.deepEqual(status.unconfirmed, {count: 1, items: []},
      "an agent gets the count, not the list");
    await executeSalesAction(employee, "outreach.confirm",
      {...message, requestId: "req-again-002", outcome: "send_again"}, deps);
    const entry = db.docs.get("salesOutreachQueue/draft-1");
    assert.deepEqual([entry?.state, entry?.lease, entry?.newThreadDate],
      ["ready", null, null]);
    await assert.rejects(executeSalesAction(queueAgent, "outreach.confirm",
      {...message, requestId: "req-late-0001", outcome: "sent"}, deps),
    /isn't leased to you/u, "the old lease is over");
    const next = await executeSalesAction(employee, "outreach.next",
      {requestId: "req-next-0002", limit: 1}, deps);
    assert.deepEqual((next.items as Doc[]).map((item) => item.draftId),
      ["draft-1"]);
  });

test("the agent that sent a message may still report it late", async () => {
  const {deps, message} = await unreportedFixture();
  const sent = await executeSalesAction(queueAgent, "outreach.confirm",
    {...message, requestId: "req-late-0001", outcome: "sent"}, deps);
  assert.equal((sent.message as Doc).state, "sent");
});

test("a message is held, not leased, when anything about it changed",
  async () => {
    const {db, deps} = outreachFixture(5);
    await executeSalesAction(owner, "outreach.policy.save", {
      requestId: "req-policy-01", expectedRevision: 0,
      policy: {...policy, startingDailyCap: 5}}, deps);
    db.docs.set("organizerSalesAccounts/org-1", seededRecord("organizerSalesAccounts/org-1", {
      ...db.docs.get("organizerSalesAccounts/org-1"),
      suppressionStatus: "held"}));
    db.docs.set("salesOutreachDrafts/draft-2", seededRecord("salesOutreachDrafts/draft-2", {
      ...db.docs.get("salesOutreachDrafts/draft-2"), status: "pending_review"}));
    db.docs.set("organizers/org-3", seededRecord("organizers/org-3", {name: "Lantern Club 3"}));
    db.docs.set("salesPrivacyRestrictions/org-4", seededRecord("salesPrivacyRestrictions/org-4", {organizerId: "org-4"}));
    deps.outreachSuppression = async (_reader, _db, organizer) =>
      organizer.name === "Lantern Club 5" ?
        {state: "suppressed", match: {caseId: "case-1", reason: "x",
          ref: {} as FirebaseFirestore.DocumentReference, data: {}}} :
        {state: "clear"};
    const result = await executeSalesAction(employee, "outreach.next",
      {requestId: "req-next-0001", limit: 5}, deps);
    assert.deepEqual(result.items, []);
    assert.deepEqual((result.held as Doc[]).map((row) =>
      [row.draftId, row.reason]), [
      ["draft-1", "account_suppressed"],
      ["draft-2", "draft_changed"],
      ["draft-3", "no_recipient"],
      ["draft-4", "privacy_restricted"],
      ["draft-5", "listing_suppressed"],
    ]);
  });

test("a message waits when its activity evidence has gone stale", async () => {
  const {db, deps} = outreachFixture(2);
  await executeSalesAction(owner, "outreach.policy.save", {
    requestId: "req-policy-01", expectedRevision: 0,
    policy: {...policy, startingDailyCap: 5}}, deps);
  db.docs.set("salesEvidence/activity-1", seededRecord("salesEvidence/activity-1", {
    ...db.docs.get("salesEvidence/activity-1"),
    observedAt: "2026-10-01T00:00:00.000Z"}));
  const result = await executeSalesAction(employee, "outreach.next",
    {requestId: "req-next-0001", limit: 5}, deps);
  assert.deepEqual((result.items as Doc[]).map((row) => row.draftId),
    ["draft-2"]);
  assert.deepEqual((result.held as Doc[]).map((row) =>
    [row.draftId, row.reason]), [["draft-1", "qualification_expired"]]);
});

const holdRules = [{ruleId: "activity", claimKey: "recurrence" as const,
  sourceTypes: ["first_party", "public_web"], confidence: ["high", "medium"],
  minimumCount: 1, distinctSignalIds: false, distinctSourceRoots: false,
  maxAgeDays: 30, signalIds: ["event-seen"], observedOnly: true}];
const holds = [{holdId: "adjacent", claimKey: "other",
  signalIds: ["watch-a"], confidence: ["high", "medium"]}];
const holdPolicy = {schemaVersion: 1, classification: "sales_private",
  status: "active", policyId: "synthetic-holds", version: "v1",
  rules: holdRules, holds, policyHash: qualificationPolicyHash({
    policyId: "synthetic-holds", version: "v1", rules: holdRules, holds})};

test("rules can count only some signals, and only observed evidence", () => {
  const row = {classification: "sales_private", organizerId: "org-1",
    contactId: null, claimKey: "recurrence", sourceType: "public_web",
    sourceRef: "https://example.com/a", confidence: "high",
    observedAt: "2026-12-10T00:00:00.000Z", validThrough: null};
  const at = "2026-12-20T00:00:00.000Z";
  const check = (rows: Doc[]) =>
    evaluateQualification(holdPolicy, "org-1", rows, at).qualified;
  assert.equal(check([{...row, signalId: "other-signal"}]), false);
  assert.equal(check([{...row, signalId: "event-seen", basis: "inferred"}]),
    false);
  assert.equal(check([{...row, signalId: "event-seen"}]), true);
  assert.equal(check([{...row, signalId: "event-seen",
    observedAt: "2026-11-01T00:00:00.000Z"}]), false, "older than 30 days");
  // A policy written before holds keeps its hash.
  const {holds: _unused, ...withoutHolds} = holdPolicy;
  void _unused;
  assert.equal(qualificationPolicyHash(withoutHolds),
    qualificationPolicyHash({policyId: "synthetic-holds", version: "v1",
      rules: holdRules}));
  assert.equal(matchingHold(holdPolicy, "org-1",
    [{...row, claimKey: "other", signalId: "watch-a", evidenceId: "e-1"}], at)
    ?.holdId, "adjacent");
  assert.equal(matchingHold(holdPolicy, "org-1",
    [{...row, claimKey: "other", signalId: "watch-a", confidence: "low"}], at),
  null, "low confidence does not hold");
});

test("evidence that meets a hold holds the account until it is corrected",
  async () => {
    const {db, deps} = fixture();
    await executeSalesAction(employee, "hosts.create", create, deps);
    db.docs.set("salesSettings/qualificationPolicy", seededRecord("salesSettings/qualificationPolicy", holdPolicy));
    const evidence = {organizerId: "org-1", claimKey: "other",
      sourceType: "public_web", sourceRef: "https://example.com/about",
      observedAt: "2026-09-27T00:00:00.000Z", confidence: "high"};
    const quiet = await executeSalesAction(employee, "evidence.add", {
      ...evidence, requestId: "req-evidence-1", signalId: "unrelated"}, deps);
    assert.equal(quiet.hold, undefined);
    assert.equal(db.docs.get("organizerSalesAccounts/org-1")
      ?.suppressionStatus, "clear");
    const held = await executeSalesAction(employee, "evidence.add", {
      ...evidence, requestId: "req-evidence-2", signalId: "watch-a"}, deps);
    const account = db.docs.get("organizerSalesAccounts/org-1")!;
    assert.equal(account.suppressionStatus, "held");
    assert.equal(account.revision, 2);
    const decision = db.docs.get(`salesSuppressionDecisions/${
      (held.hold as Doc).decisionId}`)!;
    assert.equal(decision.status, "held");
    assert.equal(decision.evidenceId, (held.evidence as Doc).evidenceId);
    await assert.rejects(executeSalesAction(employee,
      "accounts.setSuppression", {organizerId: "org-1",
        requestId: "req-clear-0001", expectedRevision: 2, status: "clear",
        reason: "Reviewed"}, deps), /policy hold still applies/u);
    // Correcting the evidence lifts the block on clearing it.
    db.docs.set(`salesEvidence/${(held.evidence as Doc).evidenceId}`, seededRecord(`salesEvidence/${(held.evidence as Doc).evidenceId}`, {
      ...db.docs.get(`salesEvidence/${(held.evidence as Doc).evidenceId}`),
      validThrough: "2026-09-27T12:00:00.000Z"}));
    await executeSalesAction(employee, "accounts.setSuppression", {
      organizerId: "org-1", requestId: "req-clear-0002", expectedRevision: 2,
      status: "clear", reason: "Reviewed"}, deps);
  });

const queueAgent: SalesPrincipal = {uid: "admin-1", roles: ["admin"],
  clientId: "agent-a", clientAuthUid: "agent-a-uid", delegationId: "queue-a",
  allowedActions: ["outreach.status", "outreach.next", "outreach.confirm"],
  organizerIds: [], queueWide: true, readEndpoints: false};

test("a queue-wide agent works the whole queue, and only the queue",
  async () => {
    const {deps} = outreachFixture(2);
    // The gateway's live delegation check, which the service requires.
    const checked: string[] = [];
    deps.authorizeInTransaction = async (_tx, _db, principal, action) => {
      checked.push(`${principal.clientId}:${action}`);
    };
    deps.authorizeRead = async () => undefined;
    await executeSalesAction(owner, "outreach.policy.save", {
      requestId: "req-policy-01", expectedRevision: 0,
      policy: {...policy, startingDailyCap: 5}}, deps);
    const leased = await executeSalesAction(queueAgent, "outreach.next",
      {requestId: "req-next-0001", limit: 5}, deps);
    assert.deepEqual((leased.items as Doc[]).map((row) =>
      [row.draftId, row.channel]), [["draft-1", "instagram_dm"],
      ["draft-2", "instagram_dm"]]);
    // Another agent acting for the same employee holds no lease.
    await assert.rejects(executeSalesAction({...queueAgent,
      clientId: "agent-b", delegationId: "queue-b"}, "outreach.confirm",
    {requestId: "req-confirm-1", organizerId: "org-1", draftId: "draft-1",
      outcome: "sent", occurredAt: "2026-12-21T04:59:00.000Z"}, deps),
    /isn't leased to you/u);
    await assert.rejects(executeSalesAction(employee, "outreach.confirm",
      {requestId: "req-confirm-2", organizerId: "org-1", draftId: "draft-1",
        outcome: "sent", occurredAt: "2026-12-21T04:59:00.000Z"}, deps),
    /isn't leased to you/u, "nor does the employee's own session");
    const sent = await executeSalesAction(queueAgent, "outreach.confirm",
      {requestId: "req-confirm-3", organizerId: "org-1", draftId: "draft-1",
        outcome: "sent", occurredAt: "2026-12-21T04:59:00.000Z"}, deps);
    assert.equal((sent.message as Doc).state, "sent");
    assert.ok(checked.includes("agent-a:outreach.next"));
    await assert.rejects(executeSalesAction({...queueAgent,
      allowedActions: [...queueAgent.allowedActions!, "tasks.upsert"]},
    "tasks.upsert", {organizerId: "org-1", requestId: "req-task-0001",
      expectedRevision: 0, task: {kind: "research", title: "Look again",
        dueAt: "2026-12-22T00:00:00.000Z", status: "open",
        ownerUid: "admin-1"}}, deps),
    /covers only the outreach queue/u);
  });

test("the Admin Owner saves the qualification policy and the server hashes it",
  async () => {
    const {db, deps} = fixture();
    const policyInput = {policyId: "synthetic-saved", version: "v1",
      rules: holdRules, holds};
    const save = (requestId: string, expectedRevision: number,
      policyValue: Record<string, unknown> = policyInput) =>
      executeSalesAction(owner, "qualification.policy.save",
        {requestId, expectedRevision, policy: policyValue}, deps);
    await assert.rejects(executeSalesAction(employee,
      "qualification.policy.save", {requestId: "req-qual-0001",
        expectedRevision: 0, policy: policyInput}, deps), /Admin Owner/u);
    const saved = await save("req-qual-0002", 0);
    const stored = db.docs.get("salesSettings/qualificationPolicy")!;
    assert.equal(stored.policyHash, qualificationPolicyHash(policyInput));
    assert.equal(stored.revision, 1);
    assert.equal((saved.policy as Doc).policyHash, stored.policyHash);
    // The stored document still reads as a valid policy.
    assert.equal(matchingHold(stored, "org-1", [], "2026-09-28T00:00:00.000Z"),
      null);
    await assert.rejects(save("req-qual-0003", 0), /changed since review/u);
    await assert.rejects(save("req-qual-0004", 1, {...policyInput,
      rules: [{...holdRules[0], maxAgeDays: 10}]}), /new version/u);
    await save("req-qual-0005", 1, {...policyInput, version: "v2",
      rules: [{...holdRules[0], maxAgeDays: 10}]});
    assert.equal(db.docs.get("salesSettings/qualificationPolicy")?.revision, 2);
    await assert.rejects(save("req-qual-0006", 2, {...policyInput,
      version: "v3", policyHash: "0".repeat(64)}));
  });

test("only the Admin Owner saves templates, and status shows them",
  async () => {
    const {db, deps} = outreachFixture(1);
    const templates = [{templateId: "example-cta", kind: "cta",
      text: "Example closing line.", offer: null}];
    await assert.rejects(executeSalesAction(employee,
      "outreach.templates.save", {requestId: "req-templates-1",
        expectedRevision: 0, templates}, deps), /Admin Owner/u);
    await assert.rejects(executeSalesAction(owner, "outreach.templates.save",
      {requestId: "req-templates-2", expectedRevision: 0,
        templates: [...templates, ...templates]}, deps), /its own id/u);
    await assert.rejects(executeSalesAction(owner, "outreach.templates.save",
      {requestId: "req-templates-3", expectedRevision: 0,
        templates: [{...templates[0], offer: "founding_place"}]}, deps),
    /Only a capability template/u);
    await executeSalesAction(owner, "outreach.templates.save",
      {requestId: "req-templates-4", expectedRevision: 0, templates}, deps);
    const stored = db.docs.get("salesSettings/outreachTemplates") as Doc;
    assert.equal(stored.revision, 1);
    assert.equal(stored.updatedBy, owner.uid);
    await assert.rejects(executeSalesAction(owner, "outreach.templates.save",
      {requestId: "req-templates-5", expectedRevision: 0, templates}, deps),
    /changed since review/u);
    const status = await executeSalesRead(employee, "outreach.status", {},
      deps);
    assert.deepEqual(status.templates, {revision: 1, items: templates});
  });

test("a founding message is handed out only while its city has places",
  async () => {
    const {db, deps} = outreachFixture(1);
    await executeSalesAction(owner, "outreach.policy.save", {
      requestId: "req-policy-01", expectedRevision: 0, policy}, deps);
    db.docs.set("salesOutreachQueue/draft-1", seededRecord("salesOutreachQueue/draft-1", {
      ...db.docs.get("salesOutreachQueue/draft-1"), foundingOffer: true}));
    db.docs.set("organizers/org-1", seededRecord("organizers/org-1", {...db.docs.get("organizers/org-1"),
      locationMarketId: "in-mh-mumbai"}));
    const offer = {schemaVersion: 1, marketId: "in-mh-mumbai", revision: 1,
      cap: 50, endsAtMillis: null, trialDays: 90, takenCount: 50,
      openedAtMillis: 1, lastPlaceAtMillis: 2, reason: "Example reason",
      updatedByUid: "owner", updatedAtMillis: 1};
    db.docs.set("foundingHostOffers/in-mh-mumbai", seededRecord("foundingHostOffers/in-mh-mumbai", offer));
    const soldOut = await executeSalesAction(employee, "outreach.next",
      {requestId: "req-next-0001", limit: 5}, deps);
    assert.deepEqual(soldOut.items, []);
    assert.deepEqual((soldOut.held as Doc[]).map((row) => row.reason),
      ["founding_places_gone"]);
    db.docs.set("foundingHostOffers/in-mh-mumbai", seededRecord("foundingHostOffers/in-mh-mumbai", {...offer, takenCount: 3}));
    const open = await executeSalesAction(employee, "outreach.next",
      {requestId: "req-next-0002", limit: 5}, deps);
    assert.deepEqual((open.items as Doc[]).map((item) => item.draftId),
      ["draft-1"]);
  });

test("a logged reply closes the follow-up and moves the deal on",
  async () => {
    const {db, deps} = outreachFixture(1);
    // The queue fixture's account is the minimum outreach reads; the log
    // reads the whole account, so start from one Sales created.
    const full = fixture();
    await executeSalesAction(employee, "hosts.create", create, full.deps);
    db.docs.set("organizerSalesAccounts/org-1", seededRecord("organizerSalesAccounts/org-1", {
      ...full.db.docs.get("organizerSalesAccounts/org-1"),
      ...db.docs.get("organizerSalesAccounts/org-1")}));
    await executeSalesAction(owner, "outreach.policy.save",
      {requestId: "req-policy-01", expectedRevision: 0, policy}, deps);
    await executeSalesAction(employee, "outreach.next",
      {requestId: "req-next-0001", limit: 1}, deps);
    const sent = (await executeSalesAction(employee, "outreach.confirm",
      {requestId: "req-confirm-2", organizerId: "org-1", draftId: "draft-1",
        outcome: "sent", occurredAt: "2026-12-21T04:00:00.000Z"}, deps))
      .message as Doc;
    // Nobody can have answered a message before it was sent.
    const size = db.docs.size;
    await assert.rejects(executeSalesAction(employee, "activities.log",
      {requestId: "req-reply-early", organizerId: "org-1", type: "reply",
        occurredAt: "2026-12-21T03:00:00.000Z", note: "An older message."},
      deps), (error: unknown) => salesErrorDetails(
        error as HttpsError)?.code ===
        "no_earlier_message");
    assert.equal(db.docs.size, size, "nothing is written");
    assert.equal(db.docs.get(`salesTasks/${sent.followUpTaskId}`)?.status,
      "open");

    const result = await executeSalesAction(employee, "activities.log",
      {requestId: "req-reply-0001", organizerId: "org-1", type: "reply",
        occurredAt: "2026-12-21T04:30:00.000Z", note: "They want a demo."},
      deps);
    assert.deepEqual(result.closedTaskIds, [sent.followUpTaskId]);
    assert.equal(result.opportunityStage, "in_conversation");
    assert.equal((result.activity as Doc).opportunityId, "opp-1");
    const task = db.docs.get(`salesTasks/${sent.followUpTaskId}`);
    assert.deepEqual([task?.status, task?.revision, task?.updatedBy],
      ["completed", 2, "admin-1"]);
    const opportunity = db.docs.get("salesOpportunities/opp-1");
    assert.deepEqual([opportunity?.stage, opportunity?.nextStep,
      opportunity?.nextStepAt], ["in_conversation", "Answer their reply",
      "2026-12-22T05:00:00.000Z"]);
    assert.equal([...db.docs.keys()].filter((key) =>
      key.startsWith("salesOpportunityStageHistory/")).length, 2);

    // A second reply changes nothing more: no open follow-up, stage kept.
    const again = await executeSalesAction(employee, "activities.log",
      {requestId: "req-reply-0002", organizerId: "org-1", type: "reply",
        occurredAt: "2026-12-21T04:40:00.000Z", note: "And a date."}, deps);
    assert.deepEqual([again.closedTaskIds, again.opportunityStage],
      [[], "in_conversation"]);
    assert.equal(db.docs.get("salesOpportunities/opp-1")?.revision,
      opportunity?.revision);

    // Other activity types leave tasks and deals alone.
    const note = await executeSalesAction(employee, "activities.log",
      {requestId: "req-note-00001", organizerId: "org-1", type: "note",
        occurredAt: "2026-12-21T04:50:00.000Z", note: "Noted."}, deps);
    assert.deepEqual(Object.keys(note).sort(), ["activity", "receipt"]);
  });

test("a queue-wide agent logs only replies to messages it sent", async () => {
  const {db, deps} = outreachFixture(2);
  deps.authorizeInTransaction = async () => undefined;
  deps.authorizeRead = async () => undefined;
  const full = fixture();
  await executeSalesAction(employee, "hosts.create", create, full.deps);
  for (const organizerId of ["org-1", "org-2"]) {
    db.docs.set(`organizerSalesAccounts/${organizerId}`, seededRecord(`organizerSalesAccounts/${organizerId}`, {
      ...full.db.docs.get("organizerSalesAccounts/org-1"),
      ...db.docs.get(`organizerSalesAccounts/${organizerId}`)}));
  }
  await executeSalesAction(owner, "outreach.policy.save", {
    requestId: "req-policy-01", expectedRevision: 0,
    policy: {...policy, startingDailyCap: 5}}, deps);
  const agent: SalesPrincipal = {...queueAgent,
    allowedActions: [...QUEUE_WIDE_ACTIONS]};
  await executeSalesAction(agent, "outreach.next",
    {requestId: "req-next-0001", limit: 1}, deps);
  const reply = {organizerId: "org-1", type: "reply",
    occurredAt: "2026-12-21T04:30:00.000Z", note: "They want a demo."};
  await assert.rejects(executeSalesAction(agent, "activities.log",
    {...reply, requestId: "req-reply-soon"}, deps),
  /organizer you messaged before it/u, "handed out isn't sent");
  await executeSalesAction(agent, "outreach.confirm",
    {requestId: "req-confirm-1", organizerId: "org-1", draftId: "draft-1",
      outcome: "sent", occurredAt: "2026-12-21T04:00:00.000Z"}, deps);

  const refused = async (principal: SalesPrincipal, change: Doc,
    reason: RegExp) => {
    const before = db.docs.size;
    await assert.rejects(executeSalesAction(principal, "activities.log",
      {...reply, requestId: "req-refused-1", ...change}, deps), reason);
    assert.equal(db.docs.size, before, "nothing is written");
  };
  await refused(agent, {type: "note"}, /logs only replies/u);
  await refused(agent, {opportunityId: "opp-1"}, /without a deal/u);
  await refused(agent, {organizerId: "org-2"}, /organizer you messaged/u);
  await refused(agent, {occurredAt: "2026-12-21T03:00:00.000Z"},
    /messaged before it/u);
  await refused({...agent, clientId: "agent-b", delegationId: "queue-b"}, {},
    /organizer you messaged/u);
  // Access approved before replies were included.
  await refused(queueAgent, {}, /outside delegation/u);

  const logged = await executeSalesAction(agent, "activities.log",
    {...reply, requestId: "req-reply-0001"}, deps);
  assert.equal(logged.opportunityStage, "in_conversation");
  assert.equal((logged.closedTaskIds as string[]).length, 1);
});

test("an import's emails and phones are offered and added with evidence",
  async () => {
    const {db, deps} = fixture();
    await executeSalesAction(employee, "hosts.create", create, deps);
    const rowId = "c".repeat(64);
    db.docs.set(`salesImportRows/${rowId}`, seededRecord(`salesImportRows/${rowId}`, {classification: "sales_private",
      organizerId: "org-1", sourceId: "source-a",
      importedAt: "2026-09-20T00:00:00.000Z", contactRoutes: [
        {kind: "email", value: "hello@example.test"},
        {kind: "phone", value: "+919876543210"}]}));
    db.docs.set(`salesImportRows/${"d".repeat(64)}`, seededRecord(`salesImportRows/${"d".repeat(64)}`, {
      classification: "sales_private", organizerId: "org-other",
      sourceId: "source-a", importedAt: "2026-09-20T00:00:00.000Z",
      contactRoutes: [{kind: "email", value: "other@example.test"}]}));
    const listed = await executeSalesRead(employee, "contacts.list",
      {organizerId: "org-1"}, deps);
    assert.deepEqual((listed.importedRoutes as Doc[]).map((route) =>
      [route.importRowId, route.kind, route.value]), [
      [rowId, "email", "hello@example.test"],
      [rowId, "phone", "+919876543210"]]);

    const contact = (endpoints: Doc[], requestId: string,
      importRowId = rowId) =>
      executeSalesAction(employee, "contacts.upsert", {organizerId: "org-1",
        requestId, expectedRevision: 0, importRowId,
        contact: {displayName: "Example Host"},
        relationship: {role: "Listed business contact",
          decisionInfluence: "unknown", primary: true, endpoints}}, deps);
    await assert.rejects(contact([{kind: "email", value: "typed@example.test",
      verificationStatus: "unverified"}], "req-import-bad1"),
    /one the import listed/u);
    await assert.rejects(contact([{kind: "email", value: "other@example.test",
      verificationStatus: "unverified"}], "req-import-bad2", "d".repeat(64)),
    /doesn't belong to this host/u);

    const added = await contact([{kind: "email", value: "hello@example.test",
      verificationStatus: "unverified"}], "req-import-0001");
    const contactId = (added.contact as Doc).contactId as string;
    const endpoint = ((added.relationship as Doc).endpoints as Doc[])[0];
    const evidence = db.docs.get(`salesEvidence/${endpoint.evidenceId}`);
    assert.deepEqual([evidence?.contactId, evidence?.sourceType,
      evidence?.sourceRef, evidence?.observedAt], [contactId,
      "import_artifact", `salesImportRows/${rowId}`,
      "2026-09-20T00:00:00.000Z"]);

    // The added email leaves the list; the phone is still offered.
    const after = await executeSalesRead(employee, "contacts.list",
      {organizerId: "org-1"}, deps);
    assert.deepEqual((after.importedRoutes as Doc[]).map((route) =>
      route.value), ["+919876543210"]);
    // The import evidence is enough to review the contact for drafts.
    const reviewed = await executeSalesAction(employee,
      "contacts.setContactability", {organizerId: "org-1", contactId,
        requestId: "req-review-imp1", expectedRevision: 1,
        status: "draft_reviewed", reason: "Listed on their own page",
        evidenceId: endpoint.evidenceId}, deps);
    assert.equal((reviewed.relationship as Doc).contactabilityStatus,
      "draft_reviewed");
    // A reader without endpoints gets no imported routes either.
    const blind = await executeSalesRead({...employee, clientId: "client-1",
      clientAuthUid: "service-1", delegationId: "grant-1",
      organizerIds: ["org-1"], allowedActions: ["contacts.list"],
      readEndpoints: false}, "contacts.list", {organizerId: "org-1"},
    {...deps, authorizeRead: async () => undefined,
      authorizeInTransaction: async () => undefined});
    assert.equal("importedRoutes" in blind, false);
  });
