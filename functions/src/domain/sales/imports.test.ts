import assert from "node:assert/strict";
import test from "node:test";
import {
  applySalesImport,
  listSalesImportHosts,
  listSalesImports,
  previewSalesImport,
} from "./imports";
import type {ImportDeps, ImportPacket} from "./imports";
import type {IdentityLookup} from "./importIdentity";
import type {SalesPrincipal} from "./types";

type Doc = Record<string, unknown>;
class Ref {
  constructor(readonly db: Db, readonly path: string) {}
  get id() {
    return this.path.split("/").at(-1) ?? "";
  }
  collection(name: string) {
    return new Collection(this.db, `${this.path}/${name}`);
  }
  async get() {
    return this.db.snapshot(this);
  }
}
class Collection {
  constructor(readonly db: Db, readonly path: string) {}
  doc(id: string) {
    return new Ref(this.db, `${this.path}/${id}`);
  }
  // Held leads of earlier imports; importHeldLeads.test.ts covers them.
  orderBy() {
    return this;
  }
  limit() {
    return this;
  }
  async get() {
    return {docs: []};
  }
}
class Db {
  docs = new Map<string, Doc>();
  doc(path: string) {
    return new Ref(this, path);
  }
  collection(name: string) {
    return new Collection(this, name);
  }
  snapshot(ref: Ref) {
    const data = this.docs.get(ref.path);
    return {ref, exists: data !== undefined, data: () => structuredClone(data)};
  }
}
class Tx {
  writes: Array<() => void> = [];
  constructor(readonly db: Db) {}
  async get(ref: Ref) {
    assert.equal(this.writes.length, 0, "all Firestore reads precede writes");
    return this.db.snapshot(ref);
  }
  create(ref: Ref, value: Doc) {
    this.writes.push(() => {
      assert.equal(this.db.docs.has(ref.path), false);
      this.db.docs.set(ref.path, structuredClone(value));
    });
  }
  update(ref: Ref, patch: Doc) {
    this.writes.push(() => {
      const current = this.db.docs.get(ref.path);
      assert.ok(current);
      this.db.docs.set(ref.path, {...current, ...structuredClone(patch)});
    });
  }
  delete(ref: Ref) {
    this.writes.push(() => {
      this.db.docs.delete(ref.path);
    });
  }
  set(ref: Ref, value: Doc) {
    this.writes.push(() => {
      if (ref.path === "salesFitQueueMeta/current") {
        const current = this.db.docs.get(ref.path) ?? {};
        this.db.docs.set(ref.path, {...value,
          generation: Number(current.generation ?? 0) + 1});
      } else this.db.docs.set(ref.path, structuredClone(value));
    });
  }
  commit() {
    for (const write of this.writes) write();
  }
}

const employee: SalesPrincipal = {uid: "employee-1", roles: ["admin"]};
const packet: ImportPacket = {sourceId: "source-a", contentHash: "a".repeat(64),
  mappingVersion: "review-v1", rows: [
    {sourceRowId: "cohort-a:1", organizerId: "org-1", name: "Example",
      researchStatus: "new", cohortIds: ["cohort-a"]},
    {sourceRowId: "cohort-b:2", organizerId: "org-1", name: "Example",
      researchStatus: "new", cohortIds: ["cohort-b"]},
  ]};

test("same organizer creates once and retains both source rows", async () => {
  const db = new Db();
  db.docs.set("organizers/org-1", {name: "Example"});
  db.docs.set("salesFitQueueEntries/org-1", {organizerId: "org-1"});
  const firestore = db as unknown as FirebaseFirestore.Firestore;
  const preview = await previewSalesImport(firestore, employee, packet);
  assert.deepEqual(preview.counts, {created: 1, matched: 1, duplicate: 0,
    unresolved: 0, rejected: 0});
  const tx = new Tx(db);
  const result = await applySalesImport(
    tx as unknown as FirebaseFirestore.Transaction,
    firestore, employee, {...packet, requestId: "request-0001",
      previewHash: preview.previewHash as string}, "2026-09-28T00:00:00.000Z");
  tx.commit();
  assert.deepEqual(db.docs.get("organizerSalesAccounts/org-1")?.cohortIds,
    ["cohort-a", "cohort-b"]);
  assert.equal(db.docs.has("salesFitQueueEntries/org-1"), false);
  assert.equal(db.docs.get("salesFitQueueMeta/current")?.generation, 1);
  assert.equal(result.counts && (result.counts as Doc).matched, 1);
  const lineagePaths = [...db.docs.keys()].filter((path) =>
    path.startsWith("salesImportRows/"));
  assert.equal(lineagePaths.length, 2);
  const lineageCohorts = [...db.docs.values()]
    .filter((value) => value.sourceRowId)
    .map((value) => value.cohortIds).filter(Boolean);
  assert.deepEqual(lineageCohorts,
    [["cohort-a"], ["cohort-a"], ["cohort-b"], ["cohort-b"]]);
});

test("existing account unions cohorts and rejects stale previews", async () => {
  const db = new Db();
  db.docs.set("organizers/org-1", {name: "Example"});
  db.docs.set("organizerSalesAccounts/org-1", {classification: "sales_private",
    revision: 4, cohortIds: ["original"], summary: "keep", createdAt: "old",
    updatedAt: "old", updatedBy: "employee-2"});
  const firestore = db as unknown as FirebaseFirestore.Firestore;
  const preview = await previewSalesImport(firestore, employee, packet);
  db.docs.get("organizerSalesAccounts/org-1")!.revision = 5;
  await assert.rejects(applySalesImport(
    new Tx(db) as unknown as FirebaseFirestore.Transaction,
    firestore, employee, {...packet, requestId: "request-0002",
      previewHash: preview.previewHash as string}, "2026-09-28T00:00:00.000Z"),
  /changed since the reviewed preview/);
  db.docs.get("organizerSalesAccounts/org-1")!.revision = 4;
  const tx = new Tx(db);
  await applySalesImport(tx as unknown as FirebaseFirestore.Transaction,
    firestore, employee, {...packet, requestId: "request-0003",
      previewHash: preview.previewHash as string}, "2026-09-28T00:00:00.000Z");
  tx.commit();
  assert.deepEqual(db.docs.get("organizerSalesAccounts/org-1")?.cohortIds,
    ["original", "cohort-a", "cohort-b"]);
  assert.equal(db.docs.get("organizerSalesAccounts/org-1")?.revision, 5);
  assert.equal(db.docs.get("organizerSalesAccounts/org-1")?.summary, "keep");
});

test("new account rejects 31 cohorts before any write", async () => {
  const db = new Db();
  db.docs.set("organizers/org-1", {name: "Example"});
  const wide = structuredClone(packet);
  wide.rows[0].cohortIds = Array.from({length: 30}, (_, index) =>
    `cohort-${index}`);
  wide.rows[1].cohortIds = ["cohort-extra"];
  const firestore = db as unknown as FirebaseFirestore.Firestore;
  const preview = await previewSalesImport(firestore, employee, wide);
  const tx = new Tx(db);
  await assert.rejects(applySalesImport(
    tx as unknown as FirebaseFirestore.Transaction, firestore, employee,
    {...wide, requestId: "request-0004",
      previewHash: preview.previewHash as string},
    "2026-09-28T00:00:00.000Z"), /cohort limit exceeded/);
  assert.equal(tx.writes.length, 0);
  assert.equal(db.docs.has("organizerSalesAccounts/org-1"), false);
});

test("new and existing accounts accept 30; existing rejects 31", async () => {
  const wide = structuredClone(packet);
  wide.rows[0].cohortIds = Array.from({length: 29}, (_, index) =>
    `cohort-${index}`);
  wide.rows[1].cohortIds = ["cohort-29"];
  const fresh = new Db();
  fresh.docs.set("organizers/org-1", {name: "Example"});
  const freshStore = fresh as unknown as FirebaseFirestore.Firestore;
  const freshPreview = await previewSalesImport(freshStore, employee, wide);
  const freshTx = new Tx(fresh);
  await applySalesImport(freshTx as unknown as FirebaseFirestore.Transaction,
    freshStore, employee, {...wide, requestId: "request-0005",
      previewHash: freshPreview.previewHash as string},
    "2026-09-28T00:00:00.000Z");
  freshTx.commit();
  assert.equal((fresh.docs.get("organizerSalesAccounts/org-1")?.cohortIds as
    string[]).length, 30);

  const existing = new Db();
  existing.docs.set("organizers/org-1", {name: "Example"});
  existing.docs.set("organizerSalesAccounts/org-1", {
    classification: "sales_private", revision: 1,
    cohortIds: Array.from({length: 29}, (_, index) => `prior-${index}`),
  });
  const existingStore = existing as unknown as FirebaseFirestore.Firestore;
  const oneMore = structuredClone(packet);
  oneMore.rows[0].cohortIds = ["cohort-29"];
  oneMore.rows[1].cohortIds = [];
  const boundaryPreview = await previewSalesImport(existingStore, employee,
    oneMore);
  const boundaryTx = new Tx(existing);
  await applySalesImport(boundaryTx as unknown as FirebaseFirestore.Transaction,
    existingStore, employee, {...oneMore, requestId: "request-0006",
      previewHash: boundaryPreview.previewHash as string},
    "2026-09-28T00:00:00.000Z");
  boundaryTx.commit();
  assert.equal((existing.docs.get("organizerSalesAccounts/org-1")?.cohortIds as
    string[]).length, 30);

  const over = structuredClone(packet);
  over.rows[0].sourceRowId = "cohort-c:3";
  over.rows[1].sourceRowId = "cohort-d:4";
  over.rows[0].cohortIds = ["cohort-30"];
  over.rows[1].cohortIds = [];
  const overPreview = await previewSalesImport(existingStore, employee, over);
  const overTx = new Tx(existing);
  await assert.rejects(applySalesImport(
    overTx as unknown as FirebaseFirestore.Transaction, existingStore, employee,
    {...over, requestId: "request-0007",
      previewHash: overPreview.previewHash as string},
    "2026-09-28T00:00:00.000Z"), /cohort limit exceeded/);
  assert.equal(overTx.writes.length, 0);
});

test("archived companion rejects later import membership", async () => {
  const db = new Db();
  db.docs.set("organizers/org-1", {name: "Example"});
  db.docs.set("organizerSalesAccounts/org-1", {
    classification: "sales_private", researchStatus: "archived",
    revision: 3, cohortIds: [], cohortMutationId: "a".repeat(64),
  });
  const firestore = db as unknown as FirebaseFirestore.Firestore;
  const preview = await previewSalesImport(firestore, employee, packet);
  assert.equal((preview.rows as Array<{reason: string}>)[0].reason,
    "private_account_archived");
  const tx = new Tx(db);
  await applySalesImport(tx as unknown as FirebaseFirestore.Transaction,
    firestore, employee, {...packet, requestId: "request-archived-0001",
      previewHash: preview.previewHash as string},
    "2026-09-28T00:00:00.000Z");
  tx.commit();
  assert.deepEqual(db.docs.get("organizerSalesAccounts/org-1")?.cohortIds,
    []);
  assert.equal(db.docs.get("organizerSalesAccounts/org-1")?.revision, 3);
});

/** Just enough of a collection for the two list reads. */
function listDb(
  jobs: Array<Doc & {id: string}>,
  accounts: Record<string, Doc>,
) {
  const ordered = [...jobs].sort((a, b) =>
    String(b.createdAt).localeCompare(String(a.createdAt)));
  const snap = (id: string, data?: Doc) => ({id, exists: data !== undefined,
    data: () => data});
  const query = (start = 0) => ({
    startAfter: (cursor: {id: string}) => query(
      ordered.findIndex((job) => job.id === cursor.id) + 1),
    limit: (count: number) => ({get: async () => ({docs: ordered
      .slice(start, start + count).map((job) => snap(job.id, job))})}),
  });
  return {collection: (name: string) => name === "salesImportJobs" ? {
    orderBy: () => query(),
    doc: (id: string) => ({get: async () =>
      snap(id, jobs.find((job) => job.id === id))}),
  } : {
    doc: (id: string) => ({get: async () => snap(id, accounts[id])}),
  }} as unknown as FirebaseFirestore.Firestore;
}

const reader = {uid: "staff-1", roles: ["adminOwner"]} as SalesPrincipal;
const counts = {created: 2, matched: 0, duplicate: 0, unresolved: 0,
  rejected: 0};
const job = (id: string, createdAt: string, effects: string[] = []) => ({id,
  status: "applied", sourceId: "october-list", rowCount: 2, counts, createdAt,
  createdBy: "owner-1", contentHash: "private", previewHash: "private",
  accountEffects: effects.map((organizerId) => ({organizerId}))});

test("import list pages newest first, without hosts or hashes", async () => {
  const db = listDb([
    job("older", "2026-10-01T00:00:00.000Z", ["org-1"]),
    job("newest", "2026-10-03T00:00:00.000Z"),
    job("middle", "2026-10-02T00:00:00.000Z"),
  ], {});
  const first = await listSalesImports(db, reader, {limit: 2});
  assert.deepEqual((first.rows as Doc[]).map((row) => row.importId),
    ["newest", "middle"]);
  assert.equal(first.nextCursor, "middle");
  assert.deepEqual((first.rows as Doc[])[0], {importId: "newest",
    sourceId: "october-list", rowCount: 2, counts,
    appliedAt: "2026-10-03T00:00:00.000Z", appliedBy: "owner-1"});
  const second = await listSalesImports(db, reader,
    {limit: 2, cursor: "middle"});
  assert.deepEqual(
    (second.rows as Doc[]).map((row) => row.importId), ["older"]);
  assert.equal(second.nextCursor, null);
  await assert.rejects(
    listSalesImports(db, reader, {cursor: "missing"}), /out of date/);
});

test("only a finished import is listed", async () => {
  const at = "2026-10-01T00:00:00.000Z";
  const db = listDb([
    {...job("applied", at)},
    {...job("started", at), status: "running"},
    {...job("no-status", at), status: undefined},
    {...job("no-counts", at), counts: undefined},
    {...job("no-rows", at), rowCount: 0},
    {...job("no-time", at), createdAt: undefined},
    {...job("held-lead", at), mappingVersion: "held-v1"},
  ], {});
  const {rows} = await listSalesImports(db, reader, {});
  assert.deepEqual((rows as Doc[]).map((row) =>
    [row.importId, row.fromHeldLead ?? false]),
  [["applied", false], ["held-lead", true]]);
});

test("import hosts come from the batch's effects, with names", async () => {
  const db = listDb([job("batch", "2026-10-01T00:00:00.000Z",
    ["org-1", "org-2", "org-1"])], {"org-1": {name: "Harbor"}});
  assert.deepEqual(await listSalesImportHosts(db, reader, {importId: "batch"}),
    {rows: [
      {importId: "batch", organizerId: "org-1", name: "Harbor"},
      {importId: "batch", organizerId: "org-2", name: "org-2"},
    ]});
  await assert.rejects(
    listSalesImportHosts(db, reader, {importId: "missing"}), /not found/);
});

test("import lists refuse a client session", async () => {
  const client = {...reader, clientId: "assistant"} as SalesPrincipal;
  const db = listDb([], {});
  await assert.rejects(listSalesImports(db, client, {}), /employee session/);
  await assert.rejects(
    listSalesImportHosts(db, client, {importId: "batch"}), /employee session/);
});

const identityLookup = (byInstagram: Record<string, string>,
  leads: Record<string, string[]> = {}): IdentityLookup => ({
  async leadOrganizers(keys) {
    return new Map(keys.filter((key) => leads[key])
      .map((key) => [key, leads[key]]));
  },
  async match(subject) {
    const key = subject.identityKeys.find((value) => byInstagram[value]);
    return key ? {verdict: "match", candidates: [{organizerId: byInstagram[key],
      band: "match", sharedIdentityKeys: [key]}]} :
      {verdict: "none", candidates: []};
  },
});

const identityPacket: ImportPacket = {sourceId: "source-identity",
  contentHash: "b".repeat(64), mappingVersion: "csv-v2", rows: [
    {sourceRowId: "row-2", organizerId: null, name: "Example Club",
      researchStatus: "new", identity: {instagram: "@example.club"}},
    {sourceRowId: "row-3", organizerId: null, name: "Other Club",
      researchStatus: "new", identity: {phone: "98765 43210", city: "Mumbai"}},
    {sourceRowId: "row-4", organizerId: null, name: "Unknown Club",
      researchStatus: "new", identity: {instagram: "@moonmoth.club"}},
    {sourceRowId: "row-5", organizerId: null, name: "No Identity",
      researchStatus: "new"},
  ]};

test("rows with no id resolve through identity and say how", async () => {
  const db = new Db();
  db.docs.set("organizers/org-ig", {name: "Example Club"});
  db.docs.set("organizers/org-phone", {name: "Other Club"});
  const firestore = db as unknown as FirebaseFirestore.Firestore;
  const lookup = identityLookup({"instagram:example.club": "org-ig"},
    {"phone:+919876543210": ["org-phone"]});
  const preview = await previewSalesImport(firestore, employee, identityPacket,
    {lookup});
  const rows = preview.rows as Array<Doc>;
  assert.deepEqual(rows.map((row) => [row.organizerId, row.disposition,
    row.reason, row.identityMethod ?? null]), [
    ["org-ig", "created", "new_private_companion", "organizer_match"],
    ["org-phone", "created", "new_private_companion", "lead_index"],
    [null, "unresolved", "identity_unresolved", null],
    [null, "unresolved", "identity_unresolved", null],
  ]);

  const tx = new Tx(db);
  await applySalesImport(tx as unknown as FirebaseFirestore.Transaction,
    firestore, employee, {...identityPacket, requestId: "request-identity",
      previewHash: preview.previewHash as string},
    "2026-12-19T00:00:00.000Z", {lookup});
  tx.commit();
  assert.ok(db.docs.has("organizerSalesAccounts/org-ig"));
  assert.ok(db.docs.has("organizerSalesAccounts/org-phone"));
  const lineage = [...db.docs.entries()].filter(([path]) =>
    path.startsWith("salesImportRows/")).map(([, value]) => value);
  assert.deepEqual(lineage.map((value) => [value.organizerId,
    value.identityMethod]).sort(), [["org-ig", "organizer_match"],
    ["org-phone", "lead_index"]]);
  // The phone the row named is kept, normalized, for the People tab.
  assert.deepEqual(lineage.map((value) => [value.organizerId,
    value.contactRoutes ?? null]).sort(), [["org-ig", null],
    ["org-phone", [{kind: "phone", value: "+919876543210"}]]]);
});

test("an ambiguous row lists its candidates and is never applied", async () => {
  const db = new Db();
  const firestore = db as unknown as FirebaseFirestore.Firestore;
  const lookup = identityLookup({},
    {"email:host@example.com": ["org-b", "org-a"]});
  const preview = await previewSalesImport(firestore, employee, {
    ...identityPacket, rows: [{sourceRowId: "row-9", organizerId: null,
      name: "Example Club", researchStatus: "new",
      identity: {email: "host@example.com"}}]}, {lookup});
  assert.deepEqual((preview.rows as Doc[])[0], {sourceRowId: "row-9",
    organizerId: null, disposition: "unresolved",
    reason: "identity_ambiguous", accountRevision: null,
    candidateIds: ["org-a", "org-b"]});
});

test("apply refuses when identity resolves differently from the preview",
  async () => {
    const db = new Db();
    db.docs.set("organizers/org-ig", {name: "Example Club"});
    db.docs.set("organizers/org-new", {name: "Example Club"});
    const firestore = db as unknown as FirebaseFirestore.Firestore;
    const rows = identityPacket.rows.slice(0, 1);
    const preview = await previewSalesImport(firestore, employee,
      {...identityPacket, rows},
      {lookup: identityLookup({"instagram:example.club": "org-ig"})});
    await assert.rejects(applySalesImport(
      new Tx(db) as unknown as FirebaseFirestore.Transaction, firestore,
      employee, {...identityPacket, rows, requestId: "request-drift",
        previewHash: preview.previewHash as string},
      "2026-12-19T00:00:00.000Z",
      {lookup: identityLookup({"instagram:example.club": "org-new"})}),
    /changed since the reviewed preview/);
  });

const clear: ImportDeps["suppression"] = async () => ({state: "clear"});
const unmatchedLookup = identityLookup({});
const createPacket: ImportPacket = {sourceId: "source-new", contentHash:
  "c".repeat(64), mappingVersion: "csv-v2", createMissing: true, rows: [
  {sourceRowId: "row-2", organizerId: null, name: "Example Club",
    researchStatus: "new", cohortIds: ["wave-1"],
    identity: {instagram: "@example.club", city: "Mumbai"}},
  {sourceRowId: "row-3", organizerId: null, name: "Example Club",
    researchStatus: "new", identity: {contact: "DM @example.club",
      city: "Mumbai"}},
  {sourceRowId: "row-4", organizerId: null, name: "Name Only",
    researchStatus: "new", identity: {city: "Mumbai"}},
]};

test("createMissing creates one private organizer per unmatched identity",
  async () => {
    const db = new Db();
    const firestore = db as unknown as FirebaseFirestore.Firestore;
    const deps = {lookup: unmatchedLookup, suppression: clear};
    const preview = await previewSalesImport(firestore, employee, createPacket,
      deps);
    const rows = preview.rows as Doc[];
    assert.deepEqual(rows.map((row) => [row.disposition, row.reason]), [
      ["created", "new_organizer"],
      ["matched", "same_batch_organizer"],
      ["unresolved", "new_organizer_needs_identity"],
    ]);
    const organizerId = rows[0].organizerId as string;
    assert.match(organizerId, /^import-/u);
    assert.equal(rows[1].organizerId, organizerId);

    const tx = new Tx(db);
    const result = await applySalesImport(
      tx as unknown as FirebaseFirestore.Transaction, firestore, employee,
      {...createPacket, requestId: "request-create",
        previewHash: preview.previewHash as string},
      "2026-12-20T00:00:00.000Z", deps);
    tx.commit();
    const organizer = db.docs.get(`organizers/${organizerId}`);
    assert.ok(organizer);
    assert.equal("publicPage" in organizer, false);
    assert.equal(organizer.appVisibility, "hidden");
    assert.equal(organizer.instagramHandle, "example.club");
    assert.equal((organizer.provenance as Doc).origin, "import");
    assert.equal((organizer.adminSearch as Doc).updatedBySource,
      "adminApplySalesImport");
    assert.equal(db.docs.get(`organizerGrowthFacts/${organizerId}`)?.channel,
      "imported");
    const account = db.docs.get(`organizerSalesAccounts/${organizerId}`);
    assert.equal(account?.researchStatus, "needs_research");
    assert.deepEqual(account?.cohortIds, ["wave-1"]);
    const job = db.docs.get(`salesImportJobs/${result.importId as string}`);
    assert.deepEqual((job?.accountEffects as Doc[]).map((effect) =>
      [effect.organizerId, effect.organizerCreated]), [[organizerId, true]]);
    const organizers = [...db.docs.keys()].filter((path) =>
      path.startsWith("organizers/"));
    assert.equal(organizers.length, 1, "the name-only row created nothing");

    // Replaying the same rows finds them imported and creates nothing new.
    const again = await previewSalesImport(firestore, employee, createPacket,
      deps);
    assert.deepEqual((again.rows as Doc[]).slice(0, 2).map((row) =>
      row.reason), ["source_row_imported", "source_row_imported"]);
  });

test("without createMissing an unmatched row stays in identity review",
  async () => {
    const db = new Db();
    const preview = await previewSalesImport(
      db as unknown as FirebaseFirestore.Firestore, employee,
      {...createPacket, createMissing: false},
      {lookup: unmatchedLookup, suppression: clear});
    assert.deepEqual((preview.rows as Doc[]).map((row) => row.reason),
      ["identity_unresolved", "identity_unresolved", "identity_unresolved"]);
  });

test("the do-not-list stops a new organizer before any write", async () => {
  const db = new Db();
  const firestore = db as unknown as FirebaseFirestore.Firestore;
  for (const [state, reason] of [["suppressed", "listing_suppressed"],
    ["unavailable", "suppression_check_unavailable"]] as const) {
    const suppression: ImportDeps["suppression"] = async () =>
      state === "suppressed" ? {state, match: {caseId: "case-1", reason: "x",
        ref: {} as FirebaseFirestore.DocumentReference, data: {}}} : {state};
    const deps = {lookup: unmatchedLookup, suppression};
    const preview = await previewSalesImport(firestore, employee,
      createPacket, deps);
    const rows = preview.rows as Doc[];
    assert.deepEqual(rows.slice(0, 2).map((row) =>
      [row.disposition, row.reason, row.organizerId]), [
      ["rejected", reason, null], ["rejected", reason, null]]);
    const tx = new Tx(db);
    await applySalesImport(tx as unknown as FirebaseFirestore.Transaction,
      firestore, employee, {...createPacket, requestId: `request-${state}`,
        previewHash: preview.previewHash as string},
      "2026-12-20T00:00:00.000Z", deps);
    tx.commit();
    assert.equal([...db.docs.keys()].some((path) =>
      path.startsWith("organizers/") ||
      path.startsWith("organizerSalesAccounts/")), false);
  }
});

test("a preview without createMissing does not authorize creation",
  async () => {
    const db = new Db();
    const firestore = db as unknown as FirebaseFirestore.Firestore;
    const deps = {lookup: unmatchedLookup, suppression: clear};
    const preview = await previewSalesImport(firestore, employee,
      {...createPacket, createMissing: false}, deps);
    await assert.rejects(applySalesImport(
      new Tx(db) as unknown as FirebaseFirestore.Transaction, firestore,
      employee, {...createPacket, requestId: "request-flip",
        previewHash: preview.previewHash as string},
      "2026-12-20T00:00:00.000Z", deps), /changed since the reviewed preview/);
  });
