import {brand} from "@catch/brand";
import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {cleanup, fireEvent, render, screen, waitFor, within} from "@testing-library/react";
import {afterEach, beforeAll, beforeEach, expect, it, vi} from "vitest";
import {AdminPendingOperationProvider} from "../../../shared/pendingOperation";
import {SalesSettingsRouteScreen} from "./SalesSettingsRouteScreen";

const repository = vi.hoisted(() => ({
  applySalesImport: vi.fn(), applySalesImportCompensation: vi.fn(), createSalesCustomField: vi.fn(),
  listSalesCustomFields: vi.fn(), listSalesImports: vi.fn(), listSalesImportHosts: vi.fn(),
  applySalesHeldLead: vi.fn(), dismissSalesHeldLead: vi.fn(), forecastSalesImport: vi.fn(), listSalesHeldLeads: vi.fn(),
  previewSalesHeldLead: vi.fn(), previewSalesImport: vi.fn(), previewSalesImportCompensation: vi.fn(), searchCanonicalOrganizers: vi.fn(),
  confirmSalesOutreach: vi.fn(), getSalesOutreachStatus: vi.fn(), nextSalesOutreach: vi.fn(),
  saveSalesOutreachPolicy: vi.fn(), saveSalesOutreachTemplates: vi.fn(), saveSalesQualificationPolicy: vi.fn(),
}));
vi.mock("../api/salesRepository", () => repository);

beforeAll(() => {
  HTMLDialogElement.prototype.showModal = function showModal() { this.open = true; };
  HTMLDialogElement.prototype.close = function close() { this.open = false; };
});
afterEach(cleanup);
beforeEach(() => {
  vi.clearAllMocks();
  repository.listSalesCustomFields.mockResolvedValue({rows: [{fieldId: "sales.ticket_platform_today", label: "Ticket platform today", type: "enum",
    recordType: "account", helpText: "Where they sell", enumOptions: ["Luma", "UPI"], revision: 1}]});
  repository.listSalesImports.mockResolvedValue({nextCursor: null, rows: [{importId: "import-1", sourceId: "october-list", rowCount: 25,
    counts: {created: 20, matched: 2, duplicate: 1, unresolved: 2, rejected: 0}, appliedAt: "2026-10-28T10:00:00.000Z", appliedBy: "owner"}]});
  repository.createSalesCustomField.mockResolvedValue({});
  repository.listSalesHeldLeads.mockResolvedValue({rows: [], nextCursor: null});
  repository.getSalesOutreachStatus.mockResolvedValue({policy: null, quota: null, waiting: 0, leased: 0, qualification: null, templates: null});
});

const newClient = () => new QueryClient({defaultOptions: {queries: {retry: false, staleTime: 60_000}}});
const draw = (canCorrect = true, onOpenPrivacy = vi.fn(), client = newClient()) => render(
  <QueryClientProvider client={client}>
    <AdminPendingOperationProvider>
      <SalesSettingsRouteScreen canCorrect={canCorrect} currentUserUid="owner" onError={vi.fn()} onNotice={vi.fn()}
        onOpenPrivacy={onOpenPrivacy} />
    </AdminPendingOperationProvider>
  </QueryClientProvider>,
);

it("lists the fields and imports, with no way to edit a field", async () => {
  draw();
  expect(await screen.findByText("A choice: Luma, UPI · Where they sell")).toBeTruthy();
  expect(await screen.findByText(/^20 hosts added, 2 updated, 3 skipped · 1 batch · applied by you on /u)).toBeTruthy();
  expect(screen.queryByRole("button", {name: /edit/iu})).toBeNull();
});

it("lets only the owner correct an import or find a privacy case", async () => {
  draw(false);
  await screen.findByText("October list");
  expect(screen.queryByRole("button", {name: /^Correct /u})).toBeNull();
  expect(screen.queryByText("Find a host privacy case")).toBeNull();
  expect(screen.getByRole("button", {name: "Import a CSV"})).toBeTruthy();
});

it("opens a host's privacy page from the search, including a host no longer in Sales", async () => {
  repository.searchCanonicalOrganizers.mockResolvedValue([{organizerId: "org-a", name: "Harbor", cityName: "Goa"}]);
  const onOpenPrivacy = vi.fn();
  draw(true, onOpenPrivacy);
  fireEvent.change(screen.getByLabelText("Host name"), {target: {value: "Harbor"}});
  fireEvent.click(await screen.findByRole("button", {name: /Harbor/u}));
  expect(onOpenPrivacy).toHaveBeenCalledWith("org-a");
});

it("adds a field from the sheet, warning about similar names and refusing a duplicate", async () => {
  draw();
  await screen.findByText("Ticket platform today");
  fireEvent.click(screen.getByRole("button", {name: "Add a field"}));
  fireEvent.change(screen.getByLabelText("Field label"), {target: {value: "Ticket platform today"}});
  expect(screen.getByText(/Similar fields: Ticket platform today/u)).toBeTruthy();
  fireEvent.click(screen.getByRole("button", {name: "Add field"}));
  expect(screen.getByRole("alert").textContent).toMatch(/already exists/u);
  expect(repository.createSalesCustomField).not.toHaveBeenCalled();
  fireEvent.change(screen.getByLabelText("Field label"), {target: {value: "Who decides"}});
  fireEvent.click(screen.getByRole("button", {name: "Add field"}));
  await waitFor(() => expect(repository.createSalesCustomField).toHaveBeenCalledOnce());
  expect(repository.createSalesCustomField.mock.calls[0]?.[0]).toMatchObject({field: {fieldId: "sales.who_decides",
    label: "Who decides", type: "string", recordType: "account"}});
  await waitFor(() => expect(screen.queryByRole("button", {name: "Add field"})).toBeNull());
});

it("shows skipped rows from the preview and keeps every row reachable", async () => {
  repository.previewSalesImport.mockResolvedValue({previewHash: "a", effectsApplied: false,
    counts: {created: 1, matched: 0, duplicate: 0, unresolved: 1, rejected: 0},
    rows: [{sourceRowId: "row-2", organizerId: "org-1", disposition: "created", reason: "new_private_companion", accountRevision: null},
      {sourceRowId: "row-3", organizerId: null, disposition: "unresolved", reason: "identity_unresolved", accountRevision: null}]});
  draw();
  fireEvent.click(await screen.findByRole("button", {name: "Import a CSV"}));
  const csv = "id,name\norg-1,First\n,Second\n";
  const file = new File([csv], "hosts.csv", {type: "text/csv"});
  Object.defineProperties(file, {text: {value: async () => csv}, arrayBuffer: {value: async () => new TextEncoder().encode(csv).buffer}});
  fireEvent.change(screen.getByLabelText("Choose CSV"), {target: {files: [file]}});
  expect(await screen.findByText(`1 row: no ${brand.name} host matches it yet`)).toBeTruthy();
  expect(screen.getByText("Second")).toBeTruthy();
  const apply = screen.getByRole("button", {name: "Apply batch 1: add 1, update 0"}) as HTMLButtonElement;
  expect(apply.disabled).toBe(true);
  fireEvent.click(screen.getByRole("button", {name: "See all 2 rows in this batch"}));
  expect(screen.getByText("Row 2: First")).toBeTruthy();
  fireEvent.click(screen.getByRole("checkbox", {name: "I reviewed every row in this batch"}));
  expect(apply.disabled).toBe(false);
});

const settled = {importId: "import-1", sourceId: "october-list", rowCount: 25, counts: {created: 20, matched: 2, duplicate: 1,
  unresolved: 2, rejected: 0}, appliedAt: "2026-10-28T10:00:00.000Z", appliedBy: "owner"};
const reply = () => {
  let finish!: (value: unknown) => void;
  let fail!: (cause: Error) => void;
  const promise = new Promise((resolve, reject) => { finish = resolve; fail = reject; });
  return {promise, finish, fail};
};

it("never says there are no imports while a read is running", async () => {
  // The reported sequence: an empty list read earlier is still cached, an
  // import has been applied since, and the list is being read again.
  const client = newClient();
  repository.listSalesImports.mockResolvedValue({rows: [], nextCursor: null});
  const first = draw(true, vi.fn(), client);
  expect(await screen.findByText("No imports yet")).toBeTruthy();
  first.unmount();

  const again = reply();
  repository.listSalesImports.mockReturnValue(again.promise);
  draw(true, vi.fn(), client);
  expect(screen.queryByText("No imports yet")).toBeNull();
  expect(screen.getByLabelText("Loading imports")).toBeTruthy();
  again.finish({rows: [settled], nextCursor: null});
  expect(await screen.findByText("October list")).toBeTruthy();
  expect(screen.queryByText("Loading imports…")).toBeNull();
});

it("tells a failed read from an empty one, and keeps the rows it has", async () => {
  repository.listSalesImports.mockRejectedValue(new Error("Offline"));
  const client = newClient();
  const first = draw(true, vi.fn(), client);
  expect(await screen.findByText("Imports could not be loaded")).toBeTruthy();
  expect(screen.queryByText("No imports yet")).toBeNull();
  first.unmount();
  client.clear();
  repository.listSalesImports.mockResolvedValue({rows: [settled], nextCursor: null});
  draw(true, vi.fn(), client);
  await screen.findByText("October list");
  repository.listSalesImports.mockRejectedValue(new Error("Offline"));
  await client.invalidateQueries({queryKey: ["sales", "imports"]});
  expect(await screen.findByText("This list could not be refreshed")).toBeTruthy();
  expect(screen.getByText("October list")).toBeTruthy();
});

it("offers no correction for an import that added nothing", async () => {
  repository.listSalesImports.mockResolvedValue({nextCursor: null, rows: [{...settled, counts: {created: 0, matched: 0, duplicate: 0,
    unresolved: 25, rejected: 0}}]});
  draw();
  expect(await screen.findByText(/^No hosts added, 25 skipped/u)).toBeTruthy();
  expect(screen.queryByRole("button", {name: /^Correct /u})).toBeNull();
});

const lead = {importId: "import-1", rowId: "004", sourceId: "october-list", sourceRowId: "row-6", reason: "new_organizer_needs_identity",
  name: null, city: null, summary: null, importedAt: "2026-10-28T10:00:00.000Z",
  cells: [{column: "Host name", value: "Lantern Walks"}, {column: "City", value: "Mumbai"}, {column: "Met at", value: "Book fair"}]};
const checked = (row: object, candidates: object[] = []) => ({previewHash: "hash", effectsApplied: false, counts: {}, candidates,
  rows: [{sourceRowId: "row-6", organizerId: null, accountRevision: null, ...row}]});

it("completes a held lead: details, a check, then the host", async () => {
  repository.listSalesHeldLeads.mockResolvedValue({rows: [lead], nextCursor: null});
  repository.previewSalesHeldLead.mockResolvedValue(checked({disposition: "created", reason: "new_organizer"}));
  repository.applySalesHeldLead.mockResolvedValue({});
  draw();
  expect(await screen.findByText("No contact details · Mumbai · October list")).toBeTruthy();
  fireEvent.click(screen.getByRole("button", {name: /Lantern Walks/u}));
  expect(screen.getByText("Book fair")).toBeTruthy();
  expect((screen.getByLabelText("Name") as HTMLInputElement).value).toBe("Lantern Walks");
  fireEvent.change(screen.getByLabelText("Instagram"), {target: {value: " @lantern.walks "}});
  fireEvent.click(screen.getByRole("button", {name: "Check these details"}));
  const add = await screen.findByRole("button", {name: "Add this host"});
  const held = {importId: "import-1", rowId: "004", name: "Lantern Walks", identity: {instagram: "@lantern.walks", city: "Mumbai"}};
  expect(repository.previewSalesHeldLead).toHaveBeenCalledWith(held);
  // Changed details need a new check.
  fireEvent.change(screen.getByLabelText("Email"), {target: {value: "host@example.com"}});
  expect(screen.queryByRole("button", {name: "Add this host"})).toBeNull();
  fireEvent.change(screen.getByLabelText("Email"), {target: {value: ""}});
  fireEvent.click(screen.getByRole("button", {name: "Check these details"}));
  repository.listSalesHeldLeads.mockResolvedValue({rows: [], nextCursor: null});
  fireEvent.click(await screen.findByRole("button", {name: "Add this host"}));
  await waitFor(() => expect(repository.applySalesHeldLead).toHaveBeenCalledOnce());
  expect(repository.applySalesHeldLead.mock.calls[0]?.[0]).toMatchObject({sourceId: "october-list", previewHash: "hash", held});
  expect(await screen.findByText("No leads are waiting")).toBeTruthy();
  expect(add.isConnected).toBe(false);
});

it("says why a held lead can't be added, and lets a person pick the host it is", async () => {
  repository.listSalesHeldLeads.mockResolvedValue({rows: [lead], nextCursor: null});
  repository.previewSalesHeldLead.mockImplementation(async (held: {organizerId?: string}) => held.organizerId ?
    checked({disposition: "matched", reason: "existing_private_account"}) :
    checked({disposition: "unresolved", reason: "identity_ambiguous"}, [{organizerId: "org-1", name: "Lantern Walks Club", city: "Mumbai"}]));
  repository.applySalesHeldLead.mockResolvedValue({});
  draw();
  fireEvent.click(await screen.findByRole("button", {name: /Lantern Walks/u}));
  fireEvent.click(screen.getByRole("button", {name: "Check these details"}));
  expect(await screen.findByText(/^This could be a host already in/u)).toBeTruthy();
  expect(screen.queryByRole("button", {name: /^Add (this|to)/u})).toBeNull();
  fireEvent.change(screen.getByLabelText("Is it one of these hosts?"), {target: {value: "org-1"}});
  fireEvent.click(await screen.findByRole("button", {name: "Add to the matching host"}));
  await waitFor(() => expect(repository.applySalesHeldLead.mock.calls[0]?.[0]).toMatchObject({held: {organizerId: "org-1"}}));
});

it("dismisses a held lead only with a reason", async () => {
  repository.listSalesHeldLeads.mockResolvedValue({rows: [lead], nextCursor: null});
  repository.dismissSalesHeldLead.mockResolvedValue({status: "dismissed"});
  draw();
  fireEvent.click(await screen.findByRole("button", {name: /Lantern Walks/u}));
  fireEvent.click(screen.getByRole("button", {name: "Dismiss this lead"}));
  const dismiss = screen.getByRole("button", {name: "Dismiss this lead"}) as HTMLButtonElement;
  expect(dismiss.disabled).toBe(true);
  fireEvent.change(screen.getByLabelText("Why dismiss it?"), {target: {value: "Closed last year"}});
  fireEvent.click(dismiss);
  await waitFor(() => expect(repository.dismissSalesHeldLead.mock.calls[0]?.[0]).toMatchObject({
    dismiss: {importId: "import-1", rowId: "004", reason: "Closed last year"}}));
});

it("corrects one host from the import, not typed IDs", async () => {
  repository.listSalesImportHosts.mockResolvedValue({rows: [{importId: "import-1", organizerId: "org-1", name: "Harbor"}]});
  repository.previewSalesImportCompensation.mockResolvedValue({importId: "import-1", organizerId: "org-1", mode: "blocked",
    blockers: ["sibling_import_membership"], accountRevision: 1, cohortIdsRemoved: [], previewHash: "a", alreadyCompensated: false});
  draw();
  fireEvent.click(await screen.findByRole("button", {name: /^Correct /u}));
  expect(screen.queryByLabelText("Applied import ID")).toBeNull();
  const host = await screen.findByLabelText("Host");
  fireEvent.change(host, {target: {value: "import-1|org-1"}});
  expect(await screen.findByText("Another import also touched this host")).toBeTruthy();
  expect(screen.queryByLabelText("Reason for correction")).toBeNull();
  expect((screen.getByRole("button", {name: "Apply correction"}) as HTMLButtonElement).disabled).toBe(true);
});

it("says the existing fields could not be loaded, where a new one is checked against them", async () => {
  repository.listSalesCustomFields.mockRejectedValue(new Error("Offline"));
  draw();
  const title = await screen.findByText("Fields could not be loaded");
  expect(within(title.closest("section") as HTMLElement).queryByText("0")).toBeNull();
  fireEvent.click(screen.getByRole("button", {name: "Add a field"}));
  expect(screen.getByRole("alert").textContent).toMatch(/^The fields you already have could not be loaded/u);
});
