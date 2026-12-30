import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {cleanup, fireEvent, render, screen, within} from "@testing-library/react";
import {afterEach, beforeAll, beforeEach, expect, it, vi} from "vitest";
import type {SalesImportPacket, SalesImportResult} from "../model/salesTypes";
import {salesImportTemplate} from "../model/salesImportColumns";
import {useSalesImportSheetController} from "../controllers/useSalesImportSheetController";
import {SalesImportSheetWorkspace} from "./SalesImportSheetWorkspace";

const repository = vi.hoisted(() => ({previewSalesImport: vi.fn(), forecastSalesImport: vi.fn()}));
vi.mock("../api/salesRepository", () => repository);

beforeAll(() => {
  HTMLDialogElement.prototype.showModal = function showModal() { this.open = true; };
  HTMLDialogElement.prototype.close = function close() { this.open = false; };
});
afterEach(() => { cleanup(); vi.restoreAllMocks(); });

type Row = SalesImportPacket["rows"][number];
/** A stand-in server: a row is a new host when new hosts are on and it has a handle. */
const outcome = (createMissing: boolean) => ({sourceRowId, identity}: Pick<Row, "sourceRowId" | "identity">) => {
  if (createMissing && identity?.instagram) {
    return {sourceRowId, organizerId: `org-${sourceRowId}`, disposition: "created" as const, reason: "new_organizer", accountRevision: 0};
  }
  return {sourceRowId, organizerId: null, disposition: "unresolved" as const, accountRevision: null,
    reason: createMissing ? "new_organizer_needs_identity" : "identity_unresolved"};
};
const evaluate = ({createMissing, rows}: {createMissing?: boolean; rows: Array<Pick<Row, "sourceRowId" | "identity">>}) => {
  const outcomes = rows.map(outcome(createMissing === true));
  const created = outcomes.filter((row) => row.disposition === "created").length;
  return {rows: outcomes, counts: {created, matched: 0, duplicate: 0, unresolved: outcomes.length - created, rejected: 0}};
};
const applyImport = vi.fn(async (packet: SalesImportPacket): Promise<SalesImportResult | null> =>
  ({importId: "import-1", effectsApplied: true, ...evaluate(packet)}));

beforeEach(() => {
  vi.clearAllMocks();
  repository.previewSalesImport.mockImplementation(async (packet: SalesImportPacket) =>
    ({previewHash: `${packet.rows[0]?.sourceRowId}-${String(packet.createMissing)}`, effectsApplied: false, ...evaluate(packet)}));
  repository.forecastSalesImport.mockImplementation(async (packet: SalesImportPacket) =>
    ({scope: "whole_file", packetRowCount: packet.rows.length, effectsApplied: false, ...evaluate(packet)}));
});

function Sheet() {
  return <SalesImportSheetWorkspace controller={useSalesImportSheetController({applyImport})} isSaving={false} onClose={vi.fn()} />;
}
const draw = () => render(<QueryClientProvider client={new QueryClient()}>
  <Sheet /></QueryClientProvider>);
const choose = (csv: string) => {
  const file = new File([csv], "fair-list.csv", {type: "text/csv"});
  Object.defineProperties(file, {text: {value: async () => csv}, arrayBuffer: {value: async () => new TextEncoder().encode(csv).buffer}});
  fireEvent.change(screen.getByLabelText("Choose CSV"), {target: {files: [file]}});
};
/** 88 rows in four batches; every fourth has no contact details. */
const file = `name,city,summary,contact_instagram,contact_email,contact_phone,contact_website,fit_score\n${Array.from({length: 88},
  (_, index) => `Host ${index},Mumbai,Note,${index % 4 ? `@synthetic.host${index}` : ""},,,,5`).join("\n")}\n`;
const fact = (section: HTMLElement, label: string) => within(section).getByText(label).nextElementSibling?.textContent;
const sectionOf = (title: string) => screen.getByText(title).closest("section") as HTMLElement;

it("lists the accepted columns and hands out a template before a file is chosen", async () => {
  const saved: Blob[] = [];
  Object.assign(URL, {createObjectURL: (blob: Blob) => { saved.push(blob); return "blob:template"; }, revokeObjectURL: vi.fn()});
  const click = vi.spyOn(HTMLAnchorElement.prototype, "click").mockImplementation(() => undefined);
  draw();
  expect(screen.getByText("Columns you can include")).toBeTruthy();
  expect(screen.getAllByText("Required")).toHaveLength(1);
  fireEvent.click(screen.getByRole("button", {name: "Download a CSV template"}));
  expect(click).toHaveBeenCalledOnce();
  expect(saved[0]?.size).toBe(salesImportTemplate.length);
  choose(file);
  await screen.findByText("Matched automatically");
  expect(screen.queryByText("Columns you can include")).toBeNull();
});

it("matches the reported columns, says which are unused, and adds hosts without a further choice", async () => {
  draw();
  choose(file);
  expect((await screen.findByText("Matched automatically")).nextElementSibling?.textContent).toBe(
    "Name: name, City: city, Instagram: contact_instagram, Website: contact_website, Email: contact_email, " +
    "Phone: contact_phone, Summary: summary");
  expect(screen.getByText("Not used, but kept with each row").nextElementSibling?.textContent).toBe("fit_score");
  expect((screen.getByRole("checkbox", {name: /Add a new host/u}) as HTMLInputElement).checked).toBe(true);
  expect(await screen.findByRole("button", {name: "Apply batch 1: add 18, update 0"})).toBeTruthy();
  expect(applyImport).not.toHaveBeenCalled();
});

it("asks for a choice only where the columns are unclear, and keeps every choice changeable", async () => {
  draw();
  choose("name,city,Mobile,WhatsApp\nHarbor,Mumbai,98765 43210,\n");
  expect((await screen.findByText("More than one column fits, so choose one")).nextElementSibling?.textContent)
    .toBe("Phone: Mobile or WhatsApp");
  fireEvent.change(screen.getByLabelText("Phone"), {target: {value: "2"}});
  expect(screen.queryByText("More than one column fits, so choose one")).toBeNull();
  fireEvent.click(screen.getByRole("button", {name: "Hide the columns"}));
  expect(screen.queryByLabelText("Phone")).toBeNull();
  fireEvent.click(screen.getByRole("button", {name: "Change columns"}));
  expect((screen.getByLabelText("Phone") as HTMLSelectElement).value).toBe("2");
});

it("says once, not once a row, that new hosts are off", async () => {
  draw();
  choose(file);
  await screen.findByText("Whole file");
  fireEvent.click(screen.getByRole("checkbox", {name: /Add a new host/u}));
  expect(await screen.findByText("66 rows will be skipped because adding new hosts is off.")).toBeTruthy();
  fireEvent.click(screen.getByRole("button", {name: "Add them as new hosts"}));
  expect(await screen.findByRole("button", {name: "Apply batch 1: add 18, update 0"})).toBeTruthy();
  expect(screen.queryByText(/adding new hosts is off/u)).toBeNull();
  expect(screen.getByText("7 rows: a new host needs an Instagram, site, email or phone")).toBeTruthy();
});

it("shows what each batch did and leaves a summary of the whole import on screen", async () => {
  draw();
  choose(file);
  await screen.findByText(/^This counts rows that match a host an earlier batch adds/u);
  expect(fact(sectionOf("Whole file"), "New hosts")).toBe("66");
  for (const batch of [1, 2, 3, 4]) {
    await screen.findByRole("button", {name: new RegExp(`^Apply batch ${batch}: add 1[0-9]`, "u")});
    if (batch > 1) expect(fact(sectionOf(`Batch ${batch - 1} is applied`), "Hosts added")).toMatch(/^1[89]$/u);
    fireEvent.click(screen.getByRole("checkbox", {name: "I reviewed every row in this batch"}));
    fireEvent.click(screen.getByRole("button", {name: new RegExp(`^Apply batch ${batch}`, "u")}));
  }
  await screen.findByText("Fair list is imported");
  const summary = sectionOf("Fair list is imported");
  expect([fact(summary, "Rows in the file"), fact(summary, "Hosts added"), fact(summary, "Hosts updated"), fact(summary, "Rows skipped")])
    .toEqual(["88", "66", "0", "22"]);
  expect(screen.getByText("22 rows: a new host needs an Instagram, site, email or phone")).toBeTruthy();
  expect(screen.getByText(/^22 rows are kept in Leads to check/u)).toBeTruthy();
  expect(screen.getByRole("button", {name: "Done"})).toBeTruthy();
  expect(applyImport).toHaveBeenCalledTimes(4);
});

it("still previews each batch when the whole file can't be forecast", async () => {
  repository.forecastSalesImport.mockRejectedValue(new Error("Offline"));
  draw();
  choose(file);
  expect(await screen.findByText("The whole file could not be forecast")).toBeTruthy();
  expect(await screen.findByRole("button", {name: /^Apply batch 1/u})).toBeTruthy();
});

it("doesn't say a batch adds 0 hosts when it could not be checked", async () => {
  repository.previewSalesImport.mockRejectedValue(Object.assign(new Error("internal"), {code: "functions/internal"}));
  render(<QueryClientProvider client={new QueryClient({defaultOptions: {queries: {retry: false}}})}><Sheet /></QueryClientProvider>);
  choose(file);
  expect(await screen.findByText("This batch could not be checked")).toBeTruthy();
  expect(screen.getByText("Nothing was added or updated. Try again.")).toBeTruthy();
  expect(screen.getByRole("button", {name: "Apply batch 1"})).toBeTruthy();
  expect(screen.queryByRole("button", {name: /add 0/u})).toBeNull();
});
