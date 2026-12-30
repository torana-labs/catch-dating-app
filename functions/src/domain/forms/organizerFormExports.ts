import {exportFirestoreResponseQuery} from
  "./organizerResponseQuery/firestoreAdapter";
import {createHash} from "crypto";
import * as admin from "firebase-admin";
import {onDocumentCreated} from "firebase-functions/v2/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {normalizePayloadStrings} from
  "../../platform/callables/callablePayloadNormalization";
import {requireAuth} from "../../platform/access/auth";
import type {OrganizerFormExportDocument, OrganizerFormResponseDocument, OrganizerFormVersionDocument} from "../../platform/generated/firestoreAdminTypes";
import type {RequestOrganizerFormExportCallablePayload} from
  "../../platform/generated/requestOrganizerFormExportCallablePayload";
import type {RequestOrganizerFormExportCallableResponse} from
  "../../platform/generated/requestOrganizerFormExportCallableResponse";
import {
  validateRequestOrganizerFormExportCallablePayload,
} from
  "../../platform/generated/validators/requestOrganizerFormExportInput";
import {requireOrganizerManager} from
  "../../platform/access/organizerManagerAuthority";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {BRAND} from "../../platform/generated/brand";
import {privateFileLink} from "../../platform/links/privateFileLink";
import {organizerManagers} from "../../platform/callables/policies";
import {callableWithLimits} from "../../platform/callables/callable";
import {readCopy, readRecord} from
  "../../platform/records/checkedReads";
import {validateOrganizerFormDocument} from
  "../../platform/generated/validators/organizerFormDocument";
import {validateOrganizerFormExportDocument} from
  "../../platform/generated/validators/organizerFormExportDocument";
import {validateOrganizerFormResponseDocument} from
  "../../platform/generated/validators/organizerFormResponseDocument";
import {validateOrganizerFormVersionDocument} from
  "../../platform/generated/validators/organizerFormVersionDocument";

interface FormExportDeps {
  firestore: () => FirebaseFirestore.Firestore;
  storageBucket: () => ReturnType<ReturnType<typeof admin.storage>["bucket"]>;
  checkRateLimit: typeof checkRateLimit;
  timestamp: () => FirebaseFirestore.Timestamp;
}

const defaultDeps: FormExportDeps = {
  firestore: () => admin.firestore(),
  storageBucket: () => admin.storage().bucket(),
  checkRateLimit,
  timestamp: () => admin.firestore.Timestamp.now(),
};

const exportLifetimeMs = 24 * 60 * 60 * 1000;
export const FORM_EXPORT_LINK_MS = 15 * 60 * 1000;
// Longer than the 540-second worker limit; polling never extends this lease.
const exportWorkerDeadlineMs = 10 * 60 * 1000;
const exportPageSize = 250;
const maxExportRows = 10_000;
const maxExportScannedResponses = 50_000;

interface ExportRow {
  values: Map<string, string | number | boolean | null>;
}

/** Creates an idempotent async export receipt or refreshes its status. */
export async function requestOrganizerFormExportHandler(
  request: CallableRequest<unknown>,
  deps: FormExportDeps = defaultDeps
): Promise<RequestOrganizerFormExportCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<
    RequestOrganizerFormExportCallablePayload
  >(
    request,
    validateRequestOrganizerFormExportCallablePayload,
    (value) => normalizePayloadStrings(value, {
      stringFields: ["organizerId", "formId", "requestId"],
      nullableStringFields: ["versionId"],
    })
  );
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "requestOrganizerFormExport", {
    maxRequests: 10, windowMs: 60 * 60 * 1000,
  });
  await requireOrganizerManager({db, organizerId: data.organizerId, actorUid, need: "contacts"});
  if (data.fromMillis !== null && data.toMillis !== null &&
      data.fromMillis > data.toMillis) {
    throw new HttpsError(
      "invalid-argument",
      "The export start must be before the end."
    );
  }
  const typedQuery = data.responseQuery ?? null;
  if (typedQuery) {
    if (!data.expectedResultHash || !data.expectedQueryHash ||
        typedQuery.cursor !== null || data.fromMillis !== null ||
        data.toMillis !== null || data.versionId !== typedQuery.versionId ||
        data.organizerId !== typedQuery.organizerId ||
        data.formId !== typedQuery.formId ||
        JSON.stringify([...data.statuses].sort()) !==
        JSON.stringify([...typedQuery.statuses].sort())) {
      throw new HttpsError("invalid-argument",
        "Export scope and filters must match the response query.");
    }
  } else if (data.expectedResultHash != null ||
      data.expectedQueryHash != null) {
    throw new HttpsError("invalid-argument", "Export query is required.");
  }
  const exportId = deterministicExportId(
    data.organizerId,
    data.formId,
    data.requestId
  );
  const exportRef = db.collection("organizerFormExports").doc(exportId);
  const document = await db.runTransaction(async (tx) => {
    await requireOrganizerManager({db, organizerId: data.organizerId,
      actorUid, transaction: tx, need: "contacts"});
    if ((await tx.get(db.collection("deletedUsers").doc(actorUid))).exists) {
      throw new HttpsError("permission-denied", "Account is deleted.");
    }
    const snapshot = await tx.get(exportRef);
    if (snapshot.exists) {
      const existing = readRecord(snapshot,
        validateOrganizerFormExportDocument);
      assertSameExport(existing, data, actorUid);
      const now = deps.timestamp();
      const patch = interruptedExport(existing, now) ??
        (existing.status === "completed" &&
          existing.expiresAt.toMillis() <= now.toMillis() ?
          {status: "expired" as const, updatedAt: now} : null);
      if (patch) tx.update(exportRef, patch);
      return patch ? {...existing, ...patch} : existing;
    }
    const formSnap = await tx.get(db.collection("organizerForms")
      .doc(data.formId));
    const form = formSnap.exists ? readRecord(formSnap,
      validateOrganizerFormDocument) : null;
    if (!form || form.organizerId !== data.organizerId) {
      throw new HttpsError("not-found", "Form not found.");
    }
    if (data.versionId && !typedQuery) {
      const versionSnap = await tx.get(db.collection("organizerFormVersions")
        .doc(data.versionId));
      const version = versionSnap.data();
      if (!version || version.organizerId !== data.organizerId ||
          version.formId !== data.formId) {
        throw new HttpsError("not-found", "Form version not found.");
      }
    }
    // Persist a typed command before resolving mutable query metadata. The
    // worker produces a terminal failed receipt for a stale/unsupported query,
    // so definition drift does not prevent replay of the original identity.
    const now = deps.timestamp();
    const created: OrganizerFormExportDocument = {
      organizerId: data.organizerId,
      formId: data.formId,
      requestedByUid: actorUid,
      requestId: data.requestId,
      format: data.format,
      responseQuery: typedQuery,
      expectedResultHash: data.expectedResultHash ?? null,
      expectedQueryHash: data.expectedQueryHash ?? null,
      statuses: data.statuses,
      versionId: data.versionId,
      fromMillis: data.fromMillis,
      toMillis: data.toMillis,
      status: "pending",
      rowCount: 0,
      storagePath: null,
      errorCode: null,
      errorMessage: null,
      createdAt: now,
      updatedAt: now,
      completedAt: null,
      expiresAt: admin.firestore.Timestamp.fromMillis(
        now.toMillis() + exportLifetimeMs
      ),
    };
    tx.create(exportRef, created);
    return created;
  });
  return exportProjection(exportId, document, deps);
}

/**
 * One member's existing export, or null. It starts nothing and spends no
 * request budget; the caller has already checked the member's authority.
 */
export async function readOrganizerFormExport(
  request: {organizerId: string; formId: string; requestId: string;
    actorUid: string; createdSinceMillis: number},
  deps: FormExportDeps = defaultDeps
): Promise<RequestOrganizerFormExportCallableResponse | null> {
  const exportId = deterministicExportId(request.organizerId, request.formId,
    request.requestId);
  const snapshot = await deps.firestore().collection("organizerFormExports")
    .doc(exportId).get();
  if (!snapshot.exists) return null;
  const document = readRecord(snapshot, validateOrganizerFormExportDocument);
  if (document.requestedByUid !== request.actorUid ||
      document.createdAt.toMillis() < request.createdSinceMillis) return null;
  return exportProjection(exportId, {...document,
    ...interruptedExport(document, deps.timestamp())}, deps);
}

/** Builds one bounded, private CSV/XLSX object from an export receipt. */
export async function processOrganizerFormExport(
  exportId: string,
  deps: FormExportDeps = defaultDeps
): Promise<void> {
  const db = deps.firestore();
  const exportRef = db.collection("organizerFormExports").doc(exportId);
  const document = await db.runTransaction(async (tx) => {
    const snapshot = await tx.get(exportRef);
    if (!snapshot.exists) return null;
    const current = readRecord(snapshot, validateOrganizerFormExportDocument);
    if (current.status !== "pending") return null;
    const now = deps.timestamp();
    const interrupted = interruptedExport(current, now);
    if (interrupted) {
      tx.update(exportRef, interrupted);
      return null;
    }
    const running = {...current, status: "running" as const, updatedAt: now};
    tx.update(exportRef, {status: running.status, updatedAt: now});
    return running;
  });
  if (!document) return;
  try {
    const rows: ExportRow[] = [];
    const columns = new Map<string, string>([
      ["response_id", "Response ID"],
      ["form_id", "Form ID"],
      ["version_id", "Version ID"],
      ["version", "Version"],
      ["status", "Status"],
      ["submitted_at", "Submitted at"],
      ["withdrawn_at", "Withdrawn at"],
      ["identity_kind", "Identity kind"],
      ["display_name", "Display name"],
      ["email", "Email"],
      ["phone_e164", "Phone"],
      ["identity_origin", "Identity origin"],
      ["source_link_id", "Source link ID"],
      ["consent_version", "Consent version"],
      ["completion_millis", "Completion milliseconds"],
    ]);
    const versions = new Map<string, OrganizerFormVersionDocument>();
    let last: FirebaseFirestore.QueryDocumentSnapshot | null = null;
    let exhausted = false;
    let scanned = 0;
    if (document.responseQuery) {
      const query = document.responseQuery;
      if (!document.expectedResultHash || !document.expectedQueryHash ||
          query.organizerId !==
          document.organizerId || query.formId !== document.formId ||
          query.versionId !== document.versionId) {
        throw new HttpsError("failed-precondition", "Invalid export scope.");
      }
      const result = await exportFirestoreResponseQuery({db,
        actorUid: document.requestedByUid, organizerId: document.organizerId,
        formId: document.formId, versionId: query.versionId}, query,
      document.expectedResultHash, document.expectedQueryHash);
      for (const field of result.fieldCatalog) {
        columns.set(`v${result.version}_${field.questionId}`,
          `Version ${result.version}: ${field.label}`);
      }
      for (const {row, document: response} of result.rows) {
        const values = baseExportValues(row.id, response, result.version);
        for (const field of result.fieldCatalog) {
          const key = `v${result.version}_${field.questionId}`;
          const answer = row.answers[field.questionId] ?? null;
          const attachment = field.kind === "file" ||
            field.kind === "signature";
          values.set(key, attachment ?
            (answer === null || answer === "" ||
              (Array.isArray(answer) && answer.length === 0) ?
              null : "Attached") : exportAnswer(answer));
        }
        rows.push({values});
      }
      exhausted = true;
    }
    while (!exhausted) {
      // Reserve one read beyond the scan budget to prove exhaustion.
      const pageSize = Math.min(exportPageSize,
        maxExportScannedResponses - scanned + 1);
      let query: FirebaseFirestore.Query = db
        .collection("organizerFormResponses")
        .where("organizerId", "==", document.organizerId)
        .where("formId", "==", document.formId)
        .orderBy("submittedAt", "asc")
        .orderBy(admin.firestore.FieldPath.documentId(), "asc")
        .limit(pageSize);
      if (last) query = query.startAfter(last);
      const snapshot = await query.get();
      if (snapshot.empty) break;
      for (const doc of snapshot.docs) {
        scanned += 1;
        if (scanned > maxExportScannedResponses) {
          throw new HttpsError("resource-exhausted",
            "Export scan exceeds 50,000 responses. Narrow the filters.");
        }
        last = doc;
        const response = readCopy(doc, validateOrganizerFormResponseDocument);
        if (!response || !exportIncludesResponse(document, response)) continue;
        // A further matching row proves the bounded export would be partial.
        // Fail the receipt before writing an apparently complete file.
        if (rows.length === maxExportRows) {
          throw new HttpsError("resource-exhausted",
            "Export exceeds 10,000 responses. Narrow the filters.");
        }
        let version = versions.get(response.versionId);
        if (!version) {
          const versionSnap = await db.collection("organizerFormVersions")
            .doc(response.versionId).get();
          version = readRecord(versionSnap,
            validateOrganizerFormVersionDocument);
          versions.set(response.versionId, version);
        }
        const values = baseExportValues(doc.id, response, version.version);
        for (const answer of response.answerSnapshots) {
          const key = `v${version.version}_${answer.key}`;
          if (!columns.has(key)) {
            columns.set(key, `Version ${version.version}: ${answer.label}`);
          }
          values.set(key, exportAnswer(answer.answer));
        }
        rows.push({values});
      }
      exhausted = snapshot.size < pageSize;
    }
    const buffer = document.format === "csv" ?
      Buffer.from(csvFor(columns, rows), "utf8") :
      await xlsxFor(columns, rows);
    const storagePath = `organizer-form-exports/${document.organizerId}/` +
      `${exportId}.${document.format}`;
    await deps.storageBucket().file(storagePath).save(buffer, {
      resumable: false,
      contentType: document.format === "csv" ?
        "text/csv; charset=utf-8" :
        "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
      metadata: {
        cacheControl: "private, no-store",
        metadata: {exportId, organizerId: document.organizerId},
      },
    });
    const now = deps.timestamp();
    await settleExport(db, exportRef, document, deps, {
      status: "completed",
      rowCount: rows.length,
      storagePath,
      errorCode: null,
      errorMessage: null,
      updatedAt: now,
      completedAt: now,
    });
  } catch (error) {
    await settleExport(db, exportRef, document, deps, {
      status: "failed",
      errorCode: error instanceof HttpsError && error.code === "aborted" &&
        (error.details as {reason?: string})?.reason ===
          "response-query-stale" ? "response-query-stale" : "export_failed",
      errorMessage: sanitizeError(error),
      updatedAt: deps.timestamp(),
    });
    throw error;
  }
}

/** A retry settles an abandoned command; it never changes its query or ID. */
function interruptedExport(
  document: OrganizerFormExportDocument,
  now: FirebaseFirestore.Timestamp
): Partial<OrganizerFormExportDocument> | null {
  if (document.status !== "pending" && document.status !== "running") {
    return null;
  }
  if (now.toMillis() - document.updatedAt.toMillis() < exportWorkerDeadlineMs &&
      document.expiresAt.toMillis() > now.toMillis()) return null;
  return {status: "failed", errorCode: "export_interrupted",
    errorMessage: "Export was interrupted. Refresh responses and export again.",
    storagePath: null, rowCount: 0, updatedAt: now};
}

/** A late worker must not resurrect an interrupted or settled receipt. */
async function settleExport(
  db: FirebaseFirestore.Firestore,
  ref: FirebaseFirestore.DocumentReference,
  running: OrganizerFormExportDocument,
  deps: FormExportDeps,
  patch: Partial<OrganizerFormExportDocument>
): Promise<void> {
  await db.runTransaction(async (tx) => {
    const snapshot = await tx.get(ref);
    if (!snapshot.exists) return;
    const current = readRecord(snapshot, validateOrganizerFormExportDocument);
    if (current.status !== "running" || !current.updatedAt.isEqual(
      running.updatedAt)) return;
    tx.update(ref, interruptedExport(current, deps.timestamp()) ?? patch);
  });
}

function baseExportValues(
  responseId: string,
  response: OrganizerFormResponseDocument,
  version: number
): Map<string, string | number | boolean | null> {
  return new Map<string, string | number | boolean | null>([
    ["response_id", responseId],
    ["form_id", response.formId],
    ["version_id", response.versionId],
    ["version", version],
    ["status", response.status],
    ["submitted_at", response.submittedAt.toDate().toISOString()],
    ["withdrawn_at", response.withdrawnAt?.toDate().toISOString() ?? null],
    ["identity_kind", response.identityKind],
    ["display_name", response.identity.displayName],
    ["email", response.identity.email],
    ["phone_e164", response.identity.phoneE164],
    ["identity_origin", response.identity.origin],
    ["source_link_id", response.sourceLinkId],
    ["consent_version", response.consentVersion],
    ["completion_millis", response.completionMillis],
  ]);
}

function exportIncludesResponse(
  document: OrganizerFormExportDocument,
  response: OrganizerFormResponseDocument
): boolean {
  const submittedAt = response.submittedAt.toMillis();
  return document.statuses.includes(response.status) &&
    (!document.versionId || response.versionId === document.versionId) &&
    (document.fromMillis === null || submittedAt >= document.fromMillis) &&
    (document.toMillis === null || submittedAt <= document.toMillis);
}

function exportAnswer(
  value: OrganizerFormResponseDocument["answers"][string]
): string | number | boolean | null {
  return Array.isArray(value) ? value.join(" | ") : value;
}

function csvFor(columns: Map<string, string>, rows: ExportRow[]): string {
  const keys = [...columns.keys()];
  const lines = [keys.map((key) => csvCell(columns.get(key)!)).join(",")];
  for (const row of rows) {
    lines.push(keys.map((key) =>
      csvCell(row.values.get(key) ?? null)).join(","));
  }
  return `\ufeff${lines.join("\r\n")}\r\n`;
}

function csvCell(value: string | number | boolean | null): string {
  const safe = spreadsheetSafe(value);
  return `"${String(safe ?? "").replaceAll("\"", "\"\"")}"`;
}

async function xlsxFor(
  columns: Map<string, string>,
  rows: ExportRow[]
): Promise<Buffer> {
  const {default: writeSheet} = await import("write-excel-file/node");
  const {meta} = await import("write-excel-file/features");
  const keys = [...columns.keys()];
  const headers = [...columns.values()];
  return writeSheet([
    headers.map((value) => ({value, type: String, fontWeight: "bold"})),
    ...rows.map((row) => keys.map((key) =>
      sheetCell(spreadsheetSafe(row.values.get(key) ?? null)))),
  ], {
    sheet: "Responses",
    stickyRowsCount: 1,
    autoFilter: {
      from: {row: 1, column: 1},
      to: {row: rows.length + 1, column: keys.length},
    },
    columns: headers.map((header) => ({
      width: Math.min(48, Math.max(14, header.length + 2))})),
  }, {features: [
    meta({creator: `${BRAND.stores.hostAppName} Forms`, created: new Date()}),
  ]}).toBuffer();
}

function sheetCell(value: string | number | boolean | null) {
  if (value === null) return null;
  if (typeof value === "number") return {value, type: Number};
  if (typeof value === "boolean") return {value, type: Boolean};
  return {value, type: String};
}

function spreadsheetSafe(
  value: string | number | boolean | null
): string | number | boolean | null {
  if (typeof value !== "string") return value;
  return /^[=+\-@\t\r]/u.test(value) ? `'${value}` : value;
}

async function exportProjection(
  exportId: string,
  document: OrganizerFormExportDocument,
  deps: FormExportDeps
): Promise<RequestOrganizerFormExportCallableResponse> {
  let downloadUrl: string | null = null;
  if (document.status === "completed" && document.storagePath &&
      document.expiresAt.toMillis() > deps.timestamp().toMillis()) {
    downloadUrl = await privateFileLink(
      deps.storageBucket().file(document.storagePath),
      deps.timestamp().toMillis() + FORM_EXPORT_LINK_MS);
  }
  return {
    exportId,
    status: document.status,
    format: document.format,
    rowCount: document.rowCount,
    downloadUrl,
    expiresAtMillis: document.expiresAt.toMillis(),
    errorMessage: document.errorMessage,
    errorCode: document.errorCode ?? null,
  };
}

function assertSameExport(
  existing: OrganizerFormExportDocument,
  data: RequestOrganizerFormExportCallablePayload,
  actorUid: string
): void {
  if (existing.organizerId !== data.organizerId ||
      existing.formId !== data.formId ||
      existing.requestedByUid !== actorUid ||
      existing.format !== data.format ||
      existing.versionId !== data.versionId ||
      existing.fromMillis !== data.fromMillis ||
      existing.toMillis !== data.toMillis ||
      canonicalJson(existing.responseQuery ?? null) !==
        canonicalJson(data.responseQuery ?? null) ||
      (existing.expectedQueryHash ?? null) !==
        (data.expectedQueryHash ?? null) ||
      (existing.expectedResultHash ?? null) !==
        (data.expectedResultHash ?? null) ||
      JSON.stringify([...existing.statuses].sort()) !==
        JSON.stringify([...data.statuses].sort())) {
    throw new HttpsError(
      "already-exists",
      "This export request ID was already used for different settings."
    );
  }
}

function deterministicExportId(
  organizerId: string,
  formId: string,
  requestId: string
): string {
  const digest = createHash("sha256")
    .update([organizerId, formId, requestId].join("\u001f"))
    .digest("hex").slice(0, 32);
  return `formexport_${digest}`;
}

function sanitizeError(error: unknown): string {
  const value = error instanceof Error ? error.message : "Export failed.";
  return value.replace(/[\r\n\t]/gu, " ").slice(0, 500);
}

export const requestOrganizerFormExport = callableWithLimits(
  {
    timeoutSeconds: 60,
    maxInstances: 20,
    concurrency: 20,
  },
  {
    name: "requestOrganizerFormExport",
    policy: organizerManagers,
    input: validateRequestOrganizerFormExportCallablePayload,
    handler: (request) => requestOrganizerFormExportHandler(request),
  },
);

export const onOrganizerFormExportRequested = onDocumentCreated(
  {
    document: "organizerFormExports/{exportId}",
    timeoutSeconds: 540,
    memory: "1GiB",
    maxInstances: 10,
  },
  async (event) => processOrganizerFormExport(event.params.exportId)
);

/** Object property order must not change idempotent request identity. */
function canonicalJson(value: unknown): string {
  if (Array.isArray(value)) return `[${value.map(canonicalJson).join(",")}]`;
  if (value && typeof value === "object") {
    const record = value as Record<string, unknown>;
    return `{${Object.keys(record).sort().map((key) =>
      `${JSON.stringify(key)}:${canonicalJson(record[key])}`).join(",")}}`;
  }
  return JSON.stringify(value);
}
