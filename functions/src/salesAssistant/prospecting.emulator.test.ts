import assert from "node:assert/strict";
import {after, before, beforeEach, test} from "node:test";
import {deleteApp, initializeApp, type App} from "firebase-admin/app";
import type {Firestore} from "firebase-admin/firestore";
import {executeSalesAction, executeSalesRead, type SalesServiceDeps} from
  "../admin/sales/service";
import type {SalesMutationAction, SalesPrincipal} from "../admin/sales/types";
import type {SuppressionCheck, SuppressionMatch} from
  "../listingSuppressions/registry";
import {getEmulatorFirestore} from "../shared/testing/emulatorFirestore";
import {assistant, connect, type TestDoor} from "./assistantDoorTestSupport";

// Finding, adding and preparing hosts through the MCP door, and what the
// door refuses. Everything here is synthetic.

type Data = Record<string, unknown>;
const enabled = Boolean(process.env.FIRESTORE_EMULATOR_HOST);
const owner: SalesPrincipal = {uid: "find-owner", roles: ["adminOwner"]};
const clear = async () => ({state: "clear" as const});
let minute = 0;
const now = () => new Date(Date.UTC(2026, 11, 21, 5, minute));
let app: App;
let db: Firestore;
let door: TestDoor;
let bot: ReturnType<typeof assistant>;
let listing: SuppressionCheck = {state: "clear"};

before(async () => {
  if (!enabled) return;
  app = initializeApp({projectId: "demo-catch-sales-find"}, "sales-find");
  db = getEmulatorFirestore(app);
  door = {db, now, ownerUid: owner.uid,
    importSuppression: async () => listing};
  bot = assistant(door, await connect(door, {permissions: ["records"]}));
});
// The door allows 30 calls a minute, so each test gets a minute of its own.
beforeEach(() => {
  minute += 1;
});
after(async () => {
  if (app) await deleteApp(app);
});

const service = (): SalesServiceDeps => ({firestore: () => db, now,
  outreachSuppression: clear, importDeps: {suppression: clear}});
const person = async (action: SalesMutationAction, payload: Data) =>
  await executeSalesAction(owner, action, payload, service()) as Data;
const rows = (answer: Data) => answer.rows as Data[];
const names = (answer: Data) => rows(answer).map((row) => row.name);
const add = (key: string, more: Data = {}) => ({requestId: `find-add-${key}`,
  name: `Example ${key}`, city: "Mumbai", instagram: `example.${key}`,
  ...more});
const hosts = async () => (await db.collection("organizerSalesAccounts")
  .get()).size;

test("hosts are found by name, handle, city and stage, a page at a time",
  {skip: !enabled}, async () => {
    const ids: string[] = [];
    for (const [key, name, city] of [["rowing", "Harbour Rowing", "Mumbai"],
      ["rambles", "Harbour Rambles", "Mumbai"],
      ["reading", "Harbour Reading", "Delhi"]]) {
      ids.push(String((await bot.tool("hosts_add",
        add(key, {name, city}))).organizerId));
    }
    await bot.tool("opportunities_upsert", {organizerId: ids[1],
      requestId: "find-deal-001", expectedRevision: 0, fields: {
        motion: "first_workflow_pilot", stage: "in_conversation",
        ownerUid: owner.uid, nextStep: "Answer them",
        nextStepAt: "2026-12-22T05:00:00.000Z"}});
    assert.deepEqual(names(await bot.tool("hosts_search",
      {query: "harbour ram"})), ["Harbour Rambles"]);
    assert.deepEqual(names(await bot.tool("hosts_search",
      {query: "https://www.instagram.com/example.reading/"})),
    ["Harbour Reading"]);
    assert.deepEqual(names(await bot.tool("hosts_search",
      {query: "harbour", city: "Delhi"})), ["Harbour Reading"]);
    assert.deepEqual(names(await bot.tool("hosts_search",
      {stage: "in_conversation"})), ["Harbour Rambles"]);
    const seen: unknown[] = [];
    let cursor: unknown;
    let pages = 0;
    do {
      const page = await bot.tool("hosts_search", {query: "harbour",
        limit: 1, ...(cursor ? {cursor} : {})});
      seen.push(...names(page));
      cursor = page.nextCursor;
      pages += 1;
    } while (cursor && pages < 9);
    assert.deepEqual(seen.sort(),
      ["Harbour Rambles", "Harbour Reading", "Harbour Rowing"]);
    assert.equal(await bot.refused("hosts_search", {query: "!!"}),
      "invalid_request");
  });

test("adding a host never doubles one, or skips the do-not-list",
  {skip: !enabled}, async () => {
    const first = await bot.tool("hosts_add", add("supper"));
    const before = await hosts();
    const again = await bot.tool("hosts_add", add("supper-two",
      {name: "Example Supper Club", instagram: "@Example.Supper"}));
    assert.deepEqual([again.status, again.organizerId],
      ["exists", first.organizerId]);
    assert.equal(await bot.refused("hosts_add",
      {requestId: "find-add-bare", name: "Example Bare", city: "Mumbai"}),
    "needs_public_identity");
    assert.equal(await bot.refused("hosts_add",
      add("nowhere", {city: "Atlantis"})), "needs_city");
    assert.equal(await bot.refused("hosts_add",
      add("handle", {instagram: "https://example.com/not-a-handle"})),
    "endpoint_not_recognized");
    const match = {} as SuppressionMatch;
    for (const [check, code] of [
      [{state: "suppressed", match}, "do_not_contact"],
      [{state: "unavailable"}, "do_not_contact_check_unavailable"],
    ] as Array<[SuppressionCheck, string]>) {
      listing = check;
      assert.equal(await bot.refused("hosts_add", add(check.state)), code);
    }
    listing = {state: "clear"};
    assert.equal(await hosts(), before, "a refused host leaves nothing");
    // Different material under a used request ID is refused, not merged.
    await bot.refused("hosts_add", {...add("supper"), name: "Example Other"});
  });

test("a held lead is finished with the detail it lacked",
  {skip: !enabled}, async () => {
    const packet = {sourceId: "find-list", contentHash: "c".repeat(64),
      mappingVersion: "find-v1", createMissing: true, rows: [{
        sourceRowId: "row-1", organizerId: null, name: "Example Held",
        researchStatus: "new", summary: null, cohortIds: [],
        originalCells: [{column: "Contact email",
          value: "private.lead@example.test"}], identity: {city: "Mumbai"}}]};
    const preview = await executeSalesRead(owner, "imports.preview", packet,
      service()) as Data;
    await person("imports.apply", {...packet, requestId: "find-import-01",
      previewHash: preview.previewHash});
    const [lead] = rows(await bot.tool("leads_list"));
    assert.deepEqual([lead.name, lead.canComplete, lead.filledColumns],
      ["Example Held", true, ["Contact email"]]);
    const {importId, rowId} = lead;
    assert.equal(await bot.refused("leads_complete", {importId, rowId,
      requestId: "find-lead-001"}), "needs_public_identity");
    const finish = {importId, rowId, requestId: "find-lead-002",
      instagram: "example.held"};
    const done = await bot.tool("leads_complete", finish);
    assert.equal(done.status, "created");
    assert.deepEqual(await bot.tool("leads_complete", finish), done);
    assert.deepEqual(rows(await bot.tool("leads_list")), []);
    assert.equal(await bot.refused("leads_complete", {...finish,
      requestId: "find-lead-003", rowId: "099"}), "lead_not_found");
    assert.equal(bot.answers.join("\n").includes("private.lead"), false);
  });

test("holds say why, and the assistant can neither lift nor work around one",
  {skip: !enabled}, async () => {
    const {organizerId} = await bot.tool("hosts_add", add("quiet"));
    const read = () => bot.tool("hosts_get", {organizerId});
    const revision = async () => ((await read()).account as Data).revision;
    await person("accounts.setSuppression", {requestId: "find-hold-001",
      organizerId, status: "suppressed",
      reason: "Asked us to stop.", expectedRevision: await revision()});
    const hold = ((await read()).holds as Data[])[0];
    assert.deepEqual([hold.code, hold.reason],
      ["do_not_contact", "Asked us to stop."]);
    assert.deepEqual((await bot.names()).filter((name) =>
      /suppress|contactability|review/iu.test(name)), []);
    await bot.refused("hosts_update", {organizerId,
      requestId: "find-hold-002", expectedRevision: await revision(),
      patch: {researchStatus: "qualified"}});
    assert.equal(((await read()).holds as Data[])[0].code, "do_not_contact");
  });

test("an assistant limited to some hosts can't find or add others",
  {skip: !enabled}, async () => {
    const mine = String((await bot.tool("hosts_add", add("mine")))
      .organizerId);
    const other = String((await bot.tool("hosts_add", add("other")))
      .organizerId);
    const narrow = assistant(door, await connect(door,
      {permissions: ["records"], organizerIds: [mine]}));
    assert.deepEqual((await narrow.names()).filter((name) =>
      ["hosts_add", "leads_list", "leads_complete"].includes(name)), []);
    await narrow.refused("hosts_add", add("sneaky"));
    await narrow.refused("hosts_get", {organizerId: other});
    await narrow.refused("contacts_list", {organizerId: other});
    assert.equal(((await narrow.tool("hosts_get", {organizerId: mine}))
      .account as Data).organizerId, mine);
  });
