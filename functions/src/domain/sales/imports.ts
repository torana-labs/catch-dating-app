import {createHash} from "node:crypto";
import {FieldValue, Timestamp} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import {buildOrganizerAdminSearchProjection} from
  "../organizers/organizerAdminSearch";
import {stageGrowthFactsCreate} from "../payments/growth/organizerGrowthFacts";
import {plainReader, type SuppressionReader} from
  "../../platform/listingSuppressions/registry";
import type {OrganizerDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {stagePrivateOrganizerCreate} from
  "../organizers/privateOrganizerCreate";
import {newSalesAccount} from "./account";
import {invalidateFitQueueInTransaction} from "./salesFitQueue/service";
import {
  firestoreIdentityLookup, importContactRoutes, needsIdentityLookup,
  resolveImportIdentity,
  type IdentityLookup, type IdentityMethod, type ImportIdentityHints,
} from "./importIdentity";
import {
  buildImportedOrganizer, checkPlanSuppression, planNewOrganizers,
  type NewOrganizerPlan, type SuppressionChecker,
} from "./importOrganizers";
import {
  describesHeldLead, HELD_MAPPING_VERSION, HELD_REASONS, heldRowRef,
  isOpenHeldRow, recentOpenHeldRows, type HeldResolution,
} from "./importHeldRows";
import type {SalesPrincipal} from "./types";

export interface ImportRow {
  sourceRowId: string;
  organizerId: string | null;
  name: string;
  researchStatus: string;
  summary?: string | null;
  originalScore?: Record<string, string | number | boolean | null> | null;
  originalCells?: Array<{column: string; value: string}>;
  cohortIds?: string[];
  /** Identity cells (Instagram, site, email, phone, city, contact text). */
  identity?: ImportIdentityHints | null;
}
export interface ImportPacket {
  sourceId: string;
  contentHash: string;
  mappingVersion: string;
  rows: ImportRow[];
  /**
   * Create a private organizer, with no public page, for each row that
   * matches none (see importOrganizers.ts). Off unless the batch asks.
   */
  createMissing?: boolean;
}
/** Injected reads: the identity lookup and the do-not-list check. */
export interface ImportDeps {
  lookup: IdentityLookup;
  suppression: SuppressionChecker;
}
export interface ImportApply extends ImportPacket {
  requestId: string;
  previewHash: string;
}
export interface RowDecision {
  sourceRowId: string;
  organizerId: string | null;
  disposition: "created" | "matched" | "duplicate" | "unresolved" | "rejected";
  reason: string;
  accountRevision: number | null;
  /** How a row with no organizer id found one; absent when the row named it. */
  identityMethod?: Exclude<IdentityMethod, "row">;
  /** Organizers to compare an ambiguous row with. */
  candidateIds?: string[];
}

/** Immutable proof for a future, bounded compensating Sales action. */
export interface ImportAccountEffect {
  organizerId: string;
  sourceRowIds: string[];
  created: boolean;
  revisionBefore: number | null;
  revisionAfter: number;
  cohortIdsBefore: string[];
  cohortIdsAfter: string[];
  cohortIdsAdded: string[];
  cohortMutationIdBefore: string | null;
  cohortMutationIdAfter: string;
  createdAccountHash: string | null;
  /** True when the import created the organizer as well as its account. */
  organizerCreated?: boolean;
}

function sha(value: string): string {
  return createHash("sha256").update(value).digest("hex");
}

export function canonical(value: unknown): string {
  if (Array.isArray(value)) return `[${value.map(canonical).join(",")}]`;
  if (value && typeof value === "object") {
    return `{${Object.entries(value)
      .sort(([a], [b]) => a.localeCompare(b))
      .map(([key, child]) => `${JSON.stringify(key)}:${canonical(child)}`)
      .join(",")}}`;
  }
  return JSON.stringify(value);
}

export function importAccountHash(value: unknown): string {
  return sha(canonical(value));
}

/** The one record a source row can have in salesImportRows. */
export function importRowKey(sourceId: string, sourceRowId: string): string {
  return sha(`${sourceId}\u0000${sourceRowId}`);
}

export function assertEmployee(principal: SalesPrincipal): void {
  if (principal.clientId) {
    throw new HttpsError(
      "permission-denied",
      "Reviewed imports require an employee session.",
    );
  }
}

function assertPacketSize(packet: ImportPacket): void {
  if (Buffer.byteLength(JSON.stringify(packet), "utf8") > 500_000) {
    throw new HttpsError("invalid-argument",
      "Import batch exceeds 500 KB. Use smaller source rows.");
  }
}

type ReadDocument = (
  ref: FirebaseFirestore.DocumentReference,
) => Promise<FirebaseFirestore.DocumentSnapshot>;

/** Reads each document once, so rows can be read together, then decided. */
function readOnce(read: ReadDocument): ReadDocument {
  const snapshots = new Map<string,
    Promise<FirebaseFirestore.DocumentSnapshot>>();
  return (ref) => {
    let snapshot = snapshots.get(ref.path);
    if (!snapshot) snapshots.set(ref.path, snapshot = read(ref));
    return snapshot;
  };
}

async function evaluateRows(
  db: FirebaseFirestore.Firestore,
  packet: ImportPacket,
  read: ReadDocument,
  planned: ReadonlySet<string> = new Set(),
): Promise<RowDecision[]> {
  const get = readOnce(read);
  await Promise.all(packet.rows.flatMap((row) => row.organizerId ? [
    get(db.collection("salesImportRows")
      .doc(importRowKey(packet.sourceId, row.sourceRowId))),
    get(db.collection("organizers").doc(row.organizerId)),
    get(db.collection("organizerSalesAccounts").doc(row.organizerId)),
  ] : []));
  const seenRows = new Set<string>();
  const organizerDecisions = new Map<string, RowDecision>();
  const decisions: RowDecision[] = [];
  for (const row of packet.rows) {
    const sourceKey = `${packet.sourceId}\u0000${row.sourceRowId}`;
    const base = {sourceRowId: row.sourceRowId, organizerId: row.organizerId};
    if (seenRows.has(sourceKey)) {
      decisions.push({
        ...base,
        disposition: "duplicate",
        reason: "repeated_source_row",
        accountRevision: null,
      });
      continue;
    }
    seenRows.add(sourceKey);
    if (!row.organizerId) {
      decisions.push({
        ...base,
        disposition: "unresolved",
        reason: "identity_unresolved",
        accountRevision: null,
      });
      continue;
    }
    const sourceRef = db.collection("salesImportRows")
      .doc(importRowKey(packet.sourceId, row.sourceRowId));
    const sourceSnap = await get(sourceRef);
    if (sourceSnap.exists) {
      const changed =
        sourceSnap.data()?.sourceContentHash !== packet.contentHash;
      decisions.push({
        ...base,
        disposition: changed ? "rejected" : "duplicate",
        reason: changed ? "source_content_conflict" : "source_row_imported",
        accountRevision: null,
      });
      continue;
    }
    const prior = organizerDecisions.get(row.organizerId);
    if (prior) {
      const previouslyAccepted = prior.disposition === "created" ||
        prior.disposition === "matched";
      decisions.push({...base,
        disposition: previouslyAccepted ? "matched" : prior.disposition,
        reason: previouslyAccepted ? "same_batch_organizer" : prior.reason,
        accountRevision: prior.accountRevision});
      continue;
    }
    const organizerRef = db.collection("organizers").doc(row.organizerId);
    const accountRef = db
      .collection("organizerSalesAccounts")
      .doc(row.organizerId);
    const [organizerSnap, accountSnap] = await Promise.all([
      get(organizerRef),
      get(accountRef),
    ]);
    let decision: RowDecision;
    if (planned.has(row.organizerId)) {
      decision = organizerSnap.exists || accountSnap.exists ? {
        ...base, disposition: "rejected", reason: "organizer_id_in_use",
        accountRevision: null,
      } : {
        ...base, disposition: "created", reason: "new_organizer",
        accountRevision: 0,
      };
    } else if (!organizerSnap.exists) {
      decision = {
        ...base,
        disposition: "rejected",
        reason: "canonical_organizer_missing",
        accountRevision: null,
      };
    } else if (
      accountSnap.exists &&
      accountSnap.data()?.classification !== "sales_private"
    ) {
      decision = {
        ...base,
        disposition: "rejected",
        reason: "account_contract_invalid",
        accountRevision: null,
      };
    } else if (accountSnap.exists &&
      accountSnap.data()?.researchStatus === "archived") {
      decision = {
        ...base,
        disposition: "rejected",
        reason: "private_account_archived",
        accountRevision: null,
      };
    } else if (accountSnap.exists) {
      decision = {
        ...base,
        disposition: "matched",
        reason: "existing_private_account",
        accountRevision: Number(accountSnap.data()?.revision),
      };
    } else {
      decision = {
        ...base,
        disposition: "created",
        reason: "new_private_companion",
        accountRevision: 0,
      };
    }
    organizerDecisions.set(row.organizerId, decision);
    decisions.push(decision);
  }
  return decisions;
}

/**
 * Fills the organizer id of each row the identity lookup resolves, and notes
 * how, so evaluateRows sees the organizer the row describes. Rows that name
 * their organizer, and rows with nothing to look up, pass through unchanged.
 */
type IdentityNote = Pick<RowDecision, "identityMethod" | "candidateIds"> &
  {unmatched?: true};

async function resolveRows(rows: ImportRow[], lookup: IdentityLookup):
  Promise<{rows: ImportRow[]; notes: Array<IdentityNote | null>}> {
  const resolved: ImportRow[] = [];
  const notes: Array<IdentityNote | null> = [];
  const resolutions = await Promise.all(rows.map((row) =>
    needsIdentityLookup(row) ? resolveImportIdentity(row, lookup) : null));
  for (const [index, row] of rows.entries()) {
    const resolution = resolutions[index];
    if (!resolution) {
      resolved.push(row);
      notes.push(null);
      continue;
    }
    if (resolution.verdict === "matched" && resolution.organizerId &&
      resolution.method && resolution.method !== "row") {
      resolved.push({...row, organizerId: resolution.organizerId});
      notes.push({identityMethod: resolution.method});
    } else {
      resolved.push(row);
      notes.push(resolution.verdict === "ambiguous" ?
        {candidateIds: resolution.candidateIds} : {unmatched: true});
    }
  }
  return {rows: resolved, notes};
}

/** Points a row about a host that was merged away at the one that was kept. */
async function onKeptHosts(db: FirebaseFirestore.Firestore, rows: ImportRow[],
  get: ReadDocument): Promise<ImportRow[]> {
  const ids = [...new Set(rows.flatMap((row) =>
    row.organizerId ? [row.organizerId] : []))];
  const kept = new Map(await Promise.all(ids.map(async (id) =>
    [id, (await get(db.collection("organizerSalesAccounts").doc(id))).data()
      ?.mergedIntoOrganizerId] as const)));
  return rows.map((row) => {
    const into = kept.get(row.organizerId ?? "");
    return typeof into === "string" ? {...row, organizerId: into} : row;
  });
}

interface EvaluatedPacket {
  rows: ImportRow[];
  decisions: RowDecision[];
  /** Organizers the batch creates, by id; only those with a created row. */
  newOrganizers: Map<string, NewOrganizerPlan>;
}

export async function evaluatePacket(
  db: FirebaseFirestore.Firestore,
  packet: ImportPacket,
  get: ReadDocument,
  deps: ImportDeps,
  reader: SuppressionReader,
): Promise<EvaluatedPacket> {
  const resolved = await resolveRows(packet.rows, deps.lookup);
  let rows = await onKeptHosts(db, resolved.rows, get);
  const notes = resolved.notes;
  const refusals = new Map<string, string>();
  const plans = new Map<string, NewOrganizerPlan>();
  if (packet.createMissing === true) {
    const unmatched = rows.filter((_, index) => notes[index]?.unmatched);
    const planned = await planNewOrganizers(packet.sourceId, unmatched);
    for (const [rowId, reason] of planned.refusals) refusals.set(rowId, reason);
    rows = rows.map((row) => {
      const plan = planned.plans.get(row.sourceRowId);
      if (!plan) return row;
      plans.set(plan.organizerId, plan);
      return {...row, organizerId: plan.organizerId};
    });
  }
  const evaluated = await evaluateRows(db, {...packet, rows}, get,
    new Set(plans.keys()));
  // The do-not-list is read for each organizer the batch would create.
  const blocked = new Map<string, string>();
  const creating = [...plans].filter(([organizerId]) =>
    evaluated.some((decision) => decision.organizerId === organizerId &&
      decision.reason === "new_organizer"));
  await Promise.all(creating.map(async ([organizerId, plan]) => {
    const check = await deps.suppression(reader, db, plan);
    if (check.state !== "clear") {
      blocked.set(organizerId, check.state === "suppressed" ?
        "listing_suppressed" : "suppression_check_unavailable");
    }
  }));
  const decisions = evaluated.map((decision, index): RowDecision => {
    const note = notes[index];
    const plannedId = plans.has(rows[index].organizerId ?? "") ?
      rows[index].organizerId : null;
    if (plannedId && blocked.has(plannedId)) {
      return {sourceRowId: decision.sourceRowId, organizerId: null,
        disposition: "rejected", reason: blocked.get(plannedId) as string,
        accountRevision: null};
    }
    if (refusals.has(decision.sourceRowId) &&
      decision.disposition === "unresolved") {
      return {...decision,
        reason: refusals.get(decision.sourceRowId) as string};
    }
    if (!note) return decision;
    if (note.candidateIds && decision.disposition === "unresolved") {
      return {...decision, reason: "identity_ambiguous",
        candidateIds: note.candidateIds};
    }
    return note.identityMethod ?
      {...decision, identityMethod: note.identityMethod} : decision;
  });
  const newOrganizers = new Map([...plans].filter(([organizerId]) =>
    decisions.some((decision) => decision.organizerId === organizerId &&
      decision.reason === "new_organizer")));
  // Rows rejected by the do-not-list keep no organizer, so lineage never
  // names one that was not created.
  const kept = rows.map((row, index) =>
    decisions[index].organizerId === null &&
    plans.has(row.organizerId ?? "") ? {...row, organizerId: null} : row);
  return {rows: kept, decisions, newOrganizers};
}

function importDeps(db: FirebaseFirestore.Firestore,
  deps: Partial<ImportDeps>): ImportDeps {
  return {lookup: deps.lookup ?? firestoreIdentityLookup(db),
    suppression: deps.suppression ?? checkPlanSuppression};
}

function previewHash(packet: ImportPacket, decisions: RowDecision[]): string {
  return sha(canonical({packet, decisions}));
}

/** Read-only preview with one disposition per source row. */
export async function previewSalesImport(
  db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal,
  packet: ImportPacket,
  deps: Partial<ImportDeps> = {},
): Promise<Record<string, unknown>> {
  assertEmployee(principal);
  assertPacketSize(packet);
  const {decisions} = await evaluatePacket(db, packet, (ref) => ref.get(),
    importDeps(db, deps), plainReader);
  return {
    previewHash: previewHash(packet, decisions),
    rows: decisions,
    counts: countDecisions(decisions),
    packetRowCount: packet.rows.length,
    scope: "reviewed_batch",
    effectsApplied: false,
  };
}

/** Open held leads this import's rows settle, read before any write. */
async function settledHeldRows(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  input: ImportApply,
  settle: {importId: string; now: string; uid: string},
  evaluated: EvaluatedPacket,
  completes: HeldLeadRef | null,
): Promise<Array<{ref: FirebaseFirestore.DocumentReference;
  importId: string; rowId: string; resolution: HeldResolution}>> {
  const settling = evaluated.rows.flatMap((row, index) => {
    const {disposition, reason, organizerId} = evaluated.decisions[index];
    const added = disposition === "created" || disposition === "matched";
    if (!added && !(disposition === "unresolved" && HELD_REASONS.has(reason))) {
      return [];
    }
    return [{lead: {sourceId: input.sourceId, contentHash: input.contentHash,
      sourceRowId: row.sourceRowId, name: row.name,
      city: row.identity?.city ?? null}, resolution: {
      status: added ? "resolved" as const : "superseded" as const,
      importId: settle.importId, organizerId: added ? organizerId : null,
      reason: null, at: settle.now, by: settle.uid}}];
  });
  if (!settling.length) return [];
  const found = (await recentOpenHeldRows(db)).flatMap((held) => {
    const match = completes?.importId === held.importId &&
      completes.rowId === held.rowId ? settling[0] :
      settling.find(({lead}) => describesHeldLead(held.data, lead));
    return match ? [{ref: held.ref, importId: held.importId,
      rowId: held.rowId, resolution: match.resolution}] : [];
  });
  if (completes && !found.some((held) => held.importId ===
    completes.importId && held.rowId === completes.rowId)) {
    found.push({ref: heldRowRef(db, completes.importId, completes.rowId),
      ...completes, resolution: settling[0].resolution});
  }
  const current = await Promise.all(found.map((held) => tx.get(held.ref)));
  return found.filter((_, index) => isOpenHeldRow(current[index].data()));
}

/** The held row a one-row import completes. */
export interface HeldLeadRef {
  importId: string;
  rowId: string;
}

export async function applySalesImport(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal,
  input: ImportApply,
  now: string,
  deps: Partial<ImportDeps> = {},
  completes: HeldLeadRef | null = null,
): Promise<Record<string, unknown>> {
  assertEmployee(principal);
  const packet: ImportPacket = {
    sourceId: input.sourceId,
    contentHash: input.contentHash,
    mappingVersion: input.mappingVersion,
    rows: input.rows,
    ...(input.createMissing === undefined ? {} :
      {createMissing: input.createMissing}),
  };
  assertPacketSize(packet);
  // Identity is resolved with plain reads: the preview hash below proves the
  // apply resolved every row exactly as the reviewed preview did.
  const evaluated = await evaluatePacket(db, packet, (ref) => tx.get(ref),
    importDeps(db, deps), tx as unknown as SuppressionReader);
  const decisions = evaluated.decisions;
  const rows = evaluated.rows;
  const createdAt = FieldValue.serverTimestamp();
  const newOrganizerDocs = new Map<string, OrganizerDocument>(
    [...evaluated.newOrganizers].map(([organizerId, plan]) => {
      const organizer = buildImportedOrganizer(plan, {actorUid: principal.uid,
        timestamp: createdAt, now: new Date(now)});
      organizer.adminSearch = buildOrganizerAdminSearchProjection(organizerId,
        organizer, createdAt, "adminApplySalesImport") as never;
      return [organizerId, organizer];
    }));
  if (previewHash(packet, decisions) !== input.previewHash) {
    throw new HttpsError(
      "aborted",
      "Import changed since the reviewed preview.",
    );
  }
  if (completes && !["created", "matched"].includes(
    decisions[0].disposition)) {
    throw new HttpsError("failed-precondition",
      "This lead can't be added with these details, so it stays on the list.");
  }
  const importKey = `${principal.uid}\u0000${input.requestId}`;
  const importId = `import-${sha(importKey).slice(0, 24)}`;
  const jobRef = db.collection("salesImportJobs").doc(importId);
  const jobSnap = await tx.get(jobRef);
  if (jobSnap.exists) {
    throw new HttpsError("already-exists", "Import job already exists.");
  }
  const createdIds = [
    ...new Set(
      decisions
        .filter(
          (decision) =>
            decision.disposition === "created" && decision.organizerId,
        )
        .map((decision) => decision.organizerId as string),
    ),
  ];
  const matchedIds = [
    ...new Set(decisions.filter((decision) =>
      decision.disposition === "matched" && decision.organizerId)
      .map((decision) => decision.organizerId as string)),
  ].filter((id) => !createdIds.includes(id));
  const canonicalSnapshots = await Promise.all(
    createdIds.map(
      async (id) =>
        [id, await tx.get(db.collection("organizers").doc(id))] as const,
    ),
  );
  const canonicalById = new Map(canonicalSnapshots);
  // An organizer this import creates is read from the document it will
  // write; any other must still exist.
  const canonicalData = (organizerId: string):
    Record<string, unknown> | undefined => {
    const created = newOrganizerDocs.get(organizerId);
    if (created) return created as unknown as Record<string, unknown>;
    const snap = canonicalById.get(organizerId);
    return snap?.exists ? snap.data() ?? {} : undefined;
  };
  const accountSnapshots = await Promise.all(matchedIds.map(async (id) =>
    [id, await tx.get(db.collection("organizerSalesAccounts")
      .doc(id))] as const));
  const accountById = new Map(accountSnapshots);
  const cohortsById = new Map<string, Set<string>>();
  rows.forEach((row, index) => {
    if (!row.organizerId ||
      !["created", "matched"].includes(decisions[index].disposition)) return;
    const cohorts = cohortsById.get(row.organizerId) ?? new Set<string>();
    for (const cohortId of row.cohortIds ?? []) cohorts.add(cohortId);
    cohortsById.set(row.organizerId, cohorts);
  });
  const accountUpdates: Array<{
    ref: FirebaseFirestore.DocumentReference;
    cohortIds: string[];
    revision: number;
    cohortMutationId: string;
  }> = [];
  const accountEffects: ImportAccountEffect[] = [];
  for (const [organizerId, cohorts] of cohortsById) {
    if (cohorts.size > 30) {
      throw new HttpsError("failed-precondition",
        "Sales account cohort limit exceeded.");
    }
    const accountSnap = accountById.get(organizerId);
    const sourceRowIds = rows.filter((row, index) =>
      row.organizerId === organizerId &&
      ["created", "matched"].includes(decisions[index].disposition))
      .map((row) => row.sourceRowId);
    const nextToken = sha(`${importId}\u0000${organizerId}`);
    if (!accountSnap) {
      const organizer = canonicalData(organizerId);
      if (!organizer) {
        throw new HttpsError("aborted",
          "Canonical organizer changed during import review.");
      }
      const createdAccount = {...newSalesAccount(organizerId,
        organizer, principal.uid, now, "needs_research"),
      cohortIds: [...cohorts], cohortMutationId: nextToken};
      accountEffects.push({organizerId, sourceRowIds, created: true,
        revisionBefore: null, revisionAfter: createdAccount.revision,
        cohortIdsBefore: [], cohortIdsAfter: [...cohorts],
        cohortIdsAdded: [...cohorts], cohortMutationIdBefore: null,
        cohortMutationIdAfter: nextToken,
        createdAccountHash: importAccountHash(createdAccount),
        ...(newOrganizerDocs.has(organizerId) ?
          {organizerCreated: true} : {})});
      continue;
    }
    const account = accountSnap.data();
    const matchedDecision = decisions.find((decision) =>
      decision.organizerId === organizerId &&
      decision.disposition === "matched");
    if (!accountSnap.exists || account?.classification !== "sales_private" ||
      account.revision !== matchedDecision?.accountRevision) {
      throw new HttpsError("aborted",
        "Sales account changed during import review.");
    }
    const existing = account.cohortIds;
    if (!Array.isArray(existing) ||
      existing.some((value) => typeof value !== "string")) {
      throw new HttpsError("aborted", "Sales account cohorts are invalid.");
    }
    const merged = [...new Set([...existing, ...cohorts])];
    if (merged.length > 30) {
      throw new HttpsError("failed-precondition",
        "Sales account cohort limit exceeded.");
    }
    const changed = cohorts.size > 0;
    accountEffects.push({organizerId, sourceRowIds, created: false,
      revisionBefore: account.revision,
      revisionAfter: account.revision + (changed ? 1 : 0),
      cohortIdsBefore: [...existing], cohortIdsAfter: merged,
      cohortIdsAdded: merged.filter((id) => !existing.includes(id)),
      cohortMutationIdBefore: account.cohortMutationId ?? null,
      cohortMutationIdAfter: changed ? nextToken :
        (account.cohortMutationId ?? "initial"),
      createdAccountHash: null});
    if (changed) {
      accountUpdates.push({ref: accountSnap.ref, cohortIds: merged,
        revision: account.revision + 1, cohortMutationId: nextToken});
    }
  }
  const settled = await settledHeldRows(tx, db, input,
    {importId, now, uid: principal.uid}, evaluated, completes);
  for (const held of settled) {
    tx.update(held.ref, {heldResolution: held.resolution});
  }
  for (const update of accountUpdates) {
    tx.update(update.ref, {cohortIds: update.cohortIds,
      cohortMutationId: update.cohortMutationId,
      revision: update.revision, updatedAt: now, updatedBy: principal.uid});
    invalidateFitQueueInTransaction(tx, db, update.ref.id, now);
  }
  for (let index = 0; index < rows.length; index += 1) {
    const row = rows[index];
    const decision = decisions[index];
    const lineage = {
      schemaVersion: 1,
      classification: "sales_private",
      importId,
      sourceId: input.sourceId,
      sourceRowId: row.sourceRowId,
      name: row.name,
      city: row.identity?.city?.trim() || null,
      sourceContentHash: input.contentHash,
      mappingVersion: input.mappingVersion,
      organizerId: row.organizerId,
      disposition: decision.disposition,
      reason: decision.reason,
      ...(decision.identityMethod ?
        {identityMethod: decision.identityMethod} : {}),
      originalScore: row.originalScore ?? null,
      originalResearchStatus: row.researchStatus,
      originalSummary: row.summary ?? null,
      originalCells: row.originalCells ?? null,
      cohortIds: row.cohortIds ?? [],
      // Kept for the People tab to offer as Sales contacts; none is created
      // here, so rolling the import back stays possible.
      ...(["created", "matched"].includes(decision.disposition) &&
        importContactRoutes(row.identity).length ?
        {contactRoutes: importContactRoutes(row.identity)} : {}),
      importedAt: now,
      importedBy: principal.uid,
    };
    tx.create(
      jobRef.collection("rows").doc(String(index).padStart(3, "0")),
      lineage,
    );
    if (
      decision.disposition !== "created" &&
      decision.disposition !== "matched"
    ) {
      continue;
    }
    tx.create(db.collection("salesImportRows")
      .doc(importRowKey(input.sourceId, row.sourceRowId)), lineage);
    if (decision.disposition === "created" && row.organizerId) {
      const organizer = canonicalData(row.organizerId);
      if (!organizer) {
        throw new HttpsError(
          "aborted",
          "Canonical organizer changed during import review.",
        );
      }
      const createdOrganizer = newOrganizerDocs.get(row.organizerId);
      if (createdOrganizer) {
        // Private supply: no public page, hidden, unclaimed.
        stagePrivateOrganizerCreate(tx, db, row.organizerId,
          createdOrganizer);
        stageGrowthFactsCreate(tx, db, row.organizerId,
          createdOrganizer as unknown as Record<string, unknown>,
          Timestamp.fromDate(new Date(now)));
      }
      const effect = accountEffects.find((item) =>
        item.organizerId === row.organizerId);
      tx.create(
        db.collection("organizerSalesAccounts").doc(row.organizerId),
        {...newSalesAccount(
          row.organizerId,
          organizer,
          principal.uid,
          now,
          "needs_research",
        ), cohortIds: [...(cohortsById.get(row.organizerId) ?? [])],
        cohortMutationId: effect?.cohortMutationIdAfter},
      );
      invalidateFitQueueInTransaction(tx, db, row.organizerId, now);
    }
  }
  const counts = countDecisions(decisions);
  tx.create(jobRef, {
    schemaVersion: 1,
    classification: "sales_private",
    importId,
    sourceId: input.sourceId,
    contentHash: input.contentHash,
    mappingVersion: input.mappingVersion,
    previewHash: input.previewHash,
    rowCount: input.rows.length,
    counts,
    accountEffects,
    ...(settled.length ? {settledHeldRows: settled.map((held) =>
      ({importId: held.importId, rowId: held.rowId}))} : {}),
    status: "applied",
    createdAt: now,
    createdBy: principal.uid,
  });
  return {
    importId,
    counts,
    rows: decisions,
    packetRowCount: input.rows.length,
    scope: "reviewed_batch",
    effectsApplied: true,
  };
}

/**
 * True for a batch that finished: a job is written once, complete, in the
 * transaction that applies it. Anything else is not an import to list.
 */
function isAppliedJob(
  job: FirebaseFirestore.DocumentData | undefined): boolean {
  return job?.status === "applied" && Number(job.rowCount) > 0 &&
    !!job.counts && ["created", "matched", "duplicate", "unresolved",
    "rejected"].every((key) => Number.isInteger(job.counts[key])) &&
    Number.isFinite(Date.parse(String(job.createdAt)));
}

/** Applied batches, newest first. Hosts stay out: they are read per batch. */
export async function listSalesImports(
  db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal,
  input: {limit?: number; cursor?: string},
): Promise<Record<string, unknown>> {
  assertEmployee(principal);
  const jobs = db.collection("salesImportJobs");
  const limit = input.limit ?? 25;
  let query = jobs.orderBy("createdAt", "desc");
  if (input.cursor) {
    const cursor = await jobs.doc(input.cursor).get();
    if (!cursor.exists) {
      throw new HttpsError("invalid-argument", "Import page is out of date.");
    }
    query = query.startAfter(cursor);
  }
  const page = await query.limit(limit + 1).get();
  const docs = page.docs.slice(0, limit);
  return {
    rows: docs.filter((doc) => isAppliedJob(doc.data())).map((doc) => {
      const job = doc.data();
      return {
        importId: doc.id,
        sourceId: job.sourceId,
        rowCount: job.rowCount,
        counts: job.counts,
        appliedAt: job.createdAt,
        appliedBy: job.createdBy,
        // One lead completed from the "Needs contact details" list.
        ...(job.mappingVersion === HELD_MAPPING_VERSION ?
          {fromHeldLead: true} : {}),
      };
    }),
    nextCursor: page.docs.length > docs.length ?
      docs.at(-1)?.id ?? null : null,
  };
}

/** One batch's hosts, so a correction picks a host rather than typing IDs. */
export async function listSalesImportHosts(
  db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal,
  input: {importId: string},
): Promise<Record<string, unknown>> {
  assertEmployee(principal);
  const job = await db.collection("salesImportJobs").doc(input.importId).get();
  if (!job.exists) throw new HttpsError("not-found", "Import not found.");
  const effects: unknown = job.data()?.accountEffects;
  const ids = [...new Set((Array.isArray(effects) ? effects : [])
    .map((effect) => (effect as {organizerId?: unknown}).organizerId)
    .filter((id): id is string => typeof id === "string"))];
  const accounts = await Promise.all(ids.map((id) =>
    db.collection("organizerSalesAccounts").doc(id).get()));
  return {
    rows: accounts.map((account) => ({
      importId: input.importId,
      organizerId: account.id,
      name: account.data()?.name ?? account.id,
    })),
  };
}

export function countDecisions(
  decisions: RowDecision[],
): Record<RowDecision["disposition"], number> {
  const counts = {
    created: 0,
    matched: 0,
    duplicate: 0,
    unresolved: 0,
    rejected: 0,
  };
  for (const row of decisions) counts[row.disposition] += 1;
  return counts;
}
