import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, renderHook, waitFor} from "@testing-library/react";
import type {ReactNode} from "react";
import {beforeEach, describe, expect, it, vi} from "vitest";
import {useSalesSettingsController} from "./useSalesSettingsController";

const repository = vi.hoisted(() => ({
  applySalesImport: vi.fn(), applySalesImportCompensation: vi.fn(), createSalesCustomField: vi.fn(),
  listSalesCustomFields: vi.fn(), listSalesImports: vi.fn(), searchCanonicalOrganizers: vi.fn(),
  applySalesHeldLead: vi.fn(), dismissSalesHeldLead: vi.fn(), listSalesHeldLeads: vi.fn(),
}));
vi.mock("../api/salesRepository", () => repository);

const wrapper = ({children}: {children: ReactNode}) => (
  <QueryClientProvider client={new QueryClient({defaultOptions: {queries: {retry: false}}})}>{children}</QueryClientProvider>
);
const packet = {sourceId: "file-a", contentHash: "a".repeat(64), mappingVersion: "csv-v1",
  rows: [{sourceRowId: "row-2", organizerId: null, name: "Host", researchStatus: "needs_research" as const}]};
const batch = {importId: "import-1", sourceId: "file-a", rowCount: 1, counts: {created: 1},
  appliedAt: "2026-10-28T10:00:00.000Z", appliedBy: "owner"};

describe("useSalesSettingsController", () => {
  beforeEach(() => {
    vi.clearAllMocks();
    repository.listSalesCustomFields.mockResolvedValue({rows: []});
    repository.listSalesImports.mockResolvedValue({rows: [batch], nextCursor: null});
    repository.listSalesHeldLeads.mockResolvedValue({rows: [], nextCursor: null});
    repository.searchCanonicalOrganizers.mockResolvedValue([]);
  });

  it("groups the applied batches into imports", async () => {
    const {result} = renderHook(() => useSalesSettingsController({canCorrect: true, onError: vi.fn(), onNotice: vi.fn()}), {wrapper});
    await waitFor(() => expect(result.current.groups).toHaveLength(1));
    expect(result.current.groups[0]).toMatchObject({sourceId: "file-a", added: 1});
  });

  it("reports a refused batch and keeps the same request ID for the retry", async () => {
    const onError = vi.fn();
    const onNotice = vi.fn();
    repository.applySalesImport.mockRejectedValue(new Error("Import changed since the reviewed preview."));
    const {result} = renderHook(() => useSalesSettingsController({canCorrect: true, onError, onNotice}), {wrapper});
    let saved: unknown = "not called";
    await act(async () => { saved = await result.current.applyImport(packet, "reviewed"); });
    expect(saved).toBeNull();
    expect(onError).toHaveBeenCalledWith("Import changed since the reviewed preview.");
    expect(onNotice).not.toHaveBeenCalled();
    await act(async () => { await result.current.applyImport(packet, "reviewed"); });
    const ids = repository.applySalesImport.mock.calls.map((call) => (call[0] as {requestId: string}).requestId);
    expect(ids[0]).toBe(ids[1]);
  });

  it("returns what a batch did, says it in the sheet and not a notice, and reads both lists again", async () => {
    const onNotice = vi.fn();
    const applied = {importId: "import-2", rows: [], counts: {created: 1}, effectsApplied: true};
    repository.applySalesImport.mockResolvedValue(applied);
    const {result} = renderHook(() => useSalesSettingsController({canCorrect: true, onError: vi.fn(), onNotice}), {wrapper});
    await waitFor(() => expect(result.current.groups).toHaveLength(1));
    repository.listSalesImports.mockResolvedValue({rows: [{...batch, importId: "import-2", sourceId: "file-b"}, batch], nextCursor: null});
    let saved: unknown;
    await act(async () => { saved = await result.current.applyImport(packet, "reviewed"); });
    expect(saved).toBe(applied);
    expect(onNotice).toHaveBeenLastCalledWith(null);
    await waitFor(() => expect(result.current.groups.map((group) => group.sourceId)).toEqual(["file-b", "file-a"]));
    expect(repository.listSalesHeldLeads).toHaveBeenCalledTimes(2);
  });

  it("adds and dismisses a held lead under its own import, and keeps the request ID for a retry", async () => {
    const lead = {importId: "import-1", rowId: "004", sourceId: "file-a", sourceRowId: "row-6", reason: "new_organizer_needs_identity",
      name: "Lantern Walks", city: "Mumbai", summary: null, cells: [], importedAt: batch.appliedAt};
    const held = {importId: "import-1", rowId: "004", name: "Lantern Walks", identity: {instagram: "@lantern.walks"}};
    repository.applySalesHeldLead.mockRejectedValueOnce(new Error("Offline")).mockResolvedValue({counts: {created: 1}});
    repository.dismissSalesHeldLead.mockResolvedValue({status: "dismissed"});
    const {result} = renderHook(() => useSalesSettingsController({canCorrect: true, onError: vi.fn(), onNotice: vi.fn()}), {wrapper});
    await act(async () => { expect(await result.current.addHeldLead("file-a", held, "hash")).toBe(false); });
    await act(async () => { expect(await result.current.addHeldLead("file-a", held, "hash")).toBe(true); });
    const [first, second] = repository.applySalesHeldLead.mock.calls.map((call) => call[0] as {requestId: string});
    expect(first).toEqual({sourceId: "file-a", held, previewHash: "hash", requestId: second!.requestId});
    await act(async () => { expect(await result.current.dismissHeldLead(lead, "Closed")).toBe(true); });
    expect(repository.dismissSalesHeldLead.mock.calls[0]?.[0]).toMatchObject({sourceId: "file-a",
      dismiss: {importId: "import-1", rowId: "004", reason: "Closed"}});
  });

  it("only searches privacy cases for the owner, and only from two letters", async () => {
    const owner = renderHook(() => useSalesSettingsController({canCorrect: true, onError: vi.fn(), onNotice: vi.fn()}), {wrapper});
    act(() => owner.result.current.setPrivacyText("H"));
    await new Promise((resolve) => setTimeout(resolve, 350));
    expect(repository.searchCanonicalOrganizers).not.toHaveBeenCalled();
    act(() => owner.result.current.setPrivacyText("Harbor"));
    await waitFor(() => expect(repository.searchCanonicalOrganizers).toHaveBeenCalledWith("Harbor"));
    vi.clearAllMocks();
    const admin = renderHook(() => useSalesSettingsController({canCorrect: false, onError: vi.fn(), onNotice: vi.fn()}), {wrapper});
    act(() => admin.result.current.setPrivacyText("Harbor"));
    await new Promise((resolve) => setTimeout(resolve, 350));
    expect(repository.searchCanonicalOrganizers).not.toHaveBeenCalled();
  });
});
