import type {SalesImportIdentity, SalesImportPacket, SalesResearchStatus} from "../api/salesTypes";

const statuses = new Set<SalesResearchStatus>([
  "new", "needs_research", "ready_for_review", "qualified", "benchmark_only",
  "no_fit", "archived",
]);

export function parseSalesCsv(source: string): string[][] {
  const rows: string[][] = [];
  let row: string[] = [];
  let field = "";
  let quoted = false;
  for (let index = 0; index < source.length; index += 1) {
    const char = source[index];
    if (char === '"') {
      if (quoted && source[index + 1] === '"') {field += '"'; index += 1;}
      else if (quoted) quoted = false;
      else if (!field) quoted = true;
      else throw new Error("CSV has an unexpected quote. Check the file format.");
    } else if (quoted) field += char;
    else if (char === ",") {row.push(field); field = "";}
    else if (char === "\n" || char === "\r") {
      if (char === "\r" && source[index + 1] === "\n") index += 1;
      row.push(field); field = "";
      if (row.some((cell) => cell.trim())) rows.push(row);
      row = [];
    } else field += char;
  }
  if (quoted) throw new Error("CSV has an unclosed quoted value.");
  if (field || row.length) {
    row.push(field);
    if (row.some((cell) => cell.trim())) rows.push(row);
  }
  if (rows.length < 2) throw new Error("CSV needs a header and at least one data row.");
  if (rows.length > 501) throw new Error("Limit this upload to 500 rows; split larger files.");
  const width = rows[0].length;
  if (width > 60 || rows[0].some((cell) => cell.length > 160) ||
    rows.slice(1).some((cells) => cells.some((cell) => cell.length > 2000))) {
    throw new Error("Use at most 60 columns, short column names, and cells under 2,000 characters. No data was imported.");
  }
  if (rows.some((cells) => cells.length !== width)) {
    throw new Error("CSV rows have different column counts. Check quoting and separators.");
  }
  rows[0][0] = rows[0][0].replace(/^\uFEFF/u, "");
  return rows;
}

export interface SalesCsvMapping {
  organizerId: number;
  name: number;
  researchStatus: number;
  summary: number;
  /** Identity columns; a missing one counts as unmapped. */
  instagram?: number;
  website?: number;
  email?: number;
  phone?: number;
  city?: number;
  contact?: number;
}

/** The identity columns, in the order the sheet offers them. */
export const salesCsvIdentityColumns = ["instagram", "website", "email", "phone", "city", "contact"] as const;

function identityCells(cells: string[], mapping: SalesCsvMapping): SalesImportIdentity | null {
  const identity: SalesImportIdentity = {};
  for (const key of salesCsvIdentityColumns) {
    const index = mapping[key] ?? -1;
    const value = index < 0 ? "" : (cells[index]?.trim() ?? "");
    if (value) identity[key] = value.slice(0, key === "contact" ? 2000 : key === "phone" ? 200 : key === "city" ? 160 : 500);
  }
  return Object.keys(identity).length ? identity : null;
}

/** One batch of 25 rows, as the server previews and applies it. */
export function salesImportPacket(rows: string[][], mapping: SalesCsvMapping,
  sourceId: string, contentHash: string, batch: number,
  {createMissing = false}: {createMissing?: boolean} = {}): SalesImportPacket {
  if (!/^[A-Za-z0-9][A-Za-z0-9._:-]{0,95}$/u.test(sourceId.trim())) {
    throw new Error("Source ID must start with a letter or digit and use at most 96 letters, digits, dots, underscores, colons, or hyphens.");
  }
  if (mapping.name < 0) {
    throw new Error("Choose the host name column before previewing.");
  }
  const batchRows = rows.slice(1 + batch * 25, 1 + (batch + 1) * 25);
  if (!batchRows.length) throw new Error("This batch has no rows.");
  const mapped = batchRows.map((cells, index) => {
    const line = batch * 25 + index + 2;
    const name = cells[mapping.name]?.trim() ?? "";
    const statusText = cells[mapping.researchStatus]?.trim()
      .toLowerCase().replaceAll(/[\s-]+/gu, "_") ?? "";
    const status: SalesResearchStatus = statuses.has(statusText as SalesResearchStatus) ?
      statusText as SalesResearchStatus : "needs_research";
    if (!name) throw new Error(`Row ${line}: host name is blank.`);
    const organizerId = mapping.organizerId < 0 ? null :
      (cells[mapping.organizerId]?.trim() || null);
    const summary = mapping.summary < 0 ? undefined :
      (cells[mapping.summary]?.trim() || null);
    // A row that names its host needs no identity lookup.
    const identity = organizerId ? null : identityCells(cells, mapping);
    return {sourceRowId: `row-${line}`, organizerId, name,
      researchStatus: status, ...(summary === undefined ? {} : {summary}),
      ...(identity ? {identity} : {}),
      originalCells: cells.map((value, column) => ({column: rows[0][column], value}))};
  });
  const hasIdentity = salesCsvIdentityColumns.some((key) => (mapping[key] ?? -1) >= 0);
  return {sourceId: sourceId.trim(), contentHash, mappingVersion: hasIdentity ? "csv-v2" : "csv-v1",
    // New hosts need identity cells to be made from, so the choice applies only with them.
    ...(createMissing && hasIdentity ? {createMissing: true} : {}), rows: mapped};
}
