import {monthDay, readerTimeZone} from "@catch/web-data/dates";
import {brand} from "@catch/brand";
import type {SalesImportBatch, SalesImportPreview} from "./salesTypes";

/** All the batches of one file, which share an import name. */
export interface SalesImportGroup {
  sourceId: string;
  name: string;
  batches: SalesImportBatch[];
  added: number;
  updated: number;
  /** Rows no host came from, less the leads completed since. */
  skipped: number;
  appliedAt: string;
  appliedBy: string;
}

/** The server takes a plain ID, so a name is stored as a slug and read back from it. */
export function salesImportSourceId(name: string): string {
  return name.trim().normalize("NFKD").toLowerCase().replace(/[^a-z0-9]+/gu, "-")
    .replace(/^-+|-+$/gu, "").slice(0, 96);
}

export function salesImportName(sourceId: string): string {
  const words = sourceId.replace(/[-_.:]+/gu, " ").trim();
  return words.charAt(0).toUpperCase() + words.slice(1);
}

export function salesImportSkipped(counts: Record<string, number>): number {
  return (counts.duplicate ?? 0) + (counts.unresolved ?? 0) + (counts.rejected ?? 0);
}

/** Newest batch first, so a group's date and person are its latest batch's. */
export function salesImportGroups(batches: readonly SalesImportBatch[]): SalesImportGroup[] {
  const groups = new Map<string, SalesImportGroup>();
  for (const batch of batches) {
    const group = groups.get(batch.sourceId) ?? {sourceId: batch.sourceId, name: salesImportName(batch.sourceId),
      batches: [], added: 0, updated: 0, skipped: 0, appliedAt: batch.appliedAt, appliedBy: batch.appliedBy};
    group.batches.push(batch);
    group.added += batch.counts.created ?? 0;
    group.updated += batch.counts.matched ?? 0;
    // A lead completed later was one of the file's skipped rows.
    group.skipped += batch.fromHeldLead ? -batch.rowCount : salesImportSkipped(batch.counts);
    groups.set(batch.sourceId, group);
  }
  // The file's own batches may be on a later page than the lead.
  return [...groups.values()].map((group) => ({...group, skipped: Math.max(0, group.skipped)}));
}

/**
 * What a list shows. Empty is a fact the server just confirmed: a list that is
 * empty in the cache while a read is running is still loading. A list with rows
 * keeps showing them through a refresh, or a failed one.
 */
export function salesListState(query: {isError: boolean; isFetching: boolean; isSuccess: boolean}, rowCount: number):
"loading" | "error" | "empty" | "rows" {
  if (rowCount) return "rows";
  if (query.isFetching) return "loading";
  if (query.isError) return "error";
  return query.isSuccess ? "empty" : "loading";
}

const count = (value: number, one: string, many: string) => `${value} ${value === 1 ? one : many}`;

/** "42 hosts added, 3 skipped · 2 batches · applied by you on 28 Oct". */
export function salesImportSummary(group: SalesImportGroup, currentUserUid: string | null): string {
  const changes = [
    group.added ? `${count(group.added, "host", "hosts")} added` : "No hosts added",
    ...(group.updated ? [`${group.updated} updated`] : []),
    ...(group.skipped ? [`${group.skipped} skipped`] : []),
  ].join(", ");
  const who = group.appliedBy === currentUserUid ? "you" : "a teammate";
  const when = monthDay(group.appliedAt, readerTimeZone);
  const files = group.batches.filter((batch) => !batch.fromHeldLead).length;
  return [changes, ...(files ? [count(files, "batch", "batches")] : []), `applied by ${who} on ${when}`].join(" · ");
}

const skipReasons: Record<string, string> = {
  identity_unresolved: `no ${brand.name} host matches it yet`,
  identity_ambiguous: `it could be a host already in ${brand.name}, so a person must choose`,
  repeated_source_row: "the same row appears twice",
  source_row_imported: "already imported",
  source_content_conflict: "already imported under this name from a different file, so give this import a new name",
  canonical_organizer_missing: `no ${brand.name} host has this ID`,
  account_contract_invalid: "this host's Sales record can't take an import",
  private_account_archived: "this host is archived in Sales",
  new_organizer_needs_city: "a new host needs a city we know",
  new_organizer_needs_identity: "a new host needs an Instagram, site, email or phone",
  listing_suppressed: "this host is on the do-not-list, so it can't be added",
  suppression_check_unavailable: "the do-not-list check is unavailable, so no new host was added",
  organizer_id_in_use: "this row's new host ID is already taken",
};

export function salesImportRowProblem(reason: string): string {
  return skipReasons[reason] ?? reason.replaceAll("_", " ");
}

// Skipped rows the "Leads to check" list keeps.
const heldReasons = new Set(["new_organizer_needs_identity", "new_organizer_needs_city", "identity_unresolved", "identity_ambiguous"]);

type ImportOutcome = Pick<SalesImportPreview["rows"][number], "sourceRowId" | "disposition" | "reason">;
const isSkipped = (row: ImportOutcome) => row.disposition !== "created" && row.disposition !== "matched";

export function salesHeldRowCount(rows: readonly ImportOutcome[]): number {
  return rows.filter((row) => isSkipped(row) && heldReasons.has(row.reason)).length;
}

export interface SalesImportSkipGroup {
  reason: string;
  count: number;
  /** A few of the names, "Harbor, Lantern and 3 more". */
  names: string;
}

/** Skipped rows gathered by reason, most common first. */
export function salesImportSkipGroups(rows: readonly ImportOutcome[], nameOf: (sourceRowId: string) => string | undefined):
SalesImportSkipGroup[] {
  const groups = new Map<string, string[]>();
  for (const row of rows.filter(isSkipped)) {
    groups.set(row.reason, [...groups.get(row.reason) ?? [], nameOf(row.sourceRowId) ?? row.sourceRowId.replace(/^row-/u, "Row ")]);
  }
  return [...groups].sort((left, right) => right[1].length - left[1].length).map(([reason, names]) => ({reason,
    count: names.length, names: names.length > 4 ? `${names.slice(0, 3).join(", ")} and ${names.length - 3} more` : names.join(", ")}));
}

const correctionBlockers: Record<string, string> = {
  import_proof_missing: "The import's record of this host is missing or incomplete",
  private_account_missing: "This host has no private Sales record",
  account_already_archived: "This host's Sales record is already archived",
  cohort_changed_since_import: "This host's cohorts changed after the import",
  import_cohort_membership_missing: "This host is no longer in the cohorts the import added",
  lineage_query_overflow: "This host has too many import rows to check",
  sibling_import_membership: "Another import also touched this host",
  dependent_business_work: "Later Sales work depends on this host's record",
  no_owned_cohort_change: "The import added no cohorts to remove",
};

export function salesCorrectionBlocker(code: string): string {
  return correctionBlockers[code] ?? code.replaceAll("_", " ");
}
