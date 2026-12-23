import {CatchStack} from "@catch/web-ui";
import type {Meta, StoryObj} from "@storybook/react-vite";
import type {SalesHeldLead, SalesImportPreview, SalesImportResult} from "../features/sales/api/salesTypes";
import {matchSalesImportColumns, noSalesColumns} from "../features/sales/controllers/salesImportColumns";
import {heldLeadDetails, type HeldLeadController} from "../features/sales/controllers/useSalesHeldLeadsController";
import type {SalesImportSheetController} from "../features/sales/controllers/useSalesImportSheetController";
import type {SalesSettingsController} from "../features/sales/controllers/useSalesSettingsController";
import {SalesHeldLeadsWorkspace, SalesHeldLeadWorkspace} from "../features/sales/ui/SalesHeldLeadsWorkspace";
import {SalesImportSheetWorkspace} from "../features/sales/ui/SalesImportSheetWorkspace";

const meta = {
  title: "Admin Dashboard/Sales imports",
  parameters: {catchComponentRegistry: {path: "design/admin/components.json"}},
} satisfies Meta;

export default meta;

type Story = StoryObj<typeof meta>;

const noop = () => undefined;

const headers = ["name", "city", "contact_instagram", "contact_website", "phone", "whatsapp", "notes", "met_at"];
const names = ["Quayside Supper Club", "Northside Walks", "The Saffron Table", "Seaside Sessions", "Moonmoth", "Common Ground"];
const query = {data: undefined, error: null, isError: false, isFetching: false, refetch: noop};
const outcome = (index: number, disposition: SalesImportPreview["rows"][number]["disposition"], reason: string) =>
  ({sourceRowId: `row-${index + 2}`, organizerId: null, disposition, reason, accountRevision: null});
const counts = (created: number, matched: number, unresolved: number) => ({created, matched, duplicate: 0, unresolved, rejected: 0});
// Rows and counts come from the same numbers, as they do in a server answer.
const batchOf = (created: number, matched: number, unresolved: number, withoutChoice = 0) => ({
  counts: counts(created, matched, unresolved + withoutChoice),
  rows: Array.from({length: created + matched + unresolved + withoutChoice}, (_, index) =>
    index < created ? outcome(index, "created", "new_organizer") :
    index < created + matched ? outcome(index, "matched", "existing_private_account") :
    outcome(index, "unresolved", index < created + matched + unresolved ? "new_organizer_needs_identity" : "identity_unresolved")),
});
const preview: SalesImportPreview = {previewHash: "sample", ...batchOf(18, 1, 6), effectsApplied: false};
const result = {importId: "import-sample", ...batchOf(19, 0, 6), effectsApplied: true} satisfies SalesImportResult;
const matched = matchSalesImportColumns(headers);

const emptySheet = {
  headers: [], matched: matchSalesImportColumns([]), nameOf: (id: string) => names[(Number(id.slice(4)) - 2) % names.length], forecast: query,
  fileProblem: "", skippedForChoice: 0, canCreate: false, results: new Map(), lastApplied: null, finished: null, fileName: "",
  fileError: "", name: "", setName: noop, rows: [], rowCount: 0, batchCount: 0, batch: 0, setBatch: noop, applied: [], batchApplied: false,
  mapping: noSalesColumns, setMapping: noop, packet: null, packetError: "", preview: query, reviewed: false, setReviewed: noop,
  showAllRows: false, setShowAllRows: noop, chooseFile: async () => undefined, apply: async () => undefined, createMissing: false,
  setCreateMissing: noop, hasApplied: false,
};
const chosen = {...emptySheet, headers, matched, mapping: matched.mapping, rows: [headers], fileName: "fair-list.csv", name: "Fair list",
  rowCount: 88, batchCount: 4, canCreate: true, createMissing: true, preview: {...query, data: preview},
  forecast: {...query, data: {packetRowCount: 88, counts: counts(60, 6, 22)}}};
const sheet = (model: object) => (
  <SalesImportSheetWorkspace controller={model as SalesImportSheetController} isSaving={false} onClose={noop} />
);

export const SalesImportNoFileStory: Story = {
  name: "Import · accepted columns",
  parameters: {catchComponent: {id: "workspace_sales_import_sheet", states: ["no-file"]}},
  render: () => sheet(emptySheet),
};

export const SalesImportSheetStory: Story = {
  name: "Import · a batch to review",
  parameters: {catchComponent: {id: "workspace_sales_import_sheet", states: ["batch-preview", "skipped-rows"]}},
  render: () => sheet(chosen),
};

export const SalesImportNewHostsOffStory: Story = {
  name: "Import · new hosts off",
  parameters: {catchComponent: {id: "workspace_sales_import_sheet", states: ["new-hosts-off"]}},
  render: () => sheet({...chosen, createMissing: false, skippedForChoice: 60,
    preview: {...query, data: {...preview, ...batchOf(0, 1, 6, 18)}}, forecast: {...query, data: {packetRowCount: 88, counts: counts(0, 6, 82)}}}),
};

export const SalesImportBatchAppliedStory: Story = {
  name: "Import · a batch applied",
  parameters: {catchComponent: {id: "workspace_sales_import_sheet", states: ["batch-applied"]}},
  render: () => sheet({...chosen, batch: 1, lastApplied: 0, results: new Map([[0, result]]), applied: [0], hasApplied: true}),
};

export const SalesImportSummaryStory: Story = {
  name: "Import · finished",
  parameters: {catchComponent: {id: "workspace_sales_import_sheet", states: ["import-summary"]}},
  render: () => sheet({...chosen, hasApplied: true, finished: batchOf(60, 6, 22)}),
};

const leads: SalesHeldLead[] = [
  {importId: "import-1", rowId: "004", sourceId: "fair-list", sourceRowId: "row-6", reason: "new_organizer_needs_identity",
    name: "Lantern Book Circle", city: "Mumbai", summary: null, importedAt: "2026-10-28T10:00:00.000Z",
    cells: [{column: "name", value: "Lantern Book Circle"}, {column: "city", value: "Mumbai"}, {column: "met_at", value: "Book fair"},
      {column: "notes", value: "Monthly readings for about thirty people, usually on a Sunday"}]},
  {importId: "import-1", rowId: "009", sourceId: "fair-list", sourceRowId: "row-11", reason: "new_organizer_needs_city",
    name: "Orchard Supper Table", city: null, summary: null, importedAt: "2026-10-28T10:00:00.000Z", cells: []},
  {importId: "import-1", rowId: "012", sourceId: "fair-list", sourceRowId: "row-14", reason: "identity_ambiguous",
    name: "Northside Walks", city: "Delhi", summary: null, importedAt: "2026-10-28T10:00:00.000Z", cells: []},
];
const list = (over: object = {}) => ({hasNextPage: false, isError: false, isFetching: false, isFetchingNextPage: false, isRefetchError: false,
  isSuccess: true, refetch: noop, fetchNextPage: noop, ...over});
const section = (rows: SalesHeldLead[], heldLeads: object) => (
  <SalesHeldLeadsWorkspace controller={{leads: rows, heldLeads} as Pick<SalesSettingsController, "heldLeads" | "leads">} onOpen={noop} />
);

export const SalesHeldLeadsStory: Story = {
  name: "Needs contact details · list states",
  parameters: {catchComponent: {id: "workspace_sales_held_leads", states: ["list", "loading", "empty", "error"]}},
  render: () => (
    <CatchStack gap="section">
      {section(leads, list())}
      {section([], list({isFetching: true}))}
      {section([], list())}
      {section([], list({isError: true, isSuccess: false}))}
    </CatchStack>
  ),
};

const form = (lead: SalesHeldLead, over: object = {}) => ({details: heldLeadDetails(lead), picked: "", reason: "", setReason: noop,
  preview: query, outcome: undefined, canAdd: false, candidates: [], setDetail: noop, pickHost: noop, canCheck: true, check: noop,
  add: async () => true, dismiss: async () => true, ...over}) as unknown as HeldLeadController;

export const SalesHeldLeadStory: Story = {
  name: "Needs contact details · a lead to add",
  parameters: {catchComponent: {id: "workspace_sales_held_lead", states: ["complete"]}},
  render: () => <SalesHeldLeadWorkspace isSaving={false} lead={leads[0]!} onClose={noop} controller={form(leads[0]!, {canAdd: true,
    details: {...heldLeadDetails(leads[0]!), instagram: "@lantern.example"}, outcome: outcome(4, "created", "new_organizer")})} />,
};

export const SalesHeldLeadMatchStory: Story = {
  name: "Needs contact details · could be a host",
  parameters: {catchComponent: {id: "workspace_sales_held_lead", states: ["choose-host"]}},
  render: () => <SalesHeldLeadWorkspace isSaving={false} lead={leads[2]!} onClose={noop} controller={form(leads[2]!, {
    outcome: outcome(12, "unresolved", "identity_ambiguous"),
    candidates: [{organizerId: "northside", name: "Northside Walks", city: "Delhi"}]})} />,
};
