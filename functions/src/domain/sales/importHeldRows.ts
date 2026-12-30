import {marketForIdOrAlias} from "../../platform/locations/marketConfig";
import {readRecords} from
  "../../platform/records/checkedReads";
import {validateSalesImportJobRowDocument} from
  "../../platform/generated/validators/salesImportJobRowDocument";

// An import row Sales could not tie to a host stays in its batch's lineage
// (salesImportJobs/{importId}/rows/{rowId}) and nothing else is created for
// it: no organizer, no Sales account, so outreach, qualification and the fit
// queue can't see it. That lineage row is the holding state. It is open until
// `heldResolution` says how it ended:
//   resolved    a person added contact details, or a later import row for the
//               same lead was added or matched;
//   superseded  a later import held the same lead again;
//   dismissed   a person closed it, with a reason.
// The row's own result never changes.

/** Why a row waits for a person: it names no host Sales can identify. */
export const HELD_REASONS: ReadonlySet<string> = new Set([
  "new_organizer_needs_identity", "new_organizer_needs_city",
  "identity_unresolved", "identity_ambiguous",
]);

/** The mapping version of a one-row import made from a held lead. */
export const HELD_MAPPING_VERSION = "held-v1";

/** Rows per batch; the Admin sheet and the import schema use the same size. */
export const IMPORT_BATCH_SIZE = 25;

/** The most recent batches read for held leads when an import is applied. */
const HELD_JOB_SCAN = 200;

export interface HeldResolution {
  status: "resolved" | "superseded" | "dismissed";
  /** The import that settled it; null when a person dismissed it. */
  importId: string | null;
  organizerId: string | null;
  reason: string | null;
  at: string;
  by: string;
}

export interface HeldRowData {
  importId: string;
  sourceId: string;
  sourceRowId: string;
  sourceContentHash: string;
  disposition: string;
  reason: string;
  /** Absent on rows imported before the name was kept beside the cells. */
  name?: string;
  city?: string | null;
  originalCells?: Array<{column: string; value: string}> | null;
  originalSummary?: string | null;
  originalResearchStatus: string;
  originalScore?: Record<string, string | number | boolean | null> | null;
  cohortIds?: string[];
  importedAt: string;
  heldResolution?: HeldResolution;
}

export interface HeldRow {
  ref: FirebaseFirestore.DocumentReference;
  importId: string;
  rowId: string;
  data: HeldRowData;
}

export function isOpenHeldRow(data: Partial<HeldRowData> | undefined): data is HeldRowData {
  return data?.disposition === "unresolved" && HELD_REASONS.has(data.reason ?? "") && !data.heldResolution;
}

export function heldRowRef(db: FirebaseFirestore.Firestore, importId: string, rowId: string) {
  return db.collection("salesImportJobs").doc(importId).collection("rows").doc(rowId);
}

/** One batch's open held rows. A single-field query, so it needs no index. */
export async function openHeldRowsOf(job: FirebaseFirestore.DocumentSnapshot): Promise<HeldRow[]> {
  if (!(Number(job.data()?.counts?.unresolved) > 0)) return [];
  const rows = await job.ref.collection("rows").where("disposition", "==", "unresolved")
    .limit(IMPORT_BATCH_SIZE).get();
  return readRecords(rows.docs.filter((row) => isOpenHeldRow(row.data())),
    validateSalesImportJobRowDocument)
    .map(({snap, data}) => ({ref: snap.ref, importId: job.id, rowId: snap.id, data}));
}

/** The open held rows of recent batches. */
export async function recentOpenHeldRows(db: FirebaseFirestore.Firestore): Promise<HeldRow[]> {
  const jobs = await db.collection("salesImportJobs").orderBy("createdAt", "desc").limit(HELD_JOB_SCAN).get();
  return (await Promise.all(jobs.docs.map(openHeldRowsOf))).flat();
}

/** What an import row says about a lead, for comparing it with a held one. */
export interface LeadRow {
  sourceId: string;
  contentHash: string;
  sourceRowId: string;
  name: string;
  city: string | null;
}

const plainName = (value: string) => value.normalize("NFKC").toLowerCase().replace(/\s+/gu, " ").trim();
const marketOf = (value: string | null | undefined) =>
  value && value.length <= 160 ? marketForIdOrAlias(value.trim())?.marketId ?? null : null;

/**
 * True when an import row and an open held row are the same lead: the same row
 * of the same file, or the same name with nothing against it. A name shared by
 * two cities is two leads, and across two imports the city must be known and
 * equal. This only closes a held row; it never matches a host.
 */
export function describesHeldLead(held: HeldRowData, row: LeadRow): boolean {
  const sameRow = held.sourceRowId === row.sourceRowId;
  if (sameRow && held.sourceContentHash === row.contentHash) return true;
  const cells = (held.originalCells ?? []).map((cell) => cell.value);
  const names = held.name ? [held.name] : cells;
  if (!names.some((name) => plainName(name) === plainName(row.name))) return false;
  if (sameRow && held.sourceId === row.sourceId) return true;
  const rowMarket = marketOf(row.city);
  const heldMarkets = (held.city ? [held.city] : cells).map(marketOf).filter((market) => market !== null);
  if (rowMarket && heldMarkets.length) return heldMarkets.includes(rowMarket);
  return held.sourceId === row.sourceId;
}
