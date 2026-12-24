/* eslint-disable max-len */
import {strict as assert} from "node:assert";
import {test} from "node:test";
import {HttpsError} from "firebase-functions/v2/https";
import {DIRECT_SALES_COLLECTIONS, inventorySalesOrganizer, isPlanPath, type InventoryPort,
  type InventoryRow} from "./inventory";

function memory(rows: InventoryRow[]): InventoryPort {
  const data = new Map(rows.map((row) => [row.path, row]));
  return {
    get: async (path) => data.get(path) ?? null,
    scan: async (collection, organizerId) => [...data.values()].filter((row) =>
      row.path.split("/").length === 2 && row.path.startsWith(`${collection}/`) &&
      (!organizerId || row.data.organizerId === organizerId)),
    scanChild: async (parent, child) => [...data.values()].filter((row) =>
      row.path.startsWith(`${parent}/${child}/`) &&
      row.path.split("/").length === 4),
    scanSentLinks: async (organizerId) => [...data.values()].filter((row) =>
      row.path.startsWith("trackedLinks/") && row.path.split("/").length === 2 &&
      (row.data.subject as {id?: string} | undefined)?.id === organizerId),
  };
}
const sentLink = (id: string, organizerId: string, opens: number): InventoryRow[] => [
  {path: `trackedLinks/${id}`, data: {audience: "personal", linkId: id,
    subject: {kind: "salesAccount", id: organizerId}, recordedOpens: opens}},
  ...Array.from({length: opens}, (_, index) => ({
    path: `trackedLinks/${id}/trackedLinkEvents/open-${index}`,
    data: {type: "opened", linkId: id}})),
];
const privateRow = (path: string, data: Record<string, unknown>): InventoryRow =>
  ({path, data: {schemaVersion: 1, classification: "sales_private", ...data}});

test("every record a plan lists is one the plan may be run with", async () => {
  const {items} = await inventorySalesOrganizer(memory(DIRECT_SALES_COLLECTIONS.map(
    (name) => privateRow(`${name}/one`, {organizerId: "org-a"}))), "org-a");
  assert.equal(items.length, DIRECT_SALES_COLLECTIONS.length);
  assert.deepEqual(items.filter((item) => !isPlanPath(item.path)), []);
  for (const path of ["assistantDelegations/one", "users/one", "salesTasks/one/notes/two",
    "organizerSalesAccounts/one/customValues"]) assert.equal(isPlanPath(path), false, path);
});

test("provider preparation content is scoped for deletion and shared accounting remains retained", async () => {
  const result = await inventorySalesOrganizer(memory([
    privateRow("salesProviderAttempts/attempt-a", {organizerId: "org-a",
      status: "intent", cache: null}),
    privateRow("salesProviderAttempts/attempt-b", {organizerId: "org-b",
      status: "completed", result: {selectionHash: "b".repeat(64)}}),
    privateRow("salesProviderBudgets/month-a", {scopeHash: "c".repeat(64),
      consumed: {modelCalls: 1}}),
  ]), "org-a");
  assert.deepEqual(result.items.map((item) => [item.path, item.disposition]),
    [["salesProviderAttempts/attempt-a", "delete"]]);
  assert.ok(result.blockers.some((item) =>
    item.code === "provider_budget_accounting_retained"));
});

test("inventory deletes only the target relationship and preserves a shared contact", async () => {
  const port = memory([
    privateRow("organizerSalesAccounts/org-a", {organizerId: "org-a"}),
    privateRow("organizerSalesAccounts/org-a/customValues/sales.rank",
      {organizerId: "org-a", value: "lead"}),
    privateRow("salesContactRelationships/rel-a", {organizerId: "org-a",
      contactId: "contact-1"}),
    privateRow("salesContactRelationships/rel-b", {organizerId: "org-b",
      contactId: "contact-1"}),
    privateRow("salesContacts/contact-1", {contactId: "contact-1",
      displayName: "Shared Person"}),
  ]);
  const result = await inventorySalesOrganizer(port, "org-a");
  assert.deepEqual(result.items.map((item) => item.path), [
    "salesContactRelationships/rel-a",
    "organizerSalesAccounts/org-a/customValues/sales.rank",
    "organizerSalesAccounts/org-a",
  ]);
  assert.equal(result.items.some((item) => item.path ===
    "salesContacts/contact-1"), false);
  assert.equal(result.counts.unresolved >= 3, true);
  assert.equal((await inventorySalesOrganizer(port, "org-a")).inventoryHash,
    result.inventoryHash);
});

test("inventory drains attribution dependents before their parents", async () => {
  const rows = [
    privateRow("organizerSalesAccounts/org-a", {organizerId: "org-a"}),
    privateRow("salesImportJobs/job-a", {
      accountEffects: [{organizerId: "org-a"}]}),
    privateRow("salesDemoBlueprints/blueprint-a", {organizerId: "org-a"}),
    privateRow("salesDemoInvitations/invitation-a", {
      blueprintId: "blueprint-a"}),
    privateRow("salesDemoSessions/session-a", {
      invitationId: "invitation-a"}),
    ...Array.from({length: 25}, (_, index) => privateRow(
      `organizerSalesAccounts/org-a/customValues/value-${index}`,
      {organizerId: "org-a"})),
    ...Array.from({length: 25}, (_, index) => privateRow(
      `salesImportJobs/job-a/rows/row-${index}`,
      {organizerId: "org-a"})),
  ];
  const result = await inventorySalesOrganizer(memory(rows), "org-a");
  const paths = result.items.map((item) => item.path);
  const before = (child: string, parent: string) =>
    assert.ok(paths.indexOf(child) < paths.indexOf(parent),
      `${child} must precede ${parent}`);
  before("salesDemoSessions/session-a", "salesDemoInvitations/invitation-a");
  before("salesDemoInvitations/invitation-a", "salesDemoBlueprints/blueprint-a");
  for (let index = 0; index < 25; index++) {
    before(`organizerSalesAccounts/org-a/customValues/value-${index}`,
      "organizerSalesAccounts/org-a");
    before(`salesImportJobs/job-a/rows/row-${index}`,
      "salesImportJobs/job-a");
  }
  assert.equal(result.overflow, false);
  const orphanedChildren = rows.filter((row) =>
    row.path.startsWith("organizerSalesAccounts/org-a/customValues/"));
  const orphaned = await inventorySalesOrganizer(memory(orphanedChildren),
    "org-a");
  assert.equal(orphaned.items.length, 25);
});

test("inventory includes nested import originals but quarantines mixed jobs and receipts", async () => {
  const port = memory([
    privateRow("salesImportRows/line-a", {organizerId: "org-a",
      originalCells: [{column: "notes", value: "private"}]}),
    privateRow("salesImportJobs/job-one", {accountEffects: [
      {organizerId: "org-a"}], importId: "job-one"}),
    privateRow("salesImportJobs/job-one/rows/001", {organizerId: "org-a",
      originalCells: [{column: "notes", value: "private"}]}),
    privateRow("salesImportJobs/job-mixed", {accountEffects: [
      {organizerId: "org-a"}, {organizerId: "org-b"}]}),
    privateRow("salesActionReceipts/receipt-mixed", {organizerId: null,
      result: {rows: [{organizerId: "org-a"}, {organizerId: "org-b"}]}}),
    privateRow("salesImportHistoryRows/history-a", {organizerId: "org-a",
      originalCells: [{column: "score", value: "old"}]}),
  ]);
  const result = await inventorySalesOrganizer(port, "org-a");
  assert.ok(result.items.some((item) => item.path ===
    "salesImportJobs/job-one/rows/001"));
  assert.ok(result.items.some((item) => item.path ===
    "salesImportHistoryRows/history-a"));
  assert.ok(result.blockers.some((item) => item.code === "mixed_organizers"));
  assert.equal(result.items.some((item) => item.path.includes("mixed")), false);
  assert.equal(result.blockers.some((item) => item.fingerprint.includes(
    "receipt-mixed")), false);
});

test("inventory follows an import to the held row its host completed", async () => {
  const held = (rowId: string, organizerId: string) =>
    privateRow(`salesImportJobs/first/rows/${rowId}`, {organizerId: null,
      heldResolution: {status: "resolved", importId: "second", organizerId}});
  const result = await inventorySalesOrganizer(memory([
    privateRow("salesImportJobs/first", {accountEffects: [
      {organizerId: "org-b"}, {organizerId: "org-c"}]}),
    held("001", "org-a"), held("002", "org-b"),
    privateRow("salesImportJobs/second", {accountEffects: [{organizerId: "org-a"}],
      settledHeldRows: [{importId: "first", rowId: "001"}, {importId: "first", rowId: "002"}]}),
    privateRow("salesImportJobs/second/rows/000", {organizerId: "org-a"}),
  ]), "org-a");
  assert.deepEqual(result.items.map((item) => item.path).sort(), [
    "salesImportJobs/first/rows/001", "salesImportJobs/second", "salesImportJobs/second/rows/000"]);
});

test("overflow is explicit and never misreported as complete", async () => {
  const port = memory([]);
  const original = port.scan;
  port.scan = async (collection, organizerId) => {
    if (collection === "salesActionReceipts") {
      throw new HttpsError(
        "resource-exhausted", "bounded scan");
    }
    return original(collection, organizerId);
  };
  const result = await inventorySalesOrganizer(port, "org-a");
  assert.equal(result.overflow, true);
  assert.ok(result.blockers.some((item) => item.code === "scan_overflow"));
});

test("assistant delegation scopes remain unresolved and shared clients are untouched", async () => {
  const port = memory([
    privateRow("assistantDelegations/delegation-a", {
      organizerIds: ["org-a", "org-b"], clientId: "client-a"}),
    privateRow("assistantManagementReceipts/receipt-a", {
      result: {organizerIds: ["org-a"]}}),
    privateRow("assistantClients/client-a", {clientId: "client-a"}),
  ]);
  const result = await inventorySalesOrganizer(port, "org-a");
  assert.ok(result.blockers.some((item) =>
    item.code === "mixed_assistant_scope"));
  assert.ok(result.blockers.some((item) =>
    item.code === "assistant_scope_retirement_required"));
  assert.equal(result.items.some((item) =>
    item.path.startsWith("assistant")), false);
});


test("Host activation cleanup selects only the requested organiser", async () => {
  const result = await inventorySalesOrganizer(memory([
    privateRow("hostPilotEventReviews/event-a", {organizerId: "org-a"}),
    privateRow("hostOrganizerActivations/org-a", {organizerId: "org-a"}),
    privateRow("hostPilotEventReviews/event-b", {organizerId: "org-b"}),
    privateRow("hostOrganizerActivations/org-b", {organizerId: "org-b"}),
  ]), "org-a");
  assert.deepEqual(result.items.map((item) => [item.path, item.disposition]), [
    ["hostOrganizerActivations/org-a", "delete"],
    ["hostPilotEventReviews/event-a", "delete"],
  ]);
});

test("a host's links go with every open, and no one else's or anonymous links do", async () => {
  const result = await inventorySalesOrganizer(memory([
    ...sentLink("link-a", "org-a", 2), ...sentLink("link-b", "org-b", 1),
    {path: "trackedLinks/shared", data: {audience: "anonymous", linkId: "shared", openCount: 4}},
    privateRow("salesOutreachLinks/old-a", {organizerId: "org-a"}),
    privateRow("salesOutreachLinks/old-a/outreachLinkOpens/open-0", {organizerId: "org-a"}),
    privateRow("salesOutreachLinks/old-b", {organizerId: "org-b"}),
  ]), "org-a");
  // Opens first: a deleted link would leave them behind with no owner.
  assert.deepEqual(result.items.map((item) => [item.path, item.disposition]), [
    ["salesOutreachLinks/old-a/outreachLinkOpens/open-0", "delete"],
    ["trackedLinks/link-a/trackedLinkEvents/open-0", "delete"],
    ["trackedLinks/link-a/trackedLinkEvents/open-1", "delete"],
    ["salesOutreachLinks/old-a", "delete"],
    ["trackedLinks/link-a", "delete"],
  ]);
});

test("more opens than one plan holds wait for the next, and their link waits with them", async () => {
  const rows = [privateRow("organizerSalesAccounts/org-a", {organizerId: "org-a"}),
    ...["one", "two", "three"].flatMap((id) => sentLink(id, "org-a", 100))];
  const seen = new Set<string>();
  const plans: number[] = [];
  let left = rows;
  while (left.length > 0) {
    const result = await inventorySalesOrganizer(memory(left), "org-a");
    assert.equal(result.overflow, false);
    assert.ok(result.items.length > 0 && result.items.length <= 240);
    const now = new Set(result.items.map((item) => item.path));
    left = left.filter((row) => !now.has(row.path));
    for (const path of now) seen.add(path);
    // Whatever is left can still be found through its link.
    for (const row of left) {
      assert.ok(left.some((link) => link.path === row.path.split("/").slice(0, 2).join("/")));
    }
    assert.equal(result.blockers.some((item) => item.code === "link_opens_remaining"), left.length > 0);
    plans.push(now.size);
  }
  assert.equal(seen.size, rows.length);
  assert.deepEqual(plans, [240, 64]);
});
