import {invalidateFitQueueInTransaction} from "./salesFitQueue/service";
import * as admin from "firebase-admin";
import {createHash} from "node:crypto";
import {HttpsError} from "firebase-functions/v2/https";
import {endpointKinds, normalizeEndpoints, personKeys, type ContactEndpoint}
  from "./contactEndpoints";
import {salesError} from "./errors";
import {currentHold, policySignals} from "./qualificationPolicy";
import type {SalesAccount, SalesPrincipal} from "./types";
import {readRecord} from
  "../../platform/records/checkedReads";
import {validateOrganizerSalesAccountDocument} from
  "../../platform/generated/validators/organizerSalesAccountDocument";

export interface ContactInput {
  organizerId: string;
  requestId: string;
  contactId?: string;
  expectedRevision: number;
  linkExisting?: boolean;
  /**
   * The salesImportRows record whose emails or phones these endpoints are.
   * The server checks each value against it and records the import as the
   * contact's evidence, so a reviewer can mark the contact draft reviewed.
   */
  importRowId?: string;
  contact: { displayName: string };
  relationship: {
    role: string;
    decisionInfluence: "unknown" | "decision_maker" | "influencer" | "operator";
    primary: boolean;
    endpoints?: ContactEndpoint[];
  };
}

export interface EvidenceInput {
  organizerId: string;
  contactId?: string | null;
  requestId: string;
  claimKey: "identity" | "recurrence" | "operation" | "stack" | "other";
  signalId?: string;
  sourceType: "first_party" | "public_web" | "human_note" | "import_artifact";
  sourceRef: string;
  observedAt: string;
  validThrough?: string | null;
  confidence: "high" | "medium" | "low";
  normalizedValue?: string | null;
  excerpt?: string | null;
  /** Seen directly, or worked out (an estimate). Absent means observed. */
  basis?: "observed" | "inferred";
}

function digest(value: string): string {
  return createHash("sha256").update(value).digest("hex").slice(0, 24);
}

export function salesRelationshipId(
  organizerId: string,
  contactId: string,
): string {
  return `relationship-${digest(`${organizerId}\u0000${contactId}`)}`;
}

export async function upsertSalesContact(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal,
  input: ContactInput,
  now: string,
): Promise<Record<string, unknown>> {
  const contactId =
    input.contactId ??
    `contact-${digest(`${principal.uid}\u0000${input.requestId}`)}`;
  const relationshipId = salesRelationshipId(input.organizerId, contactId);
  const accountRef = db
    .collection("organizerSalesAccounts")
    .doc(input.organizerId);
  const contactRef = db.collection("salesContacts").doc(contactId);
  const relationshipRef = db
    .collection("salesContactRelationships")
    .doc(relationshipId);
  const importEvidenceRef = input.importRowId ?
    db.collection("salesEvidence").doc(`evidence-${digest(
      `import\u0000${input.importRowId}\u0000${contactId}`)}`) : null;
  const [accountSnap, contactSnap, relationshipSnap, importRowSnap,
    importEvidenceSnap] = await Promise.all([
    tx.get(accountRef),
    tx.get(contactRef),
    tx.get(relationshipRef),
    input.importRowId ?
      tx.get(db.collection("salesImportRows").doc(input.importRowId)) :
      Promise.resolve(null),
    importEvidenceRef ? tx.get(importEvidenceRef) : Promise.resolve(null),
  ]);
  if (
    !accountSnap.exists ||
    accountSnap.data()?.classification !== "sales_private"
  ) {
    throw new HttpsError("not-found", "Sales account not found.");
  }
  const current = relationshipSnap.exists ?
    (relationshipSnap.data() ?? {}) :
    null;
  if (Number(current?.revision ?? 0) !== input.expectedRevision) {
    const revision = Number(current?.revision ?? 0);
    throw salesError("aborted", "record_changed",
      "Contact relationship changed since review.",
      `Its revision is ${revision}. Read the person again with ` +
      `contacts.list, then send expectedRevision ${revision}.`);
  }
  if (
    contactSnap.exists &&
    !relationshipSnap.exists &&
    (!input.linkExisting || principal.clientId)
  ) {
    throw new HttpsError(
      "failed-precondition",
      "An existing shared contact requires explicit employee linking.",
    );
  }
  if (
    contactSnap.exists &&
    contactSnap.data()?.displayName !== input.contact.displayName
  ) {
    throw new HttpsError(
      "failed-precondition",
      "Shared contact identity differs; review the existing person first.",
    );
  }
  if (
    principal.readEndpoints === false &&
    input.relationship.endpoints !== undefined
  ) {
    throw salesError("permission-denied", "endpoints_are_private",
      "Endpoint changes are outside delegated Sales scope.",
      "Add the person without endpoints. An employee adds how to reach them.");
  }
  const endpoints = input.relationship.endpoints &&
    normalizeEndpoints(input.relationship.endpoints);
  const importEvidence = importRowSnap && importEvidenceRef ?
    importedContactEvidence(importRowSnap, input, contactId,
      importEvidenceRef.id, principal, now) : null;
  // Reads end here: a hold the new evidence meets is read before any write.
  const hold = importEvidence && !importEvidenceSnap?.exists &&
    accountSnap.data()?.suppressionStatus === "clear" ?
    await currentHold(tx, db, input.organizerId, now, [importEvidence]) :
    null;
  // New ways to reach someone need another review, but never lift a decision
  // not to contact them.
  const reviewAgain = input.relationship.endpoints !== undefined &&
    !["held", "suppressed"].includes(String(current?.contactabilityStatus));
  if (!contactSnap.exists) {
    tx.create(contactRef, {
      schemaVersion: 1,
      classification: "sales_private",
      contactId,
      displayName: input.contact.displayName,
      revision: 1,
      createdAt: now,
      updatedAt: now,
      createdBy: principal.uid,
    });
  }
  const savedEndpoints = importEvidence ?
    (endpoints ?? []).map((endpoint) =>
      ({...endpoint, evidenceId: importEvidence.evidenceId})) :
    endpoints ?? current?.endpoints ?? [];
  const relationship = {
    schemaVersion: 1,
    classification: "sales_private",
    relationshipId,
    contactId,
    organizerId: input.organizerId,
    revision: input.expectedRevision + 1,
    role: input.relationship.role,
    decisionInfluence: input.relationship.decisionInfluence,
    primary: input.relationship.primary,
    contactabilityStatus:
      reviewAgain ?
        "unknown" :
        (current?.contactabilityStatus ?? "unknown"),
    contactabilityReason:
      reviewAgain ?
        "endpoints_changed" :
        (current?.contactabilityReason ?? null),
    contactabilityAt:
      reviewAgain ?
        now :
        (current?.contactabilityAt ?? null),
    contactabilityBy:
      reviewAgain ?
        principal.uid :
        (current?.contactabilityBy ?? null),
    draftReviewEvidenceId:
      reviewAgain ?
        null :
        (current?.draftReviewEvidenceId ?? null),
    sendAuthority: false,
    endpoints: savedEndpoints,
    ...(current?.contactabilityStatus === "suppressed" ? {doNotContactKeys:
      personKeys(contactId, savedEndpoints)} : {}),
    createdAt: current?.createdAt ?? now,
    updatedAt: now,
    updatedBy: principal.uid,
  };
  tx.set(relationshipRef, relationship);
  if (importEvidence && importEvidenceRef && !importEvidenceSnap?.exists) {
    tx.create(importEvidenceRef, importEvidence);
    invalidateFitQueueInTransaction(tx, db, input.organizerId, now);
    if (hold) {
      stageEvidenceHold(tx, db, principal, readRecord(accountSnap,
        validateOrganizerSalesAccountDocument),
      hold, `import\u0000${importEvidenceRef.id}`, now);
    }
  }
  return {
    contact: {contactId, displayName: input.contact.displayName},
    relationship: projectRelationship(relationship, principal),
  };
}

export async function addSalesEvidence(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal,
  input: EvidenceInput,
  now: string,
): Promise<Record<string, unknown>> {
  const accountSnap = await tx.get(
    db.collection("organizerSalesAccounts").doc(input.organizerId),
  );
  if (
    !accountSnap.exists ||
    accountSnap.data()?.classification !== "sales_private"
  ) {
    throw new HttpsError("not-found", "Sales account not found.");
  }
  if (input.contactId) {
    const relationshipRef = db
      .collection("salesContactRelationships")
      .doc(salesRelationshipId(input.organizerId, input.contactId));
    const relationshipSnap = await tx.get(relationshipRef);
    if (
      !relationshipSnap.exists ||
      relationshipSnap.data()?.contactId !== input.contactId
    ) {
      throw new HttpsError(
        "failed-precondition",
        "Contact evidence requires an existing organizer relationship.",
      );
    }
  }
  if (input.claimKey === "operation" && !input.signalId) {
    throw new HttpsError(
      "invalid-argument",
      "Operating evidence needs a distinct signal id.",
    );
  }
  if (
    input.validThrough &&
    Date.parse(input.validThrough) < Date.parse(input.observedAt)
  ) {
    throw new HttpsError(
      "invalid-argument",
      "Evidence validity cannot end before observation.",
    );
  }
  const evidenceKey = `${principal.uid}\u0000${input.requestId}`;
  const evidenceId = `evidence-${digest(evidenceKey)}`;
  const evidence = {
    schemaVersion: 1,
    classification: "sales_private",
    evidenceId,
    organizerId: input.organizerId,
    contactId: input.contactId ?? null,
    claimKey: input.claimKey,
    signalId: input.signalId ?? null,
    sourceType: input.sourceType,
    sourceRef: input.sourceRef,
    observedAt: input.observedAt,
    validThrough: input.validThrough ?? null,
    confidence: input.confidence,
    normalizedValue: input.normalizedValue ?? null,
    excerpt: input.excerpt ?? null,
    ...(input.basis ? {basis: input.basis} : {}),
    reviewedAt: now,
    reviewerUid: principal.uid,
    createdAt: now,
    createdBy: principal.uid,
  };
  // Evidence that meets a policy hold holds the account before anyone can
  // contact the organizer. Reads finish before the writes below.
  const account = readRecord(accountSnap,
    validateOrganizerSalesAccountDocument);
  const hold = account.suppressionStatus === "clear" ?
    await currentHold(tx, db, input.organizerId, now, [evidence]) : null;
  tx.create(db.collection("salesEvidence").doc(evidenceId), evidence);
  invalidateFitQueueInTransaction(tx, db, input.organizerId, now);
  if (!hold) return {evidence};
  const decisionId = stageEvidenceHold(tx, db, principal, account, hold,
    evidenceKey, now);
  return {evidence, hold: {holdId: hold.holdId, decisionId}};
}

/** Holds a clear account because new evidence meets a policy hold. */
function stageEvidenceHold(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore, principal: SalesPrincipal,
  account: SalesAccount, hold: {holdId: string; evidenceId: string},
  key: string, now: string): string {
  const reason = `Held by policy hold ${hold.holdId}.`;
  const next: SalesAccount = {...account, suppressionStatus: "held",
    suppressionReason: reason, suppressionAt: now, suppressionBy: principal.uid,
    revision: account.revision + 1, updatedAt: now, updatedBy: principal.uid};
  const decision = {schemaVersion: 1, classification: "sales_private",
    decisionId: `suppression-${digest(`hold\u0000${key}`)}`,
    targetType: "account", organizerId: account.organizerId, contactId: null,
    previousStatus: "clear", status: "held", reason, actorUid: principal.uid,
    recordedAt: now, accountRevision: next.revision,
    evidenceId: hold.evidenceId};
  tx.set(db.collection("organizerSalesAccounts").doc(account.organizerId),
    next);
  tx.create(db.collection("salesSuppressionDecisions")
    .doc(decision.decisionId), decision);
  return decision.decisionId;
}

/**
 * The evidence an imported contact carries: the import row that listed its
 * emails or phones. Every endpoint must be one the row named.
 */
function importedContactEvidence(
  rowSnap: FirebaseFirestore.DocumentSnapshot, input: ContactInput,
  contactId: string, evidenceId: string, principal: SalesPrincipal,
  now: string): FirebaseFirestore.DocumentData {
  const row = rowSnap.data();
  if (!rowSnap.exists || row?.classification !== "sales_private" ||
      row.organizerId !== input.organizerId) {
    throw new HttpsError("failed-precondition",
      "That import row doesn't belong to this host.");
  }
  const routes = new Set((Array.isArray(row.contactRoutes) ?
    row.contactRoutes : []).map((route: {kind: string; value: string}) =>
    `${route.kind}\u0000${route.value}`));
  const endpoints = normalizeEndpoints(input.relationship.endpoints ?? []);
  if (!endpoints.length || endpoints.some((endpoint) =>
    !routes.has(`${endpoint.kind}\u0000${endpoint.value}`))) {
    throw new HttpsError("failed-precondition",
      "Each email or phone must be one the import listed.");
  }
  return {schemaVersion: 1, classification: "sales_private", evidenceId,
    organizerId: input.organizerId, contactId, claimKey: "identity",
    signalId: null, sourceType: "import_artifact",
    sourceRef: `salesImportRows/${input.importRowId}`,
    observedAt: String(row.importedAt), validThrough: null,
    confidence: "medium", normalizedValue: null,
    excerpt: `Listed in import ${String(row.sourceId).slice(0, 96)}.`,
    reviewedAt: now, reviewerUid: principal.uid, createdAt: now,
    createdBy: principal.uid};
}

export async function listSalesContacts(
  db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal,
  input: Record<string, unknown>,
): Promise<Record<string, unknown>> {
  const organizerId = input.organizerId as string;
  const limit = Number(input.limit ?? 25);
  let query: FirebaseFirestore.Query = db
    .collection("salesContactRelationships")
    .where("organizerId", "==", organizerId)
    .orderBy(admin.firestore.FieldPath.documentId());
  const cursor = decodeCursor(input.cursor, organizerId);
  if (cursor) query = query.startAfter(cursor);
  const snap = await query.limit(limit + 1).get();
  const page = snap.docs.slice(0, limit);
  const contacts = await Promise.all(
    page.map(async (doc) => {
      const relationship = doc.data();
      const contactSnap = await db
        .collection("salesContacts")
        .doc(relationship.contactId)
        .get();
      if (
        !contactSnap.exists ||
        contactSnap.data()?.classification !== "sales_private"
      ) {
        throw new HttpsError(
          "failed-precondition",
          "Shared contact is missing.",
        );
      }
      return {
        contactId: relationship.contactId,
        displayName: contactSnap.data()?.displayName,
        relationship: projectRelationship(relationship, principal),
      };
    }),
  );
  return {
    rows: contacts,
    nextCursor:
      snap.size > limit ?
        encodeCursor(page[page.length - 1].id, organizerId) :
        null,
    // With the first page only, and only for readers who may see endpoints.
    ...(cursor || principal.readEndpoints === false ? {} :
      {importedRoutes: await importedRoutes(db, organizerId)}),
  };
}

type ImportRoute = {kind: string; value: string};

/** How many import rows and relationships an imported-route read scans. */
const IMPORTED_ROUTE_SCAN = 20;

/**
 * Emails and phones this host's imports listed that no Sales contact here
 * holds yet, newest import first: what the People tab can add.
 */
async function importedRoutes(db: FirebaseFirestore.Firestore,
  organizerId: string): Promise<Array<Record<string, unknown>>> {
  const [rows, relationships] = await Promise.all([
    db.collection("salesImportRows").where("organizerId", "==", organizerId)
      .limit(IMPORTED_ROUTE_SCAN).get(),
    db.collection("salesContactRelationships")
      .where("organizerId", "==", organizerId)
      .limit(IMPORTED_ROUTE_SCAN * 2).get(),
  ]);
  const held = new Set(relationships.docs.flatMap((doc) =>
    (Array.isArray(doc.data().endpoints) ? doc.data().endpoints : [])
      .map((endpoint: {kind: string; value: string}) =>
        `${endpoint.kind}\u0000${endpoint.value}`)));
  const seen = new Set<string>();
  return rows.docs.map((doc) => ({id: doc.id, row: doc.data()}))
    .filter(({row}) => row.classification === "sales_private")
    .sort((left, right) => String(right.row.importedAt)
      .localeCompare(String(left.row.importedAt)))
    .flatMap(({id, row}) => (Array.isArray(row.contactRoutes) ?
      row.contactRoutes as ImportRoute[] : []).flatMap((route) => {
      const key = `${route.kind}\u0000${route.value}`;
      if (held.has(key) || seen.has(key)) return [];
      seen.add(key);
      return [{importRowId: id, kind: route.kind, value: route.value,
        sourceId: row.sourceId ?? null, importedAt: row.importedAt ?? null}];
    })).slice(0, IMPORTED_ROUTE_SCAN);
}

export async function listSalesEvidence(
  db: FirebaseFirestore.Firestore,
  input: Record<string, unknown>,
): Promise<Record<string, unknown>> {
  const organizerId = input.organizerId as string;
  const limit = Number(input.limit ?? 25);
  let query: FirebaseFirestore.Query = db
    .collection("salesEvidence")
    .where("organizerId", "==", organizerId)
    .orderBy(admin.firestore.FieldPath.documentId());
  const cursor = decodeCursor(input.cursor, organizerId);
  if (cursor) query = query.startAfter(cursor);
  const [snap, policy] = await Promise.all([
    query.limit(limit + 1).get(),
    db.collection("salesSettings").doc("qualificationPolicy").get(),
  ]);
  const page = snap.docs.slice(0, limit);
  return {
    rows: page.map((doc) => doc.data()),
    nextCursor:
      snap.size > limit ?
        encodeCursor(page[page.length - 1].id, organizerId) :
        null,
    signals: policySignals(policy.data()),
  };
}

function projectRelationship(
  value: Record<string, unknown>,
  principal: SalesPrincipal,
): Record<string, unknown> {
  if (principal.readEndpoints !== false) return value;
  // The kinds say a channel exists; the addresses stay with employees.
  const safe: Record<string, unknown> = {...value,
    channels: endpointKinds(value.endpoints)};
  delete safe.endpoints;
  delete safe.doNotContactKeys;
  return safe;
}

function encodeCursor(lastId: string, organizerId: string): string {
  return Buffer.from(JSON.stringify({lastId, organizerId})).toString(
    "base64url",
  );
}

function decodeCursor(cursor: unknown, organizerId: string): string | null {
  if (cursor === undefined) return null;
  try {
    const parsed = JSON.parse(
      Buffer.from(cursor as string, "base64url").toString("utf8"),
    ) as { lastId: unknown; organizerId: unknown };
    if (
      parsed.organizerId !== organizerId ||
      typeof parsed.lastId !== "string"
    ) {
      throw new Error();
    }
    return parsed.lastId;
  } catch {
    throw new HttpsError("invalid-argument", "Sales cursor scope is invalid.");
  }
}
