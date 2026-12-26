import {describe, expect, it} from "vitest";
import type {SalesHeldLead} from "../model/salesTypes";
import {heldLeadDetails, heldLeadTitle} from "./useSalesHeldLeadsController";

const lead = (over: Partial<SalesHeldLead>): SalesHeldLead => ({importId: "import-1", rowId: "012", sourceId: "october-list",
  sourceRowId: "row-14", reason: "new_organizer_needs_identity", name: null, city: null, summary: null, cells: [],
  importedAt: "2026-10-28T10:00:00.000Z", ...over});

describe("held lead details", () => {
  it("reads what the row already says from its own columns", () => {
    const row = lead({cells: [{column: "Organiser", value: "Lantern Walks "}, {column: "city", value: "Mumbai"},
      {column: "contact_phone", value: "98765 43210"}, {column: "fit_score", value: "5"}]});
    expect(heldLeadDetails(row)).toEqual({name: "Lantern Walks", city: "Mumbai", phone: "98765 43210", instagram: "", website: "", email: ""});
    expect(heldLeadTitle(row)).toBe("Lantern Walks");
  });

  it("prefers the name and city the import stored", () => {
    const row = lead({name: "Harbor Supper Club", city: "Pune", cells: [{column: "name", value: "Other"}, {column: "city", value: "Mumbai"}]});
    expect(heldLeadDetails(row)).toMatchObject({name: "Harbor Supper Club", city: "Pune"});
  });

  it("names a row by its place when no column is a name", () => {
    expect(heldLeadTitle(lead({cells: [{column: "Column A", value: "Lantern"}]}))).toBe("Row 14 of October list");
  });
});
