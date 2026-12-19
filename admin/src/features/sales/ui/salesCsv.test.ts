import {describe, expect, it} from "vitest";
import {parseSalesCsv, salesImportPacket} from "./salesCsv";

describe("Sales CSV import mapping", () => {
  it("parses quoted commas, newlines, escaped quotes, and a BOM", () => {
    expect(parseSalesCsv("\uFEFFname,status,summary\r\n" +
      '"Host, North",needs_research,"Line one\nLine ""two"""\r\n'))
      .toEqual([["name", "status", "summary"],
        ["Host, North", "needs_research", 'Line one\nLine "two"']]);
  });

  it("makes stable batches and preserves original cells without trusting statuses", () => {
    const rows = [["id", "name", "status"], ...Array.from({length: 26}, (_, index) =>
      [`host-${index + 1}`, `Host ${index + 1}`, "needs_research"])];
    const mapping = {organizerId: 0, name: 1, researchStatus: 2, summary: -1};
    const first = salesImportPacket(rows, mapping, "reviewed-file", "a".repeat(64), 0);
    const second = salesImportPacket(rows, mapping, "reviewed-file", "a".repeat(64), 1);
    expect(first.rows).toHaveLength(25);
    expect(second.rows[0]).toMatchObject({sourceRowId: "row-27", organizerId: "host-26",
      name: "Host 26", researchStatus: "needs_research"});
    expect(second.rows[0].originalCells).toEqual([
      {column: "id", value: "host-26"}, {column: "name", value: "Host 26"},
      {column: "status", value: "needs_research"},
    ]);
    rows[26][2] = "ready_to_send";
    const unknown = salesImportPacket(rows, mapping, "reviewed-file", "a".repeat(64), 1);
    expect(unknown.rows[0].researchStatus).toBe("needs_research");
    expect(unknown.rows[0].originalCells?.[2].value).toBe("ready_to_send");
  });

  it("keeps missing canonical identities unresolved for server review", () => {
    const packet = salesImportPacket([["name", "status"],
      ["North Club", "needs_research"]],
    {organizerId: -1, name: 0, researchStatus: 1, summary: -1},
    "reviewed-file", "a".repeat(64), 0);
    expect(packet.rows[0].organizerId).toBeNull();
  });

  it("sends identity cells only for rows with no host ID", () => {
    const rows = [["id", "Organiser", "Instagram", "Contact route", "City"],
      ["", "North Club", "@lantern.north", "DM or host@example.com", "Mumbai"],
      ["host-9", "South Club", "@lantern.south", "", "Pune"],
      ["", "East Club", "", "", ""]];
    const mapping = {organizerId: 0, name: 1, researchStatus: -1, summary: -1,
      instagram: 2, contact: 3, city: 4};
    const packet = salesImportPacket(rows, mapping, "file", "a".repeat(64), 0);
    expect(packet.mappingVersion).toBe("csv-v2");
    expect(packet.rows[0].identity).toEqual({instagram: "@lantern.north", city: "Mumbai",
      contact: "DM or host@example.com"});
    expect(packet.rows[1].identity).toBeUndefined();
    expect(packet.rows[2].identity).toBeUndefined();
    const plain = salesImportPacket(rows, {organizerId: 0, name: 1, researchStatus: -1, summary: -1},
      "file", "a".repeat(64), 0);
    expect(plain.mappingVersion).toBe("csv-v1");
  });

  it("asks the server to add new hosts only when identity columns are mapped", () => {
    const rows = [["Organiser", "Instagram"], ["North Club", "@lantern.north"]];
    const withIdentity = {organizerId: -1, name: 0, researchStatus: -1, summary: -1, instagram: 1};
    expect(salesImportPacket(rows, withIdentity, "file", "a".repeat(64), 0, {createMissing: true}).createMissing)
      .toBe(true);
    expect(salesImportPacket(rows, withIdentity, "file", "a".repeat(64), 0).createMissing).toBeUndefined();
    expect(salesImportPacket(rows, {organizerId: -1, name: 0, researchStatus: -1, summary: -1}, "file",
      "a".repeat(64), 0, {createMissing: true}).createMissing).toBeUndefined();
  });

  it("needs only a name column and normalizes familiar status labels", () => {
    const rows = [["Host", "Old status", "Old score"], ["North Club", "Ready for review", "85"]];
    const unmapped = salesImportPacket(rows,
      {organizerId: -1, name: 0, researchStatus: -1, summary: -1}, "file", "a".repeat(64), 0);
    expect(unmapped.rows[0].researchStatus).toBe("needs_research");
    expect(unmapped.rows[0].originalCells?.[2]).toEqual({column: "Old score", value: "85"});
    const mapped = salesImportPacket(rows,
      {organizerId: -1, name: 0, researchStatus: 1, summary: -1}, "file", "a".repeat(64), 0);
    expect(mapped.rows[0].researchStatus).toBe("ready_for_review");
  });
});
