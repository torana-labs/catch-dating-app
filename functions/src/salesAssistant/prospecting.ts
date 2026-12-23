import Ajv from "ajv";
import addFormats from "ajv-formats";
import {createHash} from "node:crypto";
import {normalizeInstagram, normalizeWebsite} from
  "../admin/sales/contactEndpoints";
import {salesError} from "../admin/sales/errors";
import {listHeldLeads, previewHeldLead} from "../admin/sales/importHeldLeads";
import {publicFactsFromCells, publicText} from "../admin/sales/importedFacts";
import {heldRowRef, isOpenHeldRow} from "../admin/sales/importHeldRows";
import type {ImportIdentityHints} from "../admin/sales/importIdentity";
import {previewSalesImport, type ImportDeps, type ImportPacket,
  type RowDecision} from "../admin/sales/imports";
import {filterSalesPrivacyRows} from "../admin/sales/privacyBoundary";
import {assertValid} from "../admin/sales/schemas";
import {executeSalesAction, type SalesServiceDeps} from
  "../admin/sales/service";
import type {SalesPrincipal} from "../admin/sales/types";
import {employeeRoles, scopedRequestId} from "./drafting";
import {GatewayError} from "./failures";
import type {AssistantAuthorization, AssistantPrincipal} from "./gateway";
import {PROSPECTING_SCHEMAS} from "./prospectingSchemas";

/*
 * Finding new hosts through the assistant door. An organizer the assistant
 * found goes through the import a CSV row goes through: the same identity
 * matching, the same do-not-list check, the same private host with no public
 * page, and the same record that lets a person undo it. A lead that could be
 * several hosts waits for a person: the assistant can't choose, because
 * choosing would merge two identities.
 *
 * The import takes employee principals only. Here it runs as the employee
 * the delegation acts for, without Owner authority, and its authorize
 * hook re-runs the delegation check inside the transaction. Request IDs are
 * namespaced by client, as in drafting.ts.
 */

const MAPPING_VERSION = "assistant-v1";
const ajv = addFormats(new Ajv({allErrors: true, strict: true}));
const validators = Object.fromEntries(Object.entries(PROSPECTING_SCHEMAS)
  .map(([action, schema]) => [action, ajv.compile(schema)]));

interface HostDetails {
  name?: string;
  city?: string;
  instagram?: string;
  website?: string;
}
interface AddHostInput extends HostDetails {
  requestId: string;
  name: string;
  city: string;
  sourceUrl?: string;
  summary?: string;
}
interface CompleteLeadInput extends HostDetails {
  requestId: string;
  importId: string;
  rowId: string;
}

interface Session {
  db: FirebaseFirestore.Firestore;
  employee: SalesPrincipal;
  service: SalesServiceDeps;
  imports: Partial<ImportDeps>;
  sourceId: string;
}

const sha = (value: string) =>
  createHash("sha256").update(value).digest("hex");

/** Runs one prospecting action for a delegated client. */
export async function executeProspecting(db: FirebaseFirestore.Firestore,
  principal: AssistantPrincipal, action: string,
  payload: Record<string, unknown>, now: () => Date,
  authorization: AssistantAuthorization, imports: Partial<ImportDeps> = {}):
  Promise<Record<string, unknown>> {
  if (!principal.allHosts) {
    throw new GatewayError(403,
      "This needs access to every Sales host.", "wider_access_required",
      "The Owner can allow it in Admin, at Settings → Assistants.");
  }
  assertValid(validators[action], payload);
  await authorization.authorizeRead(db, principal, action, null);
  const session: Session = {db, imports,
    sourceId: `assistant:${principal.clientId}`.slice(0, 96),
    employee: {uid: principal.uid, delegationId: principal.delegationId,
      roles: employeeRoles(principal)},
    service: {firestore: () => db, now, importDeps: imports,
      authorizeInTransaction: (tx) => authorization.authorizeInTransaction(
        tx, db, principal, action, null)}};
  switch (action) {
  case "hosts.add":
    return addHost(session, {...payload as unknown as AddHostInput,
      requestId: scopedRequestId(principal, payload.requestId)});
  case "leads.list":
    return listLeads(session, payload);
  case "leads.complete":
    return completeLead(session, {...payload as unknown as CompleteLeadInput,
      requestId: scopedRequestId(principal, payload.requestId)});
  default:
    throw new GatewayError(404, "Unknown action.");
  }
}

/** The identity the import matches on: public details only. */
function identityHints(input: HostDetails): ImportIdentityHints {
  const refuse = (what: string, remedy: string) => salesError(
    "invalid-argument", "endpoint_not_recognized",
    `That isn't ${what} we can use.`, remedy);
  const instagram = input.instagram ? normalizeInstagram(input.instagram) :
    null;
  if (input.instagram && !instagram) {
    throw refuse("an Instagram handle", "Send the handle, or a link to the " +
      "organizer's profile.");
  }
  const website = input.website ? normalizeWebsite(input.website) : null;
  if (input.website && !website) {
    throw refuse("a website", "Send the full address of the organizer's own " +
      "site. An Instagram profile goes in instagram.");
  }
  return {...(input.city ? {city: input.city.trim()} : {}),
    ...(instagram ? {instagram} : {}), ...(website ? {website} : {})};
}

/** Why a host can't be added, in the assistant's terms. */
function refusal(decision: RowDecision): Error {
  switch (decision.reason) {
  case "new_organizer_needs_identity":
  case "identity_unresolved":
    return salesError("invalid-argument", "needs_public_identity",
      "A name alone can't identify a host.",
      "Add the organizer's Instagram handle or website.");
  case "new_organizer_needs_city":
    return salesError("invalid-argument", "needs_city",
      "We don't run in that city, or it isn't spelled as we know it.",
      "Send the city's usual English name.");
  case "identity_ambiguous":
    return salesError("failed-precondition", "needs_person",
      "This could be more than one host, so a person decides which.",
      "Leave it on the list. An employee settles it in Sales.");
  case "listing_suppressed":
    return salesError("failed-precondition", "do_not_contact",
      "This organizer is on the do-not-contact list.",
      "Don't add or contact them.");
  case "suppression_check_unavailable":
    return salesError("unavailable", "do_not_contact_check_unavailable",
      "The do-not-contact list couldn't be checked.",
      "Try again in a few minutes, with the same requestId.");
  case "private_account_archived":
    return salesError("failed-precondition", "host_archived",
      "This host is archived.", "An employee can reopen it in Sales.");
  default:
    return salesError("failed-precondition", "not_added",
      "This host can't be added with these details.",
      "Check the details, or ask an employee to add it.");
  }
}

/**
 * Applies a one-row import. A repeated request finds the batch it made and
 * sends the same material again, so the service answers from its receipt, or
 * refuses the ID if the details differ.
 */
async function applyOnce(session: Session, requestId: string,
  material: (previewHash: string) => Record<string, unknown>,
  preview: () => Promise<{previewHash: string}>):
  Promise<{importId: string; decision: RowDecision}> {
  const {db, employee, service} = session;
  const importId = `import-${
    sha(`${employee.uid}\u0000${requestId}`).slice(0, 24)}`;
  const done = (await db.collection("salesImportJobs").doc(importId).get())
    .data();
  const previewHash = done ? String(done.previewHash) :
    (await preview()).previewHash;
  const result = await executeSalesAction(employee, "imports.apply",
    {requestId, ...material(previewHash)}, service);
  return {importId, decision: (result.rows as RowDecision[])[0]};
}

async function previewed(run: Promise<Record<string, unknown>>):
  Promise<{previewHash: string; decision: RowDecision}> {
  const preview = await run;
  return {previewHash: String(preview.previewHash),
    decision: (preview.rows as RowDecision[])[0]};
}

const added = (decision: RowDecision, name: string) => ({
  status: decision.reason === "new_organizer" ? "created" : "matched",
  organizerId: decision.organizerId, name,
  next: "Read the host with hosts.get. Its holds say what it still needs."});

async function addHost(session: Session, input: AddHostInput):
  Promise<Record<string, unknown>> {
  const {db, employee, imports, sourceId} = session;
  const name = input.name.trim();
  const identity = identityHints(input);
  const cells = [["Name", name], ["City", identity.city],
    ["Instagram", identity.instagram], ["Website", identity.website],
    ["Found at", input.sourceUrl]].flatMap(([column, value]) =>
    column && value ? [{column, value}] : []);
  const summary = input.summary?.trim() || null;
  const contentHash = sha(JSON.stringify({cells, summary}));
  const packet: ImportPacket = {sourceId, contentHash,
    mappingVersion: MAPPING_VERSION, createMissing: true, rows: [{
      sourceRowId: `add:${sha(`${sourceId}\u0000${input.requestId}`)
        .slice(0, 24)}`,
      organizerId: null, name, researchStatus: "needs_research", summary,
      originalCells: cells, cohortIds: [], identity}]};
  let existing: string | null = null;
  const applied = await applyOnce(session, input.requestId,
    (previewHash) => ({...packet, previewHash}), async () => {
      const preview = await previewed(
        previewSalesImport(db, employee, packet, imports));
      const {decision} = preview;
      if (decision.reason === "existing_private_account") {
        existing = decision.organizerId;
        throw new AlreadyThere();
      }
      if (decision.disposition !== "created" &&
          decision.reason !== "identity_ambiguous") throw refusal(decision);
      return preview;
    }).catch((error: unknown) => {
    if (error instanceof AlreadyThere) return null;
    throw error;
  });
  if (!applied) {
    // Sales has this host. Nothing is written, so a repeat says the same.
    const [open] = await filterSalesPrivacyRows(db, [{organizerId: existing}]);
    if (!open) {
      throw salesError("failed-precondition", "privacy_restricted",
        "This organizer asked us not to use their data.",
        "Don't add or contact them.");
    }
    const account = (await db.collection("organizerSalesAccounts")
      .doc(String(existing)).get()).data();
    return {status: "exists", organizerId: existing,
      name: String(account?.name ?? name),
      next: "Work on this host; it was already in Sales."};
  }
  if (applied.decision.disposition === "created") {
    return added(applied.decision, name);
  }
  return {status: "needs_person", importId: applied.importId, rowId: "000",
    candidates: await namedHosts(db, applied.decision.candidateIds ?? []),
    next: "It may be one of these hosts. An employee settles which in Sales; " +
      "until then it can't be messaged."};
}

class AlreadyThere extends Error {}

async function namedHosts(db: FirebaseFirestore.Firestore, ids: string[]):
  Promise<Array<{organizerId: string; name: string}>> {
  const rows = await Promise.all(ids.map(async (organizerId) => ({organizerId,
    name: String((await db.collection("organizers").doc(organizerId).get())
      .data()?.name ?? organizerId)})));
  return filterSalesPrivacyRows(db, rows);
}

/** Why a lead waits, and whether the assistant can finish it. */
const LEAD_REMEDIES: Record<string, string> = {
  new_organizer_needs_identity: "Find the organizer's Instagram handle or " +
    "website, then call leads.complete.",
  identity_unresolved: "Find the organizer's Instagram handle or website, " +
    "then call leads.complete.",
  new_organizer_needs_city: "Find the city they run in, then call " +
    "leads.complete.",
  identity_ambiguous: "It could be more than one host. An employee decides.",
};

/**
 * Held leads with the public details found in their cells. The other cells may
 * hold a person's address, so only their column names are given.
 */
async function listLeads(session: Session, input: Record<string, unknown>):
  Promise<Record<string, unknown>> {
  const page = await listHeldLeads(session.db, session.employee, input);
  const rows = page.rows as Array<{importId: string; rowId: string;
    reason: string; name: string | null; city: string | null;
    importedAt: string; summary: string | null;
    cells: Array<{column: string; value: string}>}>;
  return {nextCursor: page.nextCursor, rows: rows.map((lead) => {
    const found = publicFactsFromCells(lead.cells);
    return {
      importId: lead.importId, rowId: lead.rowId,
      name: lead.name ?? found.name, city: lead.city ?? found.city,
      instagramHandle: found.instagramHandle, website: found.website,
      summary: publicText(lead.summary),
      reason: lead.reason, importedAt: lead.importedAt,
      filledColumns: lead.cells.map((cell) => cell.column),
      canComplete: lead.reason !== "identity_ambiguous",
      remedy: LEAD_REMEDIES[lead.reason] ??
        LEAD_REMEDIES.identity_unresolved};
  })};
}

async function completeLead(session: Session, input: CompleteLeadInput):
  Promise<Record<string, unknown>> {
  const {db, employee, imports} = session;
  const row = (await heldRowRef(db, input.importId, input.rowId).get()).data();
  if (!row) {
    throw salesError("not-found", "lead_not_found", "Import row not found.",
      "Read the open leads again with leads.list.");
  }
  if (isOpenHeldRow(row) && row.reason === "identity_ambiguous") {
    throw refusal({reason: row.reason} as RowDecision);
  }
  const name = input.name?.trim() ?? row.name ??
    publicFactsFromCells(row.originalCells).name;
  if (!name) {
    throw salesError("invalid-argument", "needs_name",
      "This lead was imported without a name.", "Send its name too.");
  }
  const held = {importId: input.importId, rowId: input.rowId, name,
    identity: identityHints({...input, city: input.city ?? row.city})};
  const {decision} = await applyOnce(session, input.requestId,
    (previewHash) => ({previewHash, sourceId: row.sourceId, held}),
    async () => {
      const preview = await previewed(
        previewHeldLead(db, employee, held, imports));
      if (!["created", "matched"].includes(preview.decision.disposition)) {
        throw refusal(preview.decision);
      }
      return preview;
    });
  return added(decision, name);
}
