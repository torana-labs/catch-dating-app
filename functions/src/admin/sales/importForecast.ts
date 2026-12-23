/* eslint-disable max-len */
import {plainReader} from "../../listingSuppressions/registry";
import {
  assertEmployee, countDecisions, evaluatePacket, type ImportDeps, type ImportRow, type RowDecision,
} from "./imports";
import {
  firestoreIdentityLookup, importContactRoutes, type ForecastIdentityLookup, type ImportIdentityHints,
} from "./importIdentity";
import {IMPORT_BATCH_SIZE} from "./importHeldRows";
import {buildImportedOrganizer, checkPlanSuppression} from "./importOrganizers";
import {assertSalesMaterialPrivacyOpen} from "./privacyBoundary";
import type {SalesPrincipal} from "./types";

// A batch preview evaluates one batch against Sales as it is now, so it can't
// see that a later row describes a host an earlier batch will add. The
// forecast evaluates the whole file, batch by batch, with the same evaluation
// a batch gets, and lets each batch see what the ones before it would have
// written. Nothing is written, and a forecast can't be applied.

export interface ForecastInput {
  scope: "file";
  sourceId: string;
  contentHash: string;
  createMissing?: boolean;
  rows: Array<{sourceRowId: string; organizerId: string | null; name: string;
    identity?: ImportIdentityHints | null}>;
}
export interface ForecastDeps {
  lookup: ForecastIdentityLookup;
  suppression: ImportDeps["suppression"];
}

export async function forecastSalesImport(db: FirebaseFirestore.Firestore, principal: SalesPrincipal,
  input: ForecastInput, deps: Partial<ForecastDeps> = {}): Promise<Record<string, unknown>> {
  assertEmployee(principal);
  const lookup = deps.lookup ?? firestoreIdentityLookup(db);
  const suppression = deps.suppression ?? checkPlanSuppression;
  const actor = {actorUid: principal.uid, timestamp: null as never, now: new Date(0)};
  // Documents earlier batches would have written, as evaluation reads them.
  const written = new Map<string, Record<string, unknown>>();
  const read = async (ref: FirebaseFirestore.DocumentReference) => {
    const data = written.get(ref.path);
    return data ? {ref, id: ref.id, exists: true, data: () => data} as unknown as
      FirebaseFirestore.DocumentSnapshot : ref.get();
  };
  const decisions: RowDecision[] = [];
  for (let start = 0; start < input.rows.length; start += IMPORT_BATCH_SIZE) {
    const rows: ImportRow[] = input.rows.slice(start, start + IMPORT_BATCH_SIZE)
      .map((row) => ({...row, researchStatus: "needs_research"}));
    const batch = await evaluatePacket(db, {sourceId: input.sourceId, contentHash: input.contentHash,
      mappingVersion: "forecast", rows, createMissing: input.createMissing === true}, read,
    {lookup, suppression}, plainReader);
    decisions.push(...batch.decisions);
    const accepted = batch.decisions.flatMap((decision, index) => decision.organizerId &&
      ["created", "matched"].includes(decision.disposition) ?
      [{organizerId: decision.organizerId, routes: importContactRoutes(rows[index].identity)}] : []);
    await assertSalesMaterialPrivacyOpen(db, accepted);
    const organizers = [...batch.newOrganizers].map(([organizerId, plan]) =>
      ({organizerId, document: buildImportedOrganizer(plan, actor) as unknown as Record<string, unknown>}));
    for (const {organizerId, document} of organizers) written.set(`organizers/${organizerId}`, document);
    for (const {organizerId, disposition} of batch.decisions) {
      if (organizerId && disposition === "created") {
        written.set(`organizerSalesAccounts/${organizerId}`, {classification: "sales_private", revision: 1});
      }
    }
    lookup.addPlanned({organizers, contacts: accepted.filter(({routes}) => routes.length)});
  }
  // Organizer IDs stay out: a forecast is counts and reasons.
  return {scope: "whole_file", effectsApplied: false, counts: countDecisions(decisions),
    packetRowCount: input.rows.length,
    rows: decisions.map(({sourceRowId, disposition, reason}) => ({sourceRowId, disposition, reason}))};
}
