/* eslint-disable max-len */
import assert from "node:assert/strict";
import test from "node:test";
import {FakeFirestore} from "../../operations/testFirestore";
import {LISTING_SUPPRESSIONS, suppressionModule} from "../../listingSuppressions/registry";
import {describesHeldLead, type HeldRowData} from "./importHeldRows";
import {executeSalesAction, executeSalesRead, type SalesServiceDeps} from "./service";
import type {SalesPrincipal} from "./types";

// These run the whole Sales service, with the real matcher, identity keys and
// do-not-list, over an in-memory Firestore.

type Doc = Record<string, unknown>;
const SECRET = "test-listing-suppression-key-0123456789abcdef";
process.env.LISTING_SUPPRESSION_HMAC_KEY = SECRET;
const employee: SalesPrincipal = {uid: "employee-1", roles: ["admin"]};

class Db extends FakeFirestore {
  doc(path: string) {
    const split = path.lastIndexOf("/");
    return this.collection(path.slice(0, split)).doc(path.slice(split + 1));
  }
  async getAll(...refs: Array<{get(): Promise<unknown>}>) {
    return Promise.all(refs.map((ref) => ref.get()));
  }
  paths(prefix: string) {
    return this.entries().map(([path]) => path).filter((path) => path.startsWith(prefix));
  }
}

function sales() {
  const db = new Db();
  let minute = 0;
  let request = 0;
  const deps: SalesServiceDeps = {firestore: () => db as unknown as FirebaseFirestore.Firestore,
    now: () => new Date(Date.UTC(2026, 11, 20, 9, minute++))};
  const requestId = () => `request-held-${String(++request).padStart(4, "0")}`;
  const read = (action: Parameters<typeof executeSalesRead>[1], input: unknown, principal = employee) =>
    executeSalesRead(principal, action, input, deps);
  const act = (input: unknown, principal = employee) => executeSalesAction(principal, "imports.apply", input, deps);
  return {db, deps, read, act, requestId,
    held: async () => (await read("imports.list", {view: "held"})).rows as Doc[],
    async importFile(packet: Doc) {
      const preview = await read("imports.preview", packet);
      return act({...packet, requestId: requestId(), previewHash: preview.previewHash});
    },
    async complete(lead: Doc, details: Doc) {
      const held = {importId: lead.importId, rowId: lead.rowId, name: "Harbor Supper Club", ...details};
      const preview = await read("imports.preview", {held});
      const input = {requestId: requestId(), previewHash: preview.previewHash, sourceId: lead.sourceId, held};
      return {preview, input, apply: () => act(input)};
    }};
}
const row = (sourceRowId: string, name: string, identity: Doc = {}, cells: Record<string, string> = {}) => ({
  sourceRowId, organizerId: null, name, researchStatus: "new", summary: "Met at the fair", cohortIds: ["fair"],
  identity, originalCells: Object.entries({Name: name, ...cells}).map(([column, value]) => ({column, value}))});
const file = (rows: Doc[], extra: Doc = {}) => ({sourceId: "fair-list", contentHash: "a".repeat(64),
  mappingVersion: "csv-v2", createMissing: true, rows, ...extra});

test("a row with no contact details is held and nothing is created for it", async () => {
  const s = sales();
  const result = await s.importFile(file([row("row-2", "Harbor Supper Club", {city: "Mumbai"}),
    row("row-3", "Lantern Walks", {instagram: "@lantern.walks", city: "Mumbai"}),
    row("row-4", "No City Club", {instagram: "@nocity.example"})]));
  assert.equal((result.counts as Doc).unresolved, 2);
  assert.deepEqual((await s.held()).map((lead) => [lead.name, lead.city, lead.reason, lead.sourceRowId]), [
    ["Harbor Supper Club", "Mumbai", "new_organizer_needs_identity", "row-2"],
    ["No City Club", null, "new_organizer_needs_city", "row-4"]]);
  assert.equal(s.db.paths("organizers/").length, 1);
  assert.equal(s.db.paths("organizerSalesAccounts/").length, 1);
  assert.equal(s.db.paths("salesFitQueueEntries/").length, 0);
  assert.equal(s.db.paths("salesImportRows/").length, 1);
});

test("rows imported before names were kept are listed with their cells", async () => {
  const s = sales();
  const result = await s.importFile(file([row("row-2", "Harbor Supper Club", {}, {City: "Mumbai", Notes: ""})]));
  const path = `salesImportJobs/${result.importId}/rows/000`;
  const stored = s.db.read(path) as Doc;
  delete stored.name;
  delete stored.city;
  s.db.write(path, stored);
  const [lead] = await s.held();
  assert.equal(lead.name, null);
  assert.equal(lead.reason, "identity_unresolved");
  assert.deepEqual(lead.cells, [{column: "Name", value: "Harbor Supper Club"}, {column: "City", value: "Mumbai"}]);
});

test("completing a held lead imports it like any row and takes it off the list", async () => {
  const s = sales();
  const first = await s.importFile(file([row("row-2", "Harbor Supper Club", {city: "Mumbai"})]));
  const [lead] = await s.held();
  const {preview, input, apply} = await s.complete(lead,
    {identity: {instagram: "@harbor.supper.example", email: "Hello@example.com", city: "Mumbai"}});
  assert.deepEqual((preview.rows as Doc[]).map((item) => [item.disposition, item.reason]), [["created", "new_organizer"]]);
  assert.equal((await s.held()).length, 1, "a preview changes nothing");

  const result = await apply();
  assert.deepEqual(await s.held(), []);
  const [organizerPath] = s.db.paths("organizers/");
  const organizer = s.db.read(organizerPath) as Doc;
  assert.equal(organizer.appVisibility, "hidden");
  assert.equal(organizer.instagramHandle, "harbor.supper.example");
  const organizerId = organizerPath.split("/")[1];
  const account = s.db.read(`organizerSalesAccounts/${organizerId}`) as Doc;
  assert.deepEqual(account.cohortIds, ["fair"]);
  const [lineage] = s.db.paths("salesImportRows/").map((path) => s.db.read(path) as Doc);
  assert.equal(lineage.sourceRowId, "row-2");
  assert.equal(lineage.originalSummary, "Met at the fair");
  assert.deepEqual(lineage.contactRoutes, [{kind: "email", value: "hello@example.com"}]);
  const original = s.db.read(`salesImportJobs/${first.importId}/rows/000`) as Doc;
  assert.equal(original.disposition, "unresolved", "the first import's result stays as it was");
  assert.deepEqual({...original.heldResolution as Doc, at: null}, {status: "resolved", importId: result.importId,
    organizerId, reason: null, at: null, by: "employee-1"});
  assert.deepEqual((s.db.read(`salesImportJobs/${result.importId}`) as Doc).settledHeldRows,
    [{importId: first.importId, rowId: "000"}]);

  const before = s.db.entries().length;
  assert.deepEqual(await s.act(input), result, "the same request returns the same result");
  assert.equal(s.db.entries().length, before);
  await assert.rejects(s.act({...input, requestId: s.requestId()}), /no longer needs contact details/);
  const listed = (await s.read("imports.list", {})).rows as Doc[];
  assert.deepEqual(listed.map((job) => job.fromHeldLead ?? false), [true, false]);
});

test("Correct undoes a host that came from a held lead", async () => {
  const s = sales();
  await s.importFile(file([row("row-2", "Harbor Supper Club", {city: "Mumbai"})]));
  const [lead] = await s.held();
  const added = await (await s.complete(lead, {identity: {instagram: "@harbor.supper.example", city: "Mumbai"}})).apply();
  const owner: SalesPrincipal = {uid: "owner-1", roles: ["adminOwner"]};
  const organizerId = s.db.paths("organizers/")[0].split("/")[1];
  const input = {importId: added.importId, organizerId};
  const plan = await s.read("imports.compensation.preview", input, owner);
  await executeSalesAction(owner, "imports.compensation.apply", {...input, requestId: s.requestId(),
    previewHash: plan.previewHash, reason: "Wrong host"}, s.deps);
  assert.equal((s.db.read(`organizerSalesAccounts/${organizerId}`) as Doc).researchStatus, "archived");
  assert.deepEqual(await s.held(), []);
});

test("a held lead matches a host by contact details, never by name alone", async () => {
  const s = sales();
  s.db.write("organizers/org-harbor", {name: "Harbor Supper Club", cityName: "Mumbai", instagramHandle: "harbor.supper.example",
    publicPage: {citySlug: "mumbai"}});
  await s.importFile(file([row("row-2", "Harbor Supper Club", {city: "Mumbai"})]));
  const [lead] = await s.held();
  const named = await s.complete(lead, {identity: {city: "Mumbai"}});
  assert.notEqual((named.preview.rows as Doc[])[0].disposition, "matched");
  assert.equal(named.preview.counts && (named.preview.counts as Doc).unresolved, 1);
  assert.deepEqual(named.preview.candidates, [{organizerId: "org-harbor", name: "Harbor Supper Club", city: "Mumbai"}]);
  await assert.rejects(named.apply(), /stays on the list/);
  assert.equal((await s.held()).length, 1);

  const matched = await s.complete(lead, {identity: {instagram: "instagram.com/harbor.supper.example", city: "Mumbai"}});
  assert.equal((matched.preview.rows as Doc[])[0].organizerId, "org-harbor");
  await matched.apply();
  assert.deepEqual(await s.held(), []);
  assert.equal(s.db.paths("organizers/").length, 1);
});

test("a person can pick the host a held lead is", async () => {
  const s = sales();
  s.db.write("organizers/org-harbor", {name: "Harbor Supper Club", publicPage: {citySlug: "mumbai"}});
  await s.importFile(file([row("row-2", "Harbor Supper Club", {city: "Mumbai"})]));
  const [lead] = await s.held();
  await (await s.complete(lead, {organizerId: "org-harbor"})).apply();
  assert.deepEqual(await s.held(), []);
  assert.ok(s.db.read("organizerSalesAccounts/org-harbor"));
});

test("the do-not-list refuses a held lead and it stays held", async () => {
  const s = sales();
  await s.importFile(file([row("row-2", "Harbor Supper Club", {city: "Mumbai"})]));
  const {suppressionHashes} = await suppressionModule();
  s.db.write(`${LISTING_SUPPRESSIONS}/case-1`, {active: true, reason: "asked_to_be_removed",
    identityHashes: suppressionHashes(SECRET, ["instagram:harbor.supper.example"])});
  const [lead] = await s.held();
  const {preview, apply} = await s.complete(lead, {identity: {instagram: "@harbor.supper.example", city: "Mumbai"}});
  assert.equal((preview.rows as Doc[])[0].reason, "listing_suppressed");
  await assert.rejects(apply(), /stays on the list/);
  assert.equal((await s.held()).length, 1);
  assert.equal(s.db.paths("organizers/").length, 0);
  assert.equal(s.db.paths("organizerSalesAccounts/").length, 0);
});

test("a changed preview, another import's name and a client session are refused", async () => {
  const s = sales();
  await s.importFile(file([row("row-2", "Harbor Supper Club", {city: "Mumbai"})]));
  const [lead] = await s.held();
  const {input} = await s.complete(lead, {identity: {instagram: "@harbor.supper.example", city: "Mumbai"}});
  await assert.rejects(s.act({...input, held: {...input.held, name: "Another Name"}}), /changed/);
  await assert.rejects(s.act({...input, sourceId: "other-list"}), /another import/);
  const client = {...employee, clientId: "assistant"} as SalesPrincipal;
  await assert.rejects(s.act(input, client));
  await assert.rejects(s.read("imports.list", {view: "held"}, client));
  await assert.rejects(s.read("imports.preview", {held: input.held}, client));
  assert.equal((await s.held()).length, 1);
});

test("a dismissed lead leaves the list with its reason and can't be added", async () => {
  const s = sales();
  // The same file applied twice holds the row twice; it is one lead.
  await s.importFile(file([row("row-2", "Harbor Supper Club", {city: "Mumbai"})]));
  const second = await s.importFile(file([row("row-2", "Harbor Supper Club", {city: "Mumbai"})], {mappingVersion: "csv-v1"}));
  const leads = await s.held();
  assert.deepEqual(leads.map((lead) => lead.importId), [second.importId]);
  const {input} = await s.complete(leads[0], {identity: {instagram: "@harbor.supper.example", city: "Mumbai"}});
  const dismissal = {requestId: s.requestId(), sourceId: "fair-list",
    dismiss: {importId: leads[0].importId, rowId: leads[0].rowId, reason: "Closed last year"}};
  const result = await s.act(dismissal);
  assert.deepEqual(result, {importId: second.importId, rowId: "000", status: "dismissed",
    receipt: {requestId: dismissal.requestId, revision: null}});
  assert.deepEqual(await s.held(), []);
  assert.deepEqual(await s.act(dismissal), result);
  await assert.rejects(s.act(input), /no longer needs contact details/);
  const stored = s.db.read(`salesImportJobs/${second.importId}/rows/000`) as Doc;
  assert.equal((stored.heldResolution as Doc).reason, "Closed last year");
  assert.equal(s.db.paths("organizers/").length, 0);
});

test("importing the enriched file clears the held row it resolves", async () => {
  const s = sales();
  await s.importFile(file([row("row-2", "Harbor Supper Club", {city: "Mumbai"}),
    row("row-3", "Lantern Walks", {city: "Mumbai"}), row("row-4", "Quiet Kitchens", {city: "Mumbai"})]));
  // The new file has other row IDs and another name; one lead is still bare.
  await s.importFile(file([
    row("row-9", "harbor supper  club", {instagram: "@harbor.supper.example", city: "Mumbai"}),
    row("row-10", "Lantern Walks", {city: "Mumbai"})], {sourceId: "fair-list-enriched", contentHash: "b".repeat(64)}));
  assert.deepEqual((await s.held()).map((lead) => [lead.name, lead.sourceId]).sort(), [
    ["Lantern Walks", "fair-list-enriched"], ["Quiet Kitchens", "fair-list"]]);
});

test("an uploaded row that a held lead already became is not held again", async () => {
  const s = sales();
  const packet = file([row("row-2", "Harbor Supper Club", {city: "Mumbai"})]);
  await s.importFile(packet);
  const [lead] = await s.held();
  await (await s.complete(lead, {identity: {instagram: "@harbor.supper.example", city: "Mumbai"}})).apply();
  await s.importFile({...packet, mappingVersion: "csv-v1"});
  assert.deepEqual(await s.held(), []);
});

test("the list pages by batch and skips batches with nothing held", async () => {
  const s = sales();
  for (let index = 0; index < 3; index++) {
    await s.importFile(file([row("row-2", `Harbor ${index}`, {city: "Mumbai"}), row("row-3", `Lantern ${index}`)],
      {sourceId: `list-${index}`, contentHash: String(index).repeat(64)}));
  }
  const first = await s.read("imports.list", {view: "held", limit: 1});
  assert.equal((first.rows as Doc[]).length, 2, "a batch is never split");
  const second = await s.read("imports.list", {view: "held", limit: 25, cursor: first.nextCursor});
  assert.equal((second.rows as Doc[]).length, 4);
  assert.equal(second.nextCursor, null);
});

test("a name shared by two cities is two leads", () => {
  const held = {sourceId: "a", sourceRowId: "row-2", sourceContentHash: "x", name: "Harbor Supper Club", city: "Mumbai"} as HeldRowData;
  const lead = {sourceId: "b", contentHash: "y", sourceRowId: "row-7", name: "Harbor Supper Club", city: "Mumbai"};
  assert.equal(describesHeldLead(held, lead), true);
  assert.equal(describesHeldLead(held, {...lead, city: "Delhi"}), false);
  assert.equal(describesHeldLead(held, {...lead, city: null}), false, "across imports the city must be known");
  assert.equal(describesHeldLead(held, {...lead, sourceId: "a", city: null}), true);
  assert.equal(describesHeldLead(held, {...lead, name: "Harbor Supper"}), false);
  assert.equal(describesHeldLead(held, {...lead, contentHash: "x", sourceRowId: "row-2", name: "Renamed"}), true);
  const cells = {...held, name: undefined, city: undefined, originalCells: [
    {column: "Who", value: "Harbor Supper Club"}, {column: "Where", value: "Mumbai"}]};
  assert.equal(describesHeldLead(cells, lead), true);
  assert.equal(describesHeldLead(cells, {...lead, city: "Delhi"}), false);
});

test("the forecast counts rows that match hosts earlier batches will add, as applying does", async () => {
  const s = sales();
  // Thirty hosts, then six rows naming earlier ones by handle, site, email or
  // phone, and two rows with nothing to identify them.
  const places = ["Harbor", "Lantern", "Orchard", "Meadow", "Granite", "Willow"];
  const kinds = ["Supper Club", "Book Circle", "Running Crew", "Film Society", "Chess Evenings"];
  const hosts = Array.from({length: 30}, (_, index) => row(`row-${index + 2}`, `${places[index % 6]} ${kinds[index % 5]}`, {
    instagram: `@synthetic.host${index}`, website: `https://host${index}.example.com`, email: `host${index}@example.com`,
    phone: `98765 432${String(index).padStart(2, "0")}`, city: "Mumbai"}));
  const again = [{instagram: "https://instagram.com/synthetic.host0/"}, {website: "host1.example.com"},
    {email: "HOST2@example.com"}, {phone: "+91 98765 43203"}, {instagram: "synthetic.host4"}, {email: "host5@example.com"}]
    .map((identity, index) => row(`row-${index + 40}`, `Zephyr ${"abcdef"[index].repeat(6)}`, {...identity, city: "Mumbai"}));
  const rows = [...hosts, ...again, row("row-50", "Nameless One", {city: "Mumbai"}), row("row-51", "Nameless Two")];
  const {sourceId, contentHash} = file([]);
  const before = s.db.entries().length;
  const forecast = await s.read("imports.preview", {scope: "file", sourceId, contentHash, createMissing: true,
    rows: rows.map(({sourceRowId, organizerId, name, identity}) => ({sourceRowId, organizerId, name, identity}))});
  assert.equal(s.db.entries().length, before, "a forecast writes nothing");
  assert.equal("previewHash" in forecast, false, "a forecast can't be applied");
  assert.deepEqual(forecast.counts, {created: 30, matched: 6, duplicate: 0, unresolved: 2, rejected: 0});

  const secondBatch = file(rows.slice(25));
  const alone = (await s.read("imports.preview", secondBatch)).counts as Doc;
  assert.notDeepEqual([alone.created, alone.matched], [5, 6], "a batch on its own can't see the first one");
  const actual = [await s.importFile(file(rows.slice(0, 25))), await s.importFile(secondBatch)]
    .map((result) => result.counts as Record<string, number>);
  assert.deepEqual(Object.fromEntries(Object.keys(actual[0]).map((key) => [key, actual[0][key] + actual[1][key]])),
    forecast.counts);
  assert.equal(s.db.paths("organizers/").length, 30);
});

test("a shared phone joins neither two Instagram accounts nor a retired host, within a batch or across two", async () => {
  const phone = "98765 43210";
  const first = row("row-2", "Harbor Supper Club", {instagram: "@synthetic.harbor", phone, city: "Mumbai"});
  const second = row("row-3", "Lantern Book Circle", {instagram: "@synthetic.lantern", phone, city: "Mumbai"});
  const together = sales();
  assert.equal(((await together.importFile(file([first, second]))).counts as Doc).created, 2);

  const apart = sales();
  const added = (await apart.importFile(file([first]))).rows as Doc[];
  assert.equal(((await apart.importFile(file([second]))).counts as Doc).created, 1);
  // A row with only the phone could be either host, so a person chooses.
  const phoneOnly = file([row("row-4", "Orchard Film Society", {phone, city: "Mumbai"})]);
  assert.equal(((await apart.read("imports.preview", phoneOnly)).rows as Doc[])[0].reason, "identity_ambiguous");

  // Once one of them is retired, the phone means the other.
  const retiredHost = apart.db.doc(`organizers/${added[0].organizerId}`);
  await retiredHost.set({...(await retiredHost.get()).data(), archived: true});
  const [left] = (await apart.read("imports.preview", phoneOnly)).rows as Doc[];
  assert.equal(left.disposition, "matched");
  assert.notEqual(left.organizerId, added[0].organizerId);
});
