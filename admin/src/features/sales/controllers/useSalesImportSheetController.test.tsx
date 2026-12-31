import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, renderHook, waitFor} from "@testing-library/react";
import type {ReactNode} from "react";
import {beforeEach, describe, expect, it, vi} from "vitest";
import type {SalesImportPacket, SalesImportPreview, SalesImportResult} from "../model/salesTypes";
import {useSalesImportSheetController} from "./useSalesImportSheetController";

const repository = vi.hoisted(() => ({previewSalesImport: vi.fn(), forecastSalesImport: vi.fn()}));
vi.mock("../api/salesRepository", () => repository);

const wrapper = ({children}: {children: ReactNode}) => (
  <QueryClientProvider client={new QueryClient()}>{children}</QueryClientProvider>
);
const csvFile = (csv: string, name = "november-hosts.csv", size?: number) => {
  const file = new File([csv], name, {type: "text/csv"});
  Object.defineProperties(file, {text: {value: async () => csv},
    arrayBuffer: {value: async () => new TextEncoder().encode(csv).buffer},
    ...(size ? {size: {value: size}} : {})});
  return file;
};
const preview = (hash: string): SalesImportPreview => ({previewHash: hash, rows: [], effectsApplied: false,
  counts: {created: 1, matched: 0, duplicate: 0, unresolved: 0, rejected: 0}});
const manyRows = `name,status\n${Array.from({length: 30}, (_, index) => `Host ${index},Needs research`).join("\n")}\n`;

type Apply = (packet: SalesImportPacket, previewHash: string) => Promise<SalesImportResult | null>;
const added: Apply = async ({rows}) => ({importId: "import-1", effectsApplied: true,
  counts: {created: rows.length, matched: 0, duplicate: 0, unresolved: 0, rejected: 0},
  rows: rows.map(({sourceRowId}) => ({sourceRowId, organizerId: "org", disposition: "created", reason: "new_organizer", accountRevision: 0}))});

function setup(applyImport = vi.fn(added)) {
  const hook = renderHook(() => useSalesImportSheetController({applyImport}), {wrapper});
  return {...hook, applyImport};
}
const load = async (hook: ReturnType<typeof setup>, csv = manyRows) => {
  await act(async () => { await hook.result.current.chooseFile(csvFile(csv)); });
};

describe("useSalesImportSheetController", () => {
  beforeEach(() => {
    vi.clearAllMocks();
    repository.previewSalesImport.mockResolvedValue(preview("a"));
    repository.forecastSalesImport.mockResolvedValue({scope: "whole_file", packetRowCount: 30, counts: {created: 30}, rows: [],
      effectsApplied: false});
  });

  it("reads a file, names the import after it and previews the first batch", async () => {
    const hook = setup();
    await load(hook);
    expect(hook.result.current).toMatchObject({fileName: "november-hosts.csv", name: "November hosts", rowCount: 30, batchCount: 2});
    await waitFor(() => expect(repository.previewSalesImport).toHaveBeenCalledOnce());
    const packet = repository.previewSalesImport.mock.calls[0]?.[0] as {sourceId: string; rows: unknown[]};
    expect(packet.sourceId).toBe("november-hosts");
    expect(packet.rows).toHaveLength(25);
  });

  it("refuses a file over 1 MB", async () => {
    const hook = setup();
    await act(async () => { await hook.result.current.chooseFile(csvFile("name\nA\n", "big.csv", 1024 * 1024 + 1)); });
    expect(hook.result.current.fileError).toMatch(/at most 1 MB/u);
    expect(repository.previewSalesImport).not.toHaveBeenCalled();
  });

  it("drops a late preview when the choices change, and asks for the review again", async () => {
    const hook = setup();
    await load(hook);
    await waitFor(() => expect(hook.result.current.preview.data?.previewHash).toBe("a"));
    act(() => hook.result.current.setReviewed(true));
    let finish!: (value: SalesImportPreview) => void;
    repository.previewSalesImport.mockReturnValueOnce(new Promise((done) => { finish = done; }));
    repository.previewSalesImport.mockResolvedValueOnce(preview("c"));
    act(() => hook.result.current.setName("Changed"));
    await waitFor(() => expect(hook.result.current.preview.data).toBeUndefined());
    expect(hook.result.current.reviewed).toBe(false);
    act(() => hook.result.current.setName("Changed again"));
    await waitFor(() => expect(hook.result.current.preview.data?.previewHash).toBe("c"));
    await act(async () => { finish(preview("b")); await Promise.resolve(); });
    expect(hook.result.current.preview.data?.previewHash).toBe("c");
  });

  it("only applies a reviewed batch, then moves to the next", async () => {
    const hook = setup();
    await load(hook);
    await waitFor(() => expect(hook.result.current.preview.data).toBeDefined());
    await act(async () => { await hook.result.current.apply(); });
    expect(hook.applyImport).not.toHaveBeenCalled();
    act(() => hook.result.current.setReviewed(true));
    await act(async () => { await hook.result.current.apply(); });
    expect(hook.applyImport).toHaveBeenCalledOnce();
    expect(hook.result.current).toMatchObject({batch: 1, applied: [0], hasApplied: true, reviewed: false});
    act(() => hook.result.current.setBatch(0));
    expect(hook.result.current.batchApplied).toBe(true);
    expect(hook.result.current.packet).toBeNull();
  });

  it("reads the batch again after a failed apply, which may have committed", async () => {
    const hook = setup(vi.fn<Apply>(async () => null));
    await load(hook);
    await waitFor(() => expect(hook.result.current.preview.data).toBeDefined());
    act(() => hook.result.current.setReviewed(true));
    await act(async () => { await hook.result.current.apply(); });
    expect(hook.result.current).toMatchObject({applied: [], reviewed: false});
    await waitFor(() => expect(repository.previewSalesImport).toHaveBeenCalledTimes(2));
  });

  it("adds new hosts by default once a contact column is matched, until a person says otherwise", async () => {
    const hook = setup();
    await load(hook, "name,city,contact_instagram\nHarbor Supper Club,Mumbai,@harbor.supper.example\n");
    expect(hook.result.current).toMatchObject({canCreate: true, createMissing: true});
    await waitFor(() => expect(repository.previewSalesImport).toHaveBeenCalledOnce());
    expect(repository.previewSalesImport.mock.calls[0]?.[0]).toMatchObject({createMissing: true,
      rows: [{identity: {instagram: "@harbor.supper.example", city: "Mumbai"}}]});
    act(() => hook.result.current.setCreateMissing(false));
    await waitFor(() => expect(repository.previewSalesImport).toHaveBeenCalledTimes(2));
    expect(repository.previewSalesImport.mock.calls[1]?.[0]).not.toHaveProperty("createMissing");
    // A city alone can't make a host, so the choice isn't offered.
    await load(hook, "name,city\nHarbor Supper Club,Mumbai\n");
    expect(hook.result.current).toMatchObject({canCreate: false, createMissing: false});
  });

  it("counts the rows skipped only because new hosts are off", async () => {
    const skipped = (sourceRowId: string) => ({sourceRowId, organizerId: null, disposition: "unresolved" as const,
      reason: "identity_unresolved", accountRevision: null});
    repository.previewSalesImport.mockResolvedValue({...preview("off"), rows: ["row-2", "row-3", "row-4"].map(skipped)});
    const hook = setup();
    // The last row has no contact details, so turning new hosts on wouldn't help it.
    await load(hook, "name,city,ig\nHarbor,Mumbai,@harbor.example\nLantern,Mumbai,@lantern.b\nOrchard,Mumbai,\n");
    act(() => hook.result.current.setCreateMissing(false));
    await waitFor(() => expect(hook.result.current.skippedForChoice).toBe(2));
    act(() => hook.result.current.setCreateMissing(true));
    expect(hook.result.current.skippedForChoice).toBe(0);
  });

  it("forecasts the whole file once, before the first batch, and reads each later batch again", async () => {
    const hook = setup();
    await load(hook);
    await waitFor(() => expect(hook.result.current.forecast.data?.packetRowCount).toBe(30));
    const input = repository.forecastSalesImport.mock.calls[0]?.[0] as {rows: unknown[]; sourceId: string};
    expect(input.sourceId).toBe("november-hosts");
    expect(input.rows).toHaveLength(30);
    expect(input.rows[0]).toEqual({sourceRowId: "row-2", organizerId: null, name: "Host 0"});
    act(() => hook.result.current.setReviewed(true));
    await act(async () => { await hook.result.current.apply(); });
    expect(hook.result.current.forecast.data?.packetRowCount).toBe(30);
    expect(repository.forecastSalesImport).toHaveBeenCalledOnce();
    act(() => hook.result.current.setBatch(0));
    act(() => hook.result.current.setBatch(1));
    await waitFor(() => expect(hook.result.current.preview.data).toBeDefined());
    expect(repository.forecastSalesImport).toHaveBeenCalledOnce();
  });

  it("asks for no forecast of a one-batch file, and says which row stops one", async () => {
    const hook = setup();
    await load(hook, "name\nHarbor\n");
    await new Promise((resolve) => setTimeout(resolve, 450));
    expect(repository.forecastSalesImport).not.toHaveBeenCalled();
    await load(hook, `name,notes\n${"Harbor,x\n".repeat(27)},No name\n`);
    expect(hook.result.current.fileProblem).toMatch(/Row 29: host name is blank/u);
    expect(hook.result.current.packetError).toBe("");
  });

  it("keeps what each batch really did and totals the file at the end", async () => {
    const results: SalesImportResult[] = [
      {importId: "a", effectsApplied: true, counts: {created: 24, matched: 0, duplicate: 0, unresolved: 1, rejected: 0},
        rows: [{sourceRowId: "row-2", organizerId: null, disposition: "unresolved", reason: "new_organizer_needs_identity", accountRevision: null}]},
      // The preview said one new host; by the time it was applied it matched.
      {importId: "b", effectsApplied: true, counts: {created: 1, matched: 4, duplicate: 0, unresolved: 0, rejected: 0}, rows: []}];
    const hook = setup(vi.fn<Apply>(async () => results.shift() ?? null));
    await load(hook);
    for (const expected of [null, {counts: {created: 25, matched: 4, duplicate: 0, unresolved: 1, rejected: 0}}]) {
      await waitFor(() => expect(hook.result.current.preview.data).toBeDefined());
      act(() => hook.result.current.setReviewed(true));
      await act(async () => { await hook.result.current.apply(); });
      if (expected) expect(hook.result.current.finished).toMatchObject(expected);
      else expect(hook.result.current.finished).toBeNull();
    }
    expect(hook.result.current.finished?.rows).toHaveLength(1);
    expect(hook.result.current.nameOf("row-2")).toBe("Host 0");
  });

  it("stops at a blank host name and at a name with nothing to store", async () => {
    const hook = setup();
    await load(hook, "name,notes\n,No name here\n");
    expect(hook.result.current.packetError).toMatch(/host name is blank/u);
    expect(repository.previewSalesImport).not.toHaveBeenCalled();
    await load(hook);
    act(() => hook.result.current.setName("!!!"));
    expect(hook.result.current.packetError).toBe("Give this import a name.");
  });
});
