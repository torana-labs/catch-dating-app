import assert from "node:assert/strict";
import {execFileSync} from "node:child_process";
import path from "node:path";
import test from "node:test";
import type {Firestore} from "firebase-admin/firestore";
import type {OperationRun, OperationWorkItem} from "../../../platform/operations/models";
import type {ProjectionImportWriter} from "../../../platform/operations/projectionImporter";
import {FakeFirestore} from "../../../platform/operations/testFirestore";
import {acceptedPageFetchDecision, acceptPageFetch, notFoundTransport} from "./testPageFetch";
import {processSupplyIntakeRequest, supplyIntakeCollections, SUPPLY_INTAKE_MAX_ATTEMPTS} from "./worker";
import {contractValidator} from "../../../platform/testing/contractTestValidators";

const validateSupplyIntakeRequestsDocument =
  contractValidator("SupplyIntakeRequestsDocument");

// The build post-step copies the Operations runtime into lib; tests use it.
execFileSync(process.execPath, [path.join(__dirname, "../../../../scripts/copy-operations-runtime.cjs")]);

const NOW = "2026-10-24T08:00:00.000Z";

interface Stored {
  status: string;
  attempts: number;
  leaseUntil: string | null;
  result: {
    gaps: string[];
    researchNeeded: boolean;
    listingWorkItemId: string;
    captureReceipts: Array<{adapterId: string; outcome: string}>;
  };
  failure: {code: string; attempts: number};
}

class MemoryWriter implements ProjectionImportWriter {
  readonly runs = new Map<string, OperationRun>();
  readonly items = new Map<string, OperationWorkItem>();
  async getRun(runId: string) {
    return this.runs.get(runId) ?? null;
  }
  async getWorkItems(ids: string[]) {
    return new Map(ids.flatMap((id) => this.items.has(id) ? [[id, this.items.get(id)!] as const] : []));
  }
  async createWorkItems(items: OperationWorkItem[]) {
    for (const item of items) this.items.set(item.workItemId, item);
  }
  async createRun(run: OperationRun) {
    this.runs.set(run.runId, run);
  }
}

function request(overrides: Record<string, unknown> = {}) {
  return {
    schemaVersion: 1, requestId: "nom-moonmoth-1", kind: "nomination", market: "mumbai",
    seed: {name: "Moonmoth", urls: ["https://lu.ma/moonmoth"], notes: null, categories: ["social"]},
    submittedBy: {role: "associate", uid: "associate-1", partnerId: null}, submittedAt: NOW, origin: null, ...overrides,
  };
}

function setup(stored: Record<string, unknown> = {},
  {decision = acceptedPageFetchDecision as Record<string, unknown> | null, transport = notFoundTransport} = {}) {
  const db = new FakeFirestore();
  db.write(`${supplyIntakeCollections.requests}/nom-moonmoth-1`, {schemaVersion: 1, requestId: "nom-moonmoth-1",
    request: request(), status: "queued", attempts: 0, leaseUntil: null, result: null, failure: null,
    approval: null, createdAt: NOW, updatedAt: NOW, ...stored});
  if (decision) acceptPageFetch(db, decision);
  const writer = new MemoryWriter();
  const snapshots: string[] = [];
  const requested: string[] = [];
  const deps = {db: db as unknown as Firestore, now: () => new Date(NOW), projectionWriter: writer,
    transport: async (input: {url: URL}) => {
      requested.push(input.url.href);
      return transport(input);
    },
    putSnapshot: async (requestId: string, snapshot: {contentHash: string}) => {
      const name = `supply-intake/snapshots/${requestId}/${snapshot.contentHash}.json`;
      snapshots.push(name);
      return name;
    }};
  return {db, writer, snapshots, requested, deps};
}

test("a queued request becomes a reviewable listing in Firestore, once", async () => {
  const {db, writer, deps} = setup();
  const outcome = await processSupplyIntakeRequest(deps, "nom-moonmoth-1");
  const stored = db.read(`${supplyIntakeCollections.requests}/nom-moonmoth-1`) as unknown as Stored;
  assert.equal(outcome, "completed", JSON.stringify(stored.failure));
  assert.equal(validateSupplyIntakeRequestsDocument(stored), true,
    JSON.stringify(validateSupplyIntakeRequestsDocument.errors));
  assert.equal(stored.status, "completed");
  assert.equal(stored.leaseUntil, null);
  // The seed page can't be read: the listing still forms from the nomination
  // and records the unread seed as a gap.
  assert.ok(stored.result.gaps.includes("seed_page_unreadable"));
  assert.equal(stored.result.researchNeeded, true);
  assert.deepEqual(stored.result.captureReceipts.map((receipt) => [receipt.adapterId, receipt.outcome]),
    [["page_fetch", "http_error"]]);
  const listing = writer.items.get(stored.result.listingWorkItemId)!;
  assert.equal((listing.normalizedPayload as {intake?: {recordType?: string}}).intake?.recordType, "organizer_listing_draft");
  assert.ok(listing.taskFlags.includes("human_review_required"));
  assert.equal(writer.runs.size, 1);
  assert.equal(await processSupplyIntakeRequest(deps, "nom-moonmoth-1"), "skipped", "a completed request never reruns");
});

test("a leased request is left to its worker and an expired lease is taken over", async () => {
  const busy = setup({status: "running", attempts: 1, leaseUntil: "2026-10-24T08:05:00.000Z"});
  assert.equal(await processSupplyIntakeRequest(busy.deps, "nom-moonmoth-1"), "busy");
  const stale = setup({status: "running", attempts: 1, leaseUntil: "2026-10-24T07:00:00.000Z"});
  assert.equal(await processSupplyIntakeRequest(stale.deps, "nom-moonmoth-1"), "completed");
  assert.equal((stale.db.read(`${supplyIntakeCollections.requests}/nom-moonmoth-1`) as unknown as Stored).attempts, 2);
  assert.equal(await processSupplyIntakeRequest(setup().deps, "missing"), "skipped");
});

test("failures release the lease for a retry, and the last attempt or a contract error is terminal", async () => {
  const failing = setup();
  failing.deps.projectionWriter.createRun = async () => {
    throw new Error("transient write failure");
  };
  assert.equal(await processSupplyIntakeRequest(failing.deps, "nom-moonmoth-1"), "retry");
  let stored = failing.db.read(`${supplyIntakeCollections.requests}/nom-moonmoth-1`) as unknown as Stored;
  assert.deepEqual([stored.status, stored.leaseUntil, stored.failure.attempts], ["queued", null, 1]);

  const last = setup({attempts: SUPPLY_INTAKE_MAX_ATTEMPTS - 1});
  last.deps.projectionWriter.createRun = async () => {
    throw new Error("still failing");
  };
  assert.equal(await processSupplyIntakeRequest(last.deps, "nom-moonmoth-1"), "failed");

  const invalid = setup({request: request({kind: "discovery"})});
  assert.equal(await processSupplyIntakeRequest(invalid.deps, "nom-moonmoth-1"), "failed");
  stored = invalid.db.read(`${supplyIntakeCollections.requests}/nom-moonmoth-1`) as unknown as Stored;
  assert.equal(stored.failure.code, "INVALID_INTAKE_REQUEST");
  stored = failing.db.read(`${supplyIntakeCollections.requests}/nom-moonmoth-1`) as unknown as Stored;
  assert.equal(validateSupplyIntakeRequestsDocument(stored), true, "a failed attempt still satisfies the contract");
});

test("a request for a city discovery has not mapped still becomes a listing", async () => {
  // "unassigned" is how a front door records a city it could not place.
  for (const market of ["unassigned", "kolkata"]) {
    const {db, writer, deps} = setup({request: request({market})});
    const outcome = await processSupplyIntakeRequest(deps, "nom-moonmoth-1");
    const stored = db.read(`${supplyIntakeCollections.requests}/nom-moonmoth-1`) as unknown as Stored;
    assert.equal(outcome, "completed", `${market}: ${JSON.stringify(stored.failure)}`);
    const listing = writer.items.get(stored.result.listingWorkItemId)!;
    assert.equal((listing.normalizedPayload as {intake?: {recordType?: string}}).intake?.recordType,
      "organizer_listing_draft", market);
  }
});

test("the accepted page fetch policy reads the nominated page and books it against the month", async () => {
  const html = "<html><head><title>Moonmoth</title><meta property=\"og:title\" content=\"Moonmoth\"></head><body></body></html>";
  const {db, requested, deps} = setup({}, {transport: async ({url}) => url.pathname === "/robots.txt" ?
    {status: 404, location: null, contentType: "text/plain", body: Buffer.alloc(0)} :
    {status: 200, location: null, contentType: "text/html", body: Buffer.from(html)}});
  const outcome = await processSupplyIntakeRequest(deps, "nom-moonmoth-1");
  const stored = db.read(`${supplyIntakeCollections.requests}/nom-moonmoth-1`) as unknown as Stored;
  assert.equal(outcome, "completed", JSON.stringify(stored.failure));
  assert.deepEqual(stored.result.captureReceipts.map((receipt) => [receipt.adapterId, receipt.outcome]),
    [["page_fetch", "fetched"]]);
  assert.deepEqual(requested, ["https://luma.com/robots.txt", "https://luma.com/moonmoth"], "lu.ma links resolve to luma.com");
  // The month keeps only what the intake used, robots.txt included.
  assert.equal((db.read(`${supplyIntakeCollections.usage}/2026-10`) as {networkRequests: number}).networkRequests, 2);
});

test("a try-it import reads from the website tools' own monthly allowance, never the one nominations share", async () => {
  const html = "<html><head><title>Moonmoth</title><meta property=\"og:title\" content=\"Moonmoth\"></head><body></body></html>";
  const draftRequest = request({requestId: "nom-moonmoth-1", kind: "self_submission",
    submittedBy: {role: "organizer", uid: null, partnerId: null}, origin: {kind: "try_it_import", id: "import-1"}});
  const {db, requested, deps} = setup({request: draftRequest}, {transport: async ({url}) => url.pathname === "/robots.txt" ?
    {status: 404, location: null, contentType: "text/plain", body: Buffer.alloc(0)} :
    {status: 200, location: null, contentType: "text/html", body: Buffer.from(html)}});
  // Nominations have spent their whole month; try-it imports still read.
  db.write(`${supplyIntakeCollections.usage}/2026-10`, {schemaVersion: 1, monthKey: "2026-10", networkRequests: 600,
    updatedAt: NOW});
  assert.equal(await processSupplyIntakeRequest(deps, "nom-moonmoth-1"), "completed");
  assert.equal(requested.length, 2);
  assert.equal((db.read(`${supplyIntakeCollections.usage}/2026-10`) as {networkRequests: number}).networkRequests, 600);
  assert.deepEqual(db.read(`${supplyIntakeCollections.usage}/instant-draft-pages-2026-10`),
    {schemaVersion: 1, monthKey: "2026-10", networkRequests: 2, updatedAt: NOW});
  const receipt = (db.read(`${supplyIntakeCollections.requests}/nom-moonmoth-1`) as unknown as
    {result: {captureReceipts: Array<{budgetWindow: {monthLimit: number}}>}}).result.captureReceipts[0];
  assert.equal(receipt.budgetWindow.monthLimit, 300);

  // A spent try-it allowance reads nothing more, and leaves nominations alone.
  const spent = setup({request: draftRequest});
  spent.db.write(`${supplyIntakeCollections.usage}/instant-draft-pages-2026-10`, {schemaVersion: 1, monthKey: "2026-10",
    networkRequests: 300, updatedAt: NOW});
  assert.equal(await processSupplyIntakeRequest(spent.deps, "nom-moonmoth-1"), "completed");
  assert.deepEqual(spent.requested, []);
  assert.equal(spent.db.read(`${supplyIntakeCollections.usage}/2026-10`), undefined);
});

test("page fetch fails closed without the accepted decision, and never touches the network", async () => {
  for (const decision of [null, {...acceptedPageFetchDecision, decision: "hold", decisionStatus: "held"}]) {
    const {db, requested, deps} = setup({attempts: SUPPLY_INTAKE_MAX_ATTEMPTS - 1}, {decision});
    assert.notEqual(await processSupplyIntakeRequest(deps, "nom-moonmoth-1"), "completed");
    const stored = db.read(`${supplyIntakeCollections.requests}/nom-moonmoth-1`) as unknown as Stored;
    assert.equal(stored.failure.code, "ACQUISITION_POLICY_DECISION_REQUIRED");
    assert.deepEqual(requested, []);
  }
});

test("an Instagram profile is read through Business Discovery when the environment has a token", async () => {
  const instagram = request({seed: {name: null, urls: ["https://www.instagram.com/moonmoth.example"], notes: null, categories: []}});
  const {db, requested, deps} = setup({request: instagram});
  const discoveryCalls: string[] = [];
  const outcome = await processSupplyIntakeRequest({...deps,
    instagramDiscovery: async () => ({accountId: "17841476918450741", accessToken: "test-token", graphVersion: "v26.0"}),
    discoveryTransport: async (url: URL) => {
      discoveryCalls.push(url.href);
      return {status: 200, text: async () => JSON.stringify({business_discovery: {username: "moonmoth.example", name: "Moonmoth",
        biography: "Social nights in Mumbai", website: "https://moonmoth.example", media: {data: []}}})};
    }}, "nom-moonmoth-1");
  const stored = db.read(`${supplyIntakeCollections.requests}/nom-moonmoth-1`) as unknown as Stored;
  assert.equal(outcome, "completed", JSON.stringify(stored.failure));
  assert.equal(validateSupplyIntakeRequestsDocument(stored), true);
  assert.deepEqual(stored.result.captureReceipts.map((receipt) => [receipt.adapterId, receipt.outcome]),
    [["instagram_business_discovery", "fetched"]]);
  assert.equal(discoveryCalls.length, 1);
  // instagram.com itself is never fetched.
  assert.deepEqual(requested.filter((url) => /(?:^|\.)instagram\.com$/u.test(new URL(url).hostname)), []);
});

test("an unreadable discovery token leaves Instagram unread instead of failing the request", async () => {
  const instagram = request({seed: {name: "Moonmoth", urls: ["https://www.instagram.com/moonmoth.example"], notes: null, categories: []}});
  const {db, deps} = setup({request: instagram});
  const outcome = await processSupplyIntakeRequest({...deps, instagramDiscovery: async () => {
    throw Object.assign(new Error("denied"), {code: "PERMISSION_DENIED"});
  }}, "nom-moonmoth-1");
  const stored = db.read(`${supplyIntakeCollections.requests}/nom-moonmoth-1`) as unknown as Stored;
  assert.equal(outcome, "completed", JSON.stringify(stored.failure));
  assert.notEqual(stored.result.captureReceipts[0]?.adapterId, "instagram_business_discovery");
});
