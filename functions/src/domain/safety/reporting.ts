import {CallableRequest, HttpsError} from
  "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import {Timestamp} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {requireAuth} from "../../platform/access/auth";
import type {ReportUserCallablePayload} from
  "../../platform/generated/reportUserCallablePayload";
import {
  validateReportUserCallablePayload,
} from "../../platform/generated/validators/reportUserInput";
import type {ReportGuestCallablePayload} from
  "../../platform/generated/reportGuestCallablePayload";
import {validateReportGuestCallablePayload} from
  "../../platform/generated/validators/reportGuestInput";
import type {ReportGuestCallableResponse} from
  "../../platform/generated/reportGuestCallableResponse";
import type {EventDocument, ReportDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {normalizePayloadStrings} from "../../platform/callables/callablePayloadNormalization";
import {requireDoc, validateCallableWithAjv} from "../../platform/callables/validation";
import {safetySource} from "./safetySource";
import {requireOrganizerManager} from "../../platform/access/organizerManagerAuthority";
import {requireEventOperatorPermission} from
  "../../platform/access/eventOperatorAuthority";
import {eventOrganizerRef, requireEventOrganizer} from
  "../../platform/access/eventOrganizers";
import {
  AccountActionDeps,
  takeAccountSafetyAction,
} from "./accountActions";
import {
  ACCOUNT_SAFETY_STATES,
  REPORT_RECEIVED_NOTICE,
  holdApplies,
  safetyNotice,
  safetyNoticeRef,
} from "./accountStanding";
import {
  readSafetySettings,
  reportDeadlines,
  safetyReasonFor,
  type SafetySettings,
} from "./safetyPolicy";
import {BRAND} from "../../platform/generated/brand";

export interface ReportingDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => Timestamp;
  accountActions: AccountActionDeps;
}

/** How often one person may report someone, from a profile or a chat. */
export const reportRateLimit = {maxRequests: 5, windowMs: 60 * 1000};

/** Everything but the account actions a report can take at once. */
export const reportingPlatformDeps: Omit<ReportingDeps, "accountActions"> = {
  firestore: () => admin.firestore(),
  now: () => Timestamp.now(),
};

/**
 * Normalizes optional report text so reports stay bounded and reviewable.
 * @param {string | undefined} value Raw text value.
 * @param {number} maxLength Maximum retained characters.
 * @return {string | undefined} Trimmed text or undefined.
 */
export function normalizeReportText(
  value: string | null | undefined,
  maxLength: number
): string | undefined {
  const trimmed = value?.trim();
  if (!trimmed) return undefined;
  return trimmed.length > maxLength ? trimmed.slice(0, maxLength) : trimmed;
}

export interface NewReport {
  reporterUserId: string;
  reporterRole: "guest" | "organizer";
  targetUserId: string;
  source: ReportDocument["source"];
  reasonCode?: string;
  contextId?: string;
  notes?: string;
  organizerId?: string;
  eventId?: string;
}

/**
 * The reason codes event chats sent before they shared this list. Apps
 * people already have keep sending them.
 */
const EARLIER_REASON_CODES: Readonly<Record<string, string>> = {
  inappropriate: "inappropriate_content",
};

/** What a batch and a transaction both do. */
interface ReportWriter {
  create(ref: FirebaseFirestore.DocumentReference, data: object): unknown;
  set(ref: FirebaseFirestore.DocumentReference, data: object): unknown;
}

/**
 * Stages a report with its deadlines and the reporter's receipt, in the
 * caller's batch or transaction. The caller has read the settings, and calls
 * restrictAfterReport once the write is committed.
 * @param {ReportWriter} writer Batch or transaction.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {FirebaseFirestore.DocumentReference} ref Where the report goes.
 * @param {NewReport} input Report.
 * @param {SafetySettings} settings Current settings.
 * @param {Timestamp} now When it arrived.
 */
export function stageSafetyReport(
  writer: ReportWriter,
  db: FirebaseFirestore.Firestore,
  ref: FirebaseFirestore.DocumentReference,
  input: NewReport,
  settings: SafetySettings,
  now: Timestamp
): void {
  const code = input.reasonCode &&
    (EARLIER_REASON_CODES[input.reasonCode] ?? input.reasonCode);
  const reason = safetyReasonFor(settings, code);
  const report: ReportDocument = {
    reporterUserId: input.reporterUserId,
    reporterRole: input.reporterRole,
    targetUserId: input.targetUserId,
    createdAt: now,
    source: input.source,
    status: "open",
    severity: reason?.active === true && reason.severe ? "severe" : "standard",
    acknowledgedAt: now,
    ...reportDeadlines(now.toMillis(), reason),
    firstLookAt: null,
    resolvedAt: null,
    reporterNotifiedAt: null,
    actionIds: [],
    retainUntil: null,
    ...(code && {reasonCode: code}),
    ...(input.contextId && {contextId: input.contextId}),
    ...(input.notes && {notes: input.notes}),
    ...(input.organizerId && {organizerId: input.organizerId}),
    ...(input.eventId && {eventId: input.eventId}),
  };
  const noticeId = `report-received-${ref.id}`;
  // create, so the same report sent twice can never be filed twice.
  writer.create(ref, report);
  writer.set(safetyNoticeRef(db, input.reporterUserId, noticeId),
    safetyNotice({
      noticeId,
      uid: input.reporterUserId,
      kind: "reportReceived",
      ...REPORT_RECEIVED_NOTICE,
      actionId: null,
      appealable: false,
      createdAt: now,
    }));
}

/**
 * Restricts the reported account pending review when a filed report is
 * severe. Safe to repeat after a lost answer: one report restricts at most
 * once, and never after staff have opened it.
 * @param {ReportingDeps} deps Dependencies.
 * @param {string} reportId A committed report.
 */
export async function restrictAfterReport(
  deps: ReportingDeps,
  reportId: string
): Promise<void> {
  const db = deps.firestore();
  const report = (await db.collection("reports").doc(reportId).get())
    .data() as ReportDocument | undefined;
  if (report?.severity !== "severe" || report.status !== "open" ||
      report.firstLookAt || report.actionIds?.length) return;
  const settings = await readSafetySettings(db);
  if (!settings.restrictOnSevereReport) return;
  const standing = await db.collection(ACCOUNT_SAFETY_STATES)
    .doc(report.targetUserId).get();
  if (holdApplies(standing.data()?.messaging, deps.now().toMillis())) return;
  try {
    await takeAccountSafetyAction(deps.accountActions, {
      // One id per report, so two retries at once can't restrict twice.
      actionId: `report-${reportId}`,
      uid: report.targetUserId,
      kind: "restrict",
      durationDays: null,
      reasonCode: report.reasonCode ?? "other",
      messageToUser: "Someone reported something serious. While we " +
        "look into it you can't send messages or post in group chats. " +
        "We'll tell you what we decide.",
      caseTargetPath: `reports/${reportId}`,
      resolveCase: false,
      notifyReporter: false,
      appealable: true,
      decidedByUid: "system",
      decidedByRole: "system",
      automatic: true,
    });
  } catch (error) {
    if ((error as {code?: unknown}).code === grpcAlreadyExists) return;
    logger.error("Severe report could not restrict the account.", {
      reportId,
      error: String(error),
    });
  }
}

/** Firestore's code when a document that must be new is already there. */
const grpcAlreadyExists = 6;

/**
 * Files a report with its deadlines, acknowledges the reporter at once, and
 * restricts the reported account pending review when the reason is severe.
 * @param {ReportingDeps} deps Dependencies.
 * @param {NewReport} input Report.
 * @return {Promise<string>} Report id.
 */
export async function fileSafetyReport(
  deps: ReportingDeps,
  input: NewReport
): Promise<string> {
  const db = deps.firestore();
  const settings = await readSafetySettings(db);
  const ref = db.collection("reports").doc();
  const batch = db.batch();
  stageSafetyReport(batch, db, ref, input, settings, deps.now());
  await batch.commit();
  await restrictAfterReport(deps, ref.id);
  return ref.id;
}

/**
 * Callable implementation for a guest reporting another person.
 * @param {CallableRequest<unknown>} request Callable request.
 * @param {ReportingDeps} deps Injectable service dependencies.
 * @return {Promise<{reported: boolean}>} Operation result.
 */
export async function reportUserHandler(
  request: CallableRequest<unknown>,
  deps: ReportingDeps
): Promise<{reported: boolean}> {
  const reporterUserId = requireAuth(request);
  const data = validateCallableWithAjv<ReportUserCallablePayload>(
    request,
    validateReportUserCallablePayload,
    normalizeReportUserPayload
  );

  if (data.targetUserId === reporterUserId) {
    throw new HttpsError("invalid-argument", "targetUserId is invalid.");
  }

  await fileSafetyReport(deps, {
    reporterUserId,
    reporterRole: "guest",
    targetUserId: data.targetUserId,
    source: safetySource(data.source),
    reasonCode: normalizeReportText(data.reasonCode, 64),
    contextId: normalizeReportText(data.contextId, 128),
    notes: normalizeReportText(data.notes, 1000),
  });
  return {reported: true};
}

/**
 * An organizer, their manager, or the event's team reports a guest.
 * @param {CallableRequest<unknown>} request Callable request.
 * @param {ReportingDeps} deps Injectable service dependencies.
 * @return {Promise<ReportGuestCallableResponse>} Operation result.
 */
export async function reportGuestHandler(
  request: CallableRequest<unknown>,
  deps: ReportingDeps
): Promise<ReportGuestCallableResponse> {
  const reporterUserId = requireAuth(request);
  const data = validateCallableWithAjv<ReportGuestCallablePayload>(
    request, validateReportGuestCallablePayload);
  if (data.targetUserId === reporterUserId) {
    throw new HttpsError("invalid-argument", "targetUserId is invalid.");
  }
  const db = deps.firestore();
  const settings = await readSafetySettings(db);
  if (!settings.organizerReports) {
    throw new HttpsError("failed-precondition",
      `Reporting guests is switched off. Write to ${BRAND.name} support ` +
      "instead.");
  }
  if (data.eventId) {
    const eventSnap = await db.collection("events").doc(data.eventId).get();
    if (!eventSnap.exists) {
      throw new HttpsError("not-found",
        "We couldn't find that event. It may have been removed.");
    }
    const event = requireDoc<EventDocument>(eventSnap, "EventDocument");
    if (event.organizerId !== data.organizerId) {
      throw new HttpsError("invalid-argument",
        "That event belongs to another organizer.");
    }
    const organizer = requireEventOrganizer(
      await eventOrganizerRef(db, event).get(), event);
    await requireEventOperatorPermission({
      db,
      organizer,
      event,
      eventId: data.eventId,
      actorUid: reporterUserId,
      permission: "viewRoster",
      now: deps.now(),
    });
  } else {
    await requireOrganizerManager({db, organizerId: data.organizerId,
      actorUid: reporterUserId, need: "member"});
  }
  await fileSafetyReport(deps, {
    reporterUserId,
    reporterRole: "organizer",
    targetUserId: data.targetUserId,
    source: "organizer",
    reasonCode: data.reasonCode,
    contextId: data.eventId ? `events/${data.eventId}` : undefined,
    notes: normalizeReportText(data.notes, 1000),
    organizerId: data.organizerId,
    eventId: data.eventId ?? undefined,
  });
  return {reported: true};
}

/**
 * Trims report payload text before generated schema validation.
 * @param {unknown} data Raw callable payload.
 * @return {unknown} Normalized payload.
 */
function normalizeReportUserPayload(data: unknown): unknown {
  return normalizePayloadStrings(data, {
    stringFields: [
      "targetUserId",
      "source",
      "reasonCode",
      "contextId",
      "notes",
    ],
  });
}

/**
 * The deployed reportUser: rate limit, then the report.
 * @param {CallableRequest<unknown>} request Callable request.
 * @param {ReportingDeps} deps Dependencies.
 * @return {Promise<{reported: boolean}>} Result.
 */
export async function reportUserEndpoint(
  request: CallableRequest<unknown>,
  deps: ReportingDeps
): Promise<{reported: boolean}> {
  if (request.auth) {
    await checkRateLimit(
      admin.firestore(),
      request.auth.uid,
      "reportUser",
      reportRateLimit
    );
  }
  return reportUserHandler(request, deps);
}

/**
 * The deployed reportGuest: rate limit, then the report.
 * @param {CallableRequest<unknown>} request Callable request.
 * @param {ReportingDeps} deps Dependencies.
 * @return {Promise<{reported: boolean}>} Result.
 */
export async function reportGuestEndpoint(
  request: CallableRequest<unknown>,
  deps: ReportingDeps
): Promise<{reported: boolean}> {
  if (request.auth) {
    await checkRateLimit(admin.firestore(), request.auth.uid, "reportGuest",
      {maxRequests: 10, windowMs: 60 * 1000});
  }
  return reportGuestHandler(request, deps);
}
