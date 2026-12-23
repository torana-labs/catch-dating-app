import {describe, expect, it} from "vitest";
import type {SalesImportBatch} from "../api/salesTypes";
import {
  salesCorrectionBlocker, salesHeldRowCount, salesImportGroups, salesImportName, salesImportRowProblem, salesImportSkipGroups,
  salesImportSourceId, salesImportSummary, salesListState,
} from "./salesImports";

const batch = (over: Partial<SalesImportBatch>): SalesImportBatch => ({importId: "a", sourceId: "october-list", rowCount: 25,
  counts: {created: 20, matched: 2, duplicate: 1, unresolved: 1, rejected: 1}, appliedAt: "2026-10-28T10:00:00.000Z",
  appliedBy: "owner", ...over});

describe("Sales import labels", () => {
  it("stores a name as an ID the server takes, and reads it back", () => {
    expect(salesImportSourceId("  November outreach: list! ")).toBe("november-outreach-list");
    expect(salesImportSourceId("!!!")).toBe("");
    expect(salesImportName("november-outreach-list")).toBe("November outreach list");
    expect(salesImportName(salesImportSourceId("a".repeat(120)))).toHaveLength(96);
  });

  it("gathers a file's batches, newest first, and totals them", () => {
    const groups = salesImportGroups([
      batch({importId: "b", appliedBy: "teammate", appliedAt: "2026-10-29T10:00:00.000Z"}),
      batch({importId: "c", sourceId: "bandra"}),
      batch({importId: "a"}),
    ]);
    expect(groups.map((group) => group.sourceId)).toEqual(["october-list", "bandra"]);
    expect(groups[0]).toMatchObject({name: "October list", added: 40, updated: 4, skipped: 6, appliedBy: "teammate"});
    expect(groups[0]?.batches.map((item) => item.importId)).toEqual(["b", "a"]);
  });

  it("says what a group did, who applied it and when", () => {
    const [group] = salesImportGroups([batch({})]);
    expect(salesImportSummary(group!, "owner")).toMatch(/^20 hosts added, 2 updated, 3 skipped · 1 batch · applied by you on /u);
    expect(salesImportSummary(group!, "other")).toContain("applied by a teammate");
  });

  it("counts a lead completed later as a host, not as a batch or a skipped row", () => {
    const lead = batch({importId: "lead", rowCount: 1, counts: {created: 1, matched: 0, duplicate: 0, unresolved: 0, rejected: 0},
      fromHeldLead: true});
    const [group] = salesImportGroups([lead, batch({})]);
    expect(salesImportSummary(group!, "owner")).toMatch(/^21 hosts added, 2 updated, 2 skipped · 1 batch · /u);
    // The file's own batches can be on a later page.
    expect(salesImportSummary(salesImportGroups([lead])[0]!, "owner")).toMatch(/^1 host added · applied by you/u);
  });

  it("says plainly when an import added nothing", () => {
    const [group] = salesImportGroups([batch({counts: {created: 0, matched: 0, duplicate: 0, unresolved: 25, rejected: 0}})]);
    expect(salesImportSummary(group!, "owner")).toMatch(/^No hosts added, 25 skipped · 1 batch/u);
  });

  it("calls a list empty only once a read has finished", () => {
    const query = {isError: false, isFetching: false, isSuccess: false};
    expect(salesListState({...query, isFetching: true}, 0)).toBe("loading");
    expect(salesListState({...query, isSuccess: true, isFetching: true}, 0)).toBe("loading");
    expect(salesListState({...query, isSuccess: true}, 0)).toBe("empty");
    expect(salesListState({...query, isError: true}, 0)).toBe("error");
    expect(salesListState({...query, isError: true, isFetching: true}, 0)).toBe("loading");
    expect(salesListState({...query, isError: true}, 3)).toBe("rows");
    expect(salesListState(query, 0)).toBe("loading");
  });

  it("gathers skipped rows by reason, with a few names", () => {
    const row = (sourceRowId: string, disposition: "created" | "unresolved" | "duplicate", reason: string) =>
      ({sourceRowId, disposition, reason});
    const rows = [row("row-2", "created", "new_organizer"), row("row-3", "duplicate", "source_row_imported"),
      ...[4, 5, 6, 7, 8].map((line) => row(`row-${line}`, "unresolved", "new_organizer_needs_identity"))];
    const groups = salesImportSkipGroups(rows, (id) => id === "row-3" ? undefined : `Host ${id.slice(4)}`);
    expect(groups).toEqual([
      {reason: "new_organizer_needs_identity", count: 5, names: "Host 4, Host 5, Host 6 and 2 more"},
      {reason: "source_row_imported", count: 1, names: "Row 3"}]);
    expect(salesHeldRowCount(rows)).toBe(5);
  });

  it("explains known problems in words, and doesn't hide an unknown one", () => {
    expect(salesImportRowProblem("repeated_source_row")).toBe("the same row appears twice");
    expect(salesImportRowProblem("something_new")).toBe("something new");
    expect(salesCorrectionBlocker("sibling_import_membership")).toBe("Another import also touched this host");
    expect(salesCorrectionBlocker("something_new")).toBe("something new");
  });
});
