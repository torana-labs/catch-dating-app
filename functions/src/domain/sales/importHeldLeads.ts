/* eslint-disable max-len */
import {HttpsError} from "firebase-functions/v2/https";
import {
  applySalesImport, assertEmployee, importRowKey, previewSalesImport,
  type ImportDeps, type ImportPacket,
} from "./imports";
import type {ImportIdentityHints} from "./importIdentity";
import {
  HELD_MAPPING_VERSION, heldRowRef, isOpenHeldRow, openHeldRowsOf, recentOpenHeldRows, type HeldRowData,
} from "./importHeldRows";
import {filterSalesPrivacyRows} from "./privacyBoundary";
import type {SalesPrincipal} from "./types";
import {readRecord} from
  "../../platform/records/checkedReads";
import {validateSalesImportJobRowDocument} from
  "../../platform/generated/validators/salesImportJobRowDocument";

// The "Leads to check" list: held import rows (importHeldRows.ts) a
// person completes. Completing one builds a one-row import from the stored
// row plus what the person added, and runs it through the ordinary import
// preview and apply, so matching, the do-not-list, private-host creation,
// lineage, audit and corrections are the import's own.

/** A held row, and what a person adds to it. */
export interface HeldLeadInput {
  importId: string;
  rowId: string;
  name: string;
  /** Set when the person picked one of the hosts the lead could be. */
  organizerId?: string | null;
  identity?: ImportIdentityHints | null;
}
export interface HeldLeadApply {
  requestId: string;
  previewHash: string;
  sourceId: string;
  held: HeldLeadInput;
}
export interface HeldLeadDismiss {
  requestId: string;
  sourceId: string;
  dismiss: {importId: string; rowId: string; reason: string};
}

const HELD_PAGE = 25;
/** Rows the Admin sheet takes from one file. */
const FILE_ROWS = 500;
/** Batches read for one page, so a long run of settled ones stays bounded. */
const HELD_PAGE_JOBS = 100;

/** Open held leads, newest import first. The cursor is a batch, so a batch is never split. */
export async function listHeldLeads(db: FirebaseFirestore.Firestore, principal: SalesPrincipal,
  input: {limit?: number; cursor?: string}): Promise<Record<string, unknown>> {
  assertEmployee(principal);
  const jobs = db.collection("salesImportJobs");
  let query = jobs.orderBy("createdAt", "desc");
  if (input.cursor) {
    const cursor = await jobs.doc(input.cursor).get();
    if (!cursor.exists) throw new HttpsError("invalid-argument", "This page of leads is out of date.");
    query = query.startAfter(cursor);
  }
  const page = await query.limit(HELD_PAGE_JOBS + 1).get();
  const scanned = page.docs.slice(0, HELD_PAGE_JOBS);
  const importedRows = new Map<string, Promise<Set<string>>>();
  const importedFrom = (contentHash: string) => {
    let rows = importedRows.get(contentHash);
    if (!rows) importedRows.set(contentHash, rows = importedRowsOfFile(db, contentHash));
    return rows;
  };
  const seen = new Set<string>();
  const leads: Array<Record<string, unknown>> = [];
  let next = 0;
  while (next < scanned.length && leads.length < (input.limit ?? HELD_PAGE)) {
    const job = scanned[next];
    next += 1;
    for (const {importId, rowId, data} of await openHeldRowsOf(job)) {
      // The same row of the same file, skipped once and added by a later run
      // of that file, or skipped by both runs.
      const row = `${data.sourceContentHash}\u0000${data.sourceRowId}`;
      if (seen.has(row) || (await importedFrom(data.sourceContentHash)).has(data.sourceRowId)) continue;
      seen.add(row);
      leads.push({importId, rowId, sourceId: data.sourceId, sourceRowId: data.sourceRowId, reason: data.reason,
        name: data.name ?? null, city: data.city ?? null, summary: data.originalSummary ?? null,
        cells: (data.originalCells ?? []).filter((cell) => cell.value.trim()), importedAt: data.importedAt});
    }
  }
  const more = next < scanned.length || page.docs.length > scanned.length;
  return {rows: leads, nextCursor: more ? scanned[next - 1]?.id ?? null : null};
}

async function importedRowsOfFile(db: FirebaseFirestore.Firestore, contentHash: string): Promise<Set<string>> {
  const rows = await db.collection("salesImportRows").where("sourceContentHash", "==", contentHash)
    .select("sourceRowId").limit(FILE_ROWS).get();
  return new Set(rows.docs.map((row) => String(row.data().sourceRowId)));
}

async function openHeldRow(db: FirebaseFirestore.Firestore, importId: string, rowId: string,
  read: (ref: FirebaseFirestore.DocumentReference) => Promise<FirebaseFirestore.DocumentSnapshot>): Promise<HeldRowData> {
  const snap = await read(heldRowRef(db, importId, rowId));
  if (!snap.exists) throw new HttpsError("not-found", "Import row not found.");
  const data = readRecord(snap,
      validateSalesImportJobRowDocument);
  if (!isOpenHeldRow(data)) {
    throw new HttpsError("failed-precondition", "This lead no longer needs contact details. Refresh the list.");
  }
  return data;
}

/** The stored row as a one-row import, with the details a person added. */
async function heldPacket(db: FirebaseFirestore.Firestore, input: HeldLeadInput): Promise<ImportPacket> {
  const row = await openHeldRow(db, input.importId, input.rowId, (ref) => ref.get());
  // The row keeps its own ID, so importing its file again finds it imported.
  // Another file may have used that ID under the same import name.
  const taken = await db.collection("salesImportRows").doc(importRowKey(row.sourceId, row.sourceRowId)).get();
  return {sourceId: row.sourceId, contentHash: row.sourceContentHash, mappingVersion: HELD_MAPPING_VERSION,
    createMissing: true, rows: [{
      sourceRowId: taken.exists ? `held:${input.importId}:${input.rowId}` : row.sourceRowId,
      organizerId: input.organizerId ?? null, name: input.name, researchStatus: row.originalResearchStatus,
      summary: row.originalSummary ?? null, originalScore: row.originalScore ?? null,
      ...(row.originalCells ? {originalCells: row.originalCells} : {}), cohortIds: row.cohortIds ?? [],
      ...(input.identity ? {identity: input.identity} : {}),
    }]};
}

/** What adding these details would do. Changes nothing. */
export async function previewHeldLead(db: FirebaseFirestore.Firestore, principal: SalesPrincipal,
  held: HeldLeadInput, deps: Partial<ImportDeps> = {}): Promise<Record<string, unknown>> {
  assertEmployee(principal);
  const preview = await previewSalesImport(db, principal, await heldPacket(db, held), deps);
  const [row] = preview.rows as Array<{candidateIds?: string[]}>;
  const candidates = await Promise.all((row.candidateIds ?? []).map(async (organizerId) => {
    const organizer = (await db.collection("organizers").doc(organizerId).get()).data();
    return {organizerId, name: String(organizer?.name ?? organizerId),
      city: typeof organizer?.cityName === "string" ? organizer.cityName : null};
  }));
  return {...preview, candidates: await filterSalesPrivacyRows(db, candidates)};
}

/** Adds or matches the lead exactly as previewed, and closes its held row. */
export async function applyHeldLead(tx: FirebaseFirestore.Transaction, db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal, input: HeldLeadApply, now: string,
  deps: Partial<ImportDeps> = {}): Promise<Record<string, unknown>> {
  assertEmployee(principal);
  const row = await openHeldRow(db, input.held.importId, input.held.rowId, (ref) => tx.get(ref));
  assertSource(row, input.sourceId);
  const packet = await heldPacket(db, input.held);
  return applySalesImport(tx, db, principal, {...packet, requestId: input.requestId,
    previewHash: input.previewHash}, now, deps, {importId: input.held.importId, rowId: input.held.rowId});
}

/** Closes a held lead without adding it. The import's record of the row stays. */
export async function dismissHeldLead(tx: FirebaseFirestore.Transaction, db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal, input: HeldLeadDismiss, now: string): Promise<Record<string, unknown>> {
  assertEmployee(principal);
  const {importId, rowId, reason} = input.dismiss;
  const row = await openHeldRow(db, importId, rowId, (ref) => tx.get(ref));
  assertSource(row, input.sourceId);
  // An earlier run of the same file may hold the same row.
  const copies = (await recentOpenHeldRows(db)).filter((held) =>
    held.data.sourceContentHash === row.sourceContentHash && held.data.sourceRowId === row.sourceRowId &&
    !(held.importId === importId && held.rowId === rowId));
  const open = (await Promise.all(copies.map((held) => tx.get(held.ref)))).filter((snap) => isOpenHeldRow(snap.data()));
  for (const ref of [heldRowRef(db, importId, rowId), ...open.map((snap) => snap.ref)]) {
    tx.update(ref, {heldResolution: {status: "dismissed", importId: null, organizerId: null, reason,
      at: now, by: principal.uid}});
  }
  return {importId, rowId, status: "dismissed"};
}

function assertSource(row: HeldRowData, sourceId: string): void {
  if (row.sourceId !== sourceId) throw new HttpsError("invalid-argument", "This lead belongs to another import.");
}
