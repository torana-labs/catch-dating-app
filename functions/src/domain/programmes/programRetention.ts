/* firestore-index: organizerPrograms (
  status:ASCENDING,
  anonymizeAt:ASCENDING
) */
import {askExistingProgramsToConfirm} from "./programWhatsappAsking";
import {randomUUID} from "node:crypto";
import * as admin from "firebase-admin";
import {FieldPath} from "firebase-admin/firestore";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {onSchedule} from "firebase-functions/v2/scheduler";
import {logger} from "firebase-functions";
import {requireAuth} from "../../platform/access/auth";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {staffTimestampMillis} from "../../platform/access/eventOperatorAuthority";
import {
  assertRevision,
  requireProgramAccess,
  nextRevision,
} from "../../platform/access/programAuthority";
import {loadFlightCleanupConfig} from "./transport/flightProviderConfig";
import {deleteFlightSubscription} from "./transport/flightSubscriptions";
import type {FetchImpl} from "./transport/aeroDataBox";
import {programAssetPrefix} from "./programAssets";
import {deleteDueGuestIds, deleteUnsentGuestIdFiles} from
  "./guestIdDeletion";
import {
  programStaffView,
  programStaffViewId,
  programStaffViewsCollection,
} from "./programStaffViews";
import type {
  OrganizerProgramDocument,
  ProgramRetentionRunDocument,
  ProgramStaffGrantDocument,
  ProgramStaffInviteDocument,
  ProgramTravelLegDocument,
} from "../../platform/generated/firestoreAdminTypes";
import type {ArchiveProgramCallablePayload} from
  "../../platform/generated/archiveProgramCallablePayload";
import type {ArchiveProgramCallableResponse} from
  "../../platform/generated/archiveProgramCallableResponse";
import type {UnarchiveProgramCallablePayload} from
  "../../platform/generated/unarchiveProgramCallablePayload";
import type {UnarchiveProgramCallableResponse} from
  "../../platform/generated/unarchiveProgramCallableResponse";
import {
  validateArchiveProgramCallablePayload,
} from "../../platform/generated/validators/archiveProgramInput";
import {
  validateUnarchiveProgramCallablePayload,
} from "../../platform/generated/validators/unarchiveProgramInput";
import {programManagers} from "../../platform/callables/policies";
import {callableWithLimits} from "../../platform/callables/callable";
import {programFunctionOf, programFunctionUpdate} from
  "../../platform/records/programEvents";

/** Approved policy (owner, 23 Nov 2026): archive grants a 60-day grace
 *  window before the identity scrub runs; unarchive is only possible inside
 *  it. Programmes run for months and post-event messages (photos, thanks)
 *  can follow an early archive, so the window is longer than a one-off
 *  event's would be. */
export const archiveGraceMillis = 60 * 24 * 60 * 60 * 1000;
const retentionRunLeaseMillis = 10 * 60_000;
const retentionPageLimit = 300;
const sweepProgramLimit = 25;
const sweepDeadlineMillis = 8 * 60_000;
// Guest IDs go first and leave the rest of the run to the archive clean-up.
const guestIdDeadlineMillis = 2 * 60_000;

export interface RetentionDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
  now: () => FirebaseFirestore.Timestamp;
  /** Resolves the flight provider key; null means alerts are unconfigured
   *  (no live subscriptions can exist), so legs scrub without a delete. */
  loadFlightApiKey: () => Promise<string | null>;
  deleteFlightSubscription: typeof deleteFlightSubscription;
  /** Deletes every private programme file (guest IDs, hamper and
   *  function photos, the cover) under programs/{programId}/. */
  deleteProgramFiles: (programId: string) => Promise<void>;
  fetchImpl?: FetchImpl;
  /** Test hook: shrink page size to exercise chunked resume. */
  pageLimit?: number;
}

const defaultRetentionDeps: RetentionDeps = {
  firestore: () => admin.firestore(),
  checkRateLimit,
  now: () => admin.firestore.Timestamp.now(),
  loadFlightApiKey: async () =>
    (await loadFlightCleanupConfig())?.apiKey ?? null,
  deleteFlightSubscription,
  deleteProgramFiles: async (programId) => {
    await admin.storage().bucket()
      .deleteFiles({prefix: programAssetPrefix(programId)});
  },
};

export async function archiveProgramHandler(
  request: CallableRequest<unknown>,
  deps: RetentionDeps = defaultRetentionDeps
): Promise<ArchiveProgramCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<ArchiveProgramCallablePayload>(
    request, validateArchiveProgramCallablePayload, normalizeRetentionPayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "archiveProgram", {
    maxRequests: 10, windowMs: 60 * 1000,
  });
  const ref = db.collection("organizerPrograms").doc(data.programId);
  let committed: {revision: number; anonymizeAtMillis: number;
    alreadyApplied: boolean} | null = null;
  await db.runTransaction(async (tx) => {
    const {program, role} = await requireProgramAccess({
      db, programId: data.programId, actorUid, transaction: tx, now: deps.now(),
    });
    if (role !== "manager") {
      throw new HttpsError(
        "permission-denied",
        "Only the program creator can archive this program."
      );
    }
    assertRevision(program.revision, data.expectedRevision);
    if (program.status === "archived") {
      // Replay of the same archive intent: return the standing deadline.
      committed = {
        revision: program.revision,
        anonymizeAtMillis: program.anonymizeAt?.toMillis() ?? 0,
        alreadyApplied: true,
      };
      return;
    }
    const now = deps.now();
    const anonymizeAt = admin.firestore.Timestamp.fromMillis(
      now.toMillis() + archiveGraceMillis);
    const revision = nextRevision(program.revision, now);
    tx.update(ref, {
      status: "archived",
      archivedAt: now,
      archivedFromStatus: program.status,
      anonymizeAt,
      anonymizedAt: null,
      updatedAt: now,
      revision,
    });
    committed = {revision, anonymizeAtMillis: anonymizeAt.toMillis(),
      alreadyApplied: false};
  });
  return {entityId: data.programId, ...committed!};
}

export async function unarchiveProgramHandler(
  request: CallableRequest<unknown>,
  deps: RetentionDeps = defaultRetentionDeps
): Promise<UnarchiveProgramCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<UnarchiveProgramCallablePayload>(
    request, validateUnarchiveProgramCallablePayload,
    normalizeRetentionPayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "unarchiveProgram", {
    maxRequests: 10, windowMs: 60 * 1000,
  });
  const ref = db.collection("organizerPrograms").doc(data.programId);
  const runRef = db.collection("programRetentionRuns").doc(data.programId);
  let committed: {revision: number;
    restoredStatus: OrganizerProgramDocument["status"]} | null = null;
  await db.runTransaction(async (tx) => {
    const [{program, role}, runSnap] = await Promise.all([
      requireProgramAccess({db, programId: data.programId, actorUid,
        transaction: tx, now: deps.now()}),
      tx.get(runRef),
    ]);
    if (role !== "manager") {
      throw new HttpsError(
        "permission-denied",
        "Only the program creator can restore this program."
      );
    }
    assertRevision(program.revision, data.expectedRevision);
    if (program.status !== "archived") {
      throw new HttpsError(
        "failed-precondition", "This program is not archived.");
    }
    if (program.anonymizedAt) {
      throw new HttpsError(
        "failed-precondition",
        "Anonymized programs cannot be restored.");
    }
    const now = deps.now();
    const anonymizeAtMillis = program.anonymizeAt?.toMillis() ?? null;
    if (anonymizeAtMillis !== null && anonymizeAtMillis <= now.toMillis()) {
      throw new HttpsError(
        "failed-precondition",
        "The archive grace window has passed; this program is queued for " +
        "anonymization.");
    }
    const run = runSnap.data() as ProgramRetentionRunDocument | undefined;
    if (run && run.status === "running" &&
        (run.leaseUntil ? staffTimestampMillis(run.leaseUntil) : 0) >
          now.toMillis()) {
      throw new HttpsError(
        "failed-precondition",
        "Anonymization is in progress; retry once it releases.");
    }
    // Legacy archived docs can lack the marker; a program worth archiving is
    // over, so completed is the safe restore default.
    const restoredStatus = program.archivedFromStatus ?? "completed";
    const revision = nextRevision(program.revision, now);
    tx.update(ref, {
      status: restoredStatus,
      archivedAt: null,
      archivedFromStatus: null,
      anonymizeAt: null,
      updatedAt: now,
      revision,
    });
    committed = {revision, restoredStatus};
  });
  return {
    entityId: data.programId,
    revision: committed!.revision,
    alreadyApplied: false,
    restoredStatus: committed!.restoredStatus,
  };
}

type RetentionRunPhase = ProgramRetentionRunDocument["phases"][number];

/** The identity-bearing program collections, in a stable scrub order.
 *  Beyond the approved table this also covers the same-class fields the
 *  table under-enumerated: person/family labels and free-text notes on
 *  operational collections (hotel reception contacts, trip notes, group
 *  and room-block labels) — the policy's "counts, not a guest list" rule. */
const retentionCollections = [
  "programGuests",
  "programGuestGroups",
  "programHouseholds",
  "programFunctionGuests",
  "programStays",
  "programDoorJournal",
  "programTravelLegs",
  "programTravelParties",
  "programStaffInvites",
  "programStaffGrants",
  "programHotels",
  "programRoomBlocks",
  "events",
  "transportTrips",
  "workspaceFieldAssertions",
  "workspaceFieldDecisions",
  "programLodgingProposals",
  "programLodgingWorkflows",
  "programLodgingReceipts",
  "programLodgingSourceVersions",
  "programLodgingConfigs",
  "workspaceMembershipAssertions",
  "workspaceMembershipDecisions",
  "programGuestIds",
  "programAlerts",
  "programVendorBills",
  "programHampers",
  "programPhotos",
  "programWhatsappThreads",
  "programWhatsappMessages",
  "programWhatsappReplyOperations",
  "programWhatsappCannedReplies",
  "programAssistantSettings",
  "programWhatsappEndpointIndex",
  "programAssistantRuns",
  "programAssistantBudgets",
] as const;

/**
 * Rewrites one staff list row from its scrubbed grant on the anonymization
 * batch, so the name and phone digits leave both documents in one commit.
 * @param {FirebaseFirestore.WriteBatch} batch The scrub batch.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {OrganizerProgramDocument} program The programme.
 * @param {string} programId The programme document id.
 * @param {ProgramStaffGrantDocument} grant The grant as scrubbed.
 * @param {number} nowMillis The scrub time.
 */
function stageAnonymizedStaffView(batch: FirebaseFirestore.WriteBatch,
  db: FirebaseFirestore.Firestore, program: OrganizerProgramDocument,
  programId: string, grant: ProgramStaffGrantDocument,
  nowMillis: number): void {
  const ref = db.collection(programStaffViewsCollection)
    .doc(programStaffViewId(programId, grant.uid));
  let row = null;
  try {
    row = programStaffView(program, programId, grant, nowMillis);
  } catch {
    row = null; // A malformed grant keeps no row with its personal data.
  }
  if (row) batch.set(ref, row);
  else batch.delete(ref);
}

function shortId(docId: string): string {
  return docId.replace(/[^A-Za-z0-9]/g, "").slice(0, 6) || "anon";
}

/** Identity scrub per collection. Returns the update map, or null to delete
 *  the document outright (pending/expired staff invites). Docs already
 *  carrying `anonymizedAt` are skipped by the caller. */
function retentionScrub(
  collection: string,
  docId: string,
  data: FirebaseFirestore.DocumentData,
  now: FirebaseFirestore.Timestamp,
): Record<string, unknown> | null {
  const marker = {anonymizedAt: now, updatedAt: now,
    revision: nextRevision(
      typeof data.revision === "number" ? data.revision : 0, now)};
  switch (collection) {
  case "workspaceFieldAssertions":
  case "workspaceFieldDecisions":
  case "programLodgingProposals":
  case "programLodgingWorkflows":
  case "programLodgingSourceVersions":
  case "programLodgingConfigs":
  case "programLodgingReceipts":
  case "workspaceMembershipAssertions":
  case "workspaceMembershipDecisions":
    return null; // Historical field values are PII, not operational counts.
  case "programGuestIds":
    return null; // ID records exist only for the stay; files go below.
  case "programAlerts":
    return null; // Resolutions name staff and have no use after the event.
  case "programHampers":
  case "programPhotos":
    return null; // Photo records; their files go with the prefix below.
  case "programWhatsappThreads":
  case "programWhatsappMessages":
  case "programWhatsappReplyOperations":
    return null; // Guest conversations end with the programme.
  case "programWhatsappCannedReplies":
  case "programAssistantSettings":
  case "programWhatsappEndpointIndex":
    return null; // Planner settings and the derived phone index.
  case "programAssistantRuns":
  case "programAssistantBudgets":
    return null; // Assistant audit rows and daily ledgers (no guest text).
  case "programVendorBills":
    // Keep the commercial totals; the free text may name guests.
    return {
      anonymizedAt: now,
      revision: (typeof data.revision === "number" ? data.revision : 0) + 1,
      note: null,
      lines: (Array.isArray(data.lines) ? data.lines : [])
        .map((line: Record<string, unknown>) =>
          ({...line, reference: line.lineId})),
    };
  case "programGuests":
    return {
      ...marker,
      displayName: `Guest ${shortId(docId)}`,
      phoneE164: null,
      ...(data.backupPhoneE164 === undefined ? {} : {backupPhoneE164: null}),
      email: null,
      externalReference: null,
      foodNeeds: [],
      fieldSelections: {}, fieldConflicts: {},
      membershipSelections: [], membershipSuggestions: [],
    };
  case "programHouseholds":
    return {
      ...marker,
      label: `Household ${shortId(docId)}`,
      primaryContactName: null,
      primaryPhoneE164: null,
      primaryEmail: null,
      fieldSelections: {}, fieldConflicts: {},
    };
  case "programGuestGroups":
    return {...marker, label: `Group ${shortId(docId)}`};
  case "programFunctionGuests":
    return {...marker, responseNote: null};
  case "programStays":
    return {...marker, notes: null, roomLabel: null};
  case "programDoorJournal":
    return {...marker, note: null};
  case "programTravelLegs":
    return {
      ...marker,
      manualCurbNote: null,
      flightAlertSubscriptionId: null,
      flightAlertFlightNumber: null,
      flightAlertLease: null,
      flightNextRefreshAt: null,
    };
  case "programStaffInvites": {
    const invite = data as ProgramStaffInviteDocument;
    // Unclaimed invites (pending covers expired-by-time too — expiry is a
    // timestamp, not a status) carry a phone number for no live purpose.
    if (invite.status === "pending") return null;
    return {...marker, displayName: null, phoneE164: null};
  }
  case "programStaffGrants":
    return {...marker, displayName: null, phoneLastFour: null};
  case "programTravelParties":
    return {...marker, label: `Party ${shortId(docId)}`};
  case "programHotels":
    return {...marker, receptionContact: null, notes: null};
  case "programRoomBlocks":
    return {...marker, label: `Block ${shortId(docId)}`, notes: null};
  case "events": {
    const fn = programFunctionOf(data);
    return programFunctionUpdate({venueNotes: null, anonymizedAt: now},
      nextRevision(fn?.revision ?? 0, now), now);
  }
  case "transportTrips":
    return {...marker, notes: null};
  default:
    throw new HttpsError("internal", "Unknown retention collection.");
  }
}

export type AnonymizeOutcome =
  "completed" | "running" | "skipped" | "failed";

/** Runs one program's identity scrub. Phases are journaled on the
 *  programRetentionRuns doc so a crashed or budget-capped invocation resumes
 *  at the last committed cursor; per-doc `anonymizedAt` markers keep repeats
 *  idempotent. Returns "running" when work remains for a later pass. */
export async function anonymizeProgram(
  db: FirebaseFirestore.Firestore,
  programId: string,
  deps: RetentionDeps,
  deadlineMillis: number,
): Promise<AnonymizeOutcome> {
  const programRef = db.collection("organizerPrograms").doc(programId);
  const runRef = db.collection("programRetentionRuns").doc(programId);
  const leaseToken = randomUUID();
  const claimed = await db.runTransaction(async (tx) => {
    const [programSnap, runSnap] = await Promise.all([
      tx.get(programRef), tx.get(runRef)]);
    if (!programSnap.exists) return null;
    const program = programSnap.data() as OrganizerProgramDocument;
    if (program.status !== "archived" || program.anonymizedAt) {
      return null;
    }
    const now = deps.now();
    // The stored clock was set at archive time. A programme archived under a
    // shorter earlier policy is held to the current grace: its clock moves
    // out instead of the scrub running early.
    const policyDueMillis = program.archivedAt ?
      program.archivedAt.toMillis() + archiveGraceMillis : 0;
    const storedDueMillis = program.anonymizeAt?.toMillis() ?? 0;
    if (policyDueMillis > storedDueMillis &&
        policyDueMillis > now.toMillis()) {
      tx.update(programRef, {
        anonymizeAt: admin.firestore.Timestamp.fromMillis(policyDueMillis),
        updatedAt: now,
        revision: nextRevision(program.revision, now),
      });
      return null;
    }
    if (storedDueMillis > now.toMillis()) {
      return null; // Archived but still inside the grace window.
    }
    const run = runSnap.data() as ProgramRetentionRunDocument | undefined;
    const leaseHeldByOther = run && run.status === "running" &&
      (run.leaseUntil ? staffTimestampMillis(run.leaseUntil) : 0) >
        now.toMillis() && run.leaseToken !== leaseToken;
    if (leaseHeldByOther) return null;
    const phases: RetentionRunPhase[] = retentionCollections.map(
      (collection) => ({
        ...(run?.phases?.find((phase) => phase.collection === collection) ??
          {collection, processed: 0, cursor: null}),
        collection,
      }));
    const document: ProgramRetentionRunDocument = {
      programId,
      organizerId: program.organizerId,
      status: "running",
      phases,
      startedAt: run?.startedAt ?? now,
      updatedAt: now,
      completedAt: run?.completedAt ?? null,
      leaseUntil: admin.firestore.Timestamp.fromMillis(
        now.toMillis() + retentionRunLeaseMillis),
      leaseToken,
      error: null,
      revision: nextRevision(run?.revision ?? 0, now),
    };
    tx.set(runRef, document);
    return {program, document};
  });
  if (!claimed) return "skipped";

  const runDoc = {...claimed.document,
    phases: claimed.document.phases.map((phase) => ({...phase}))};
  // Read when the first live subscription turns up, whatever the policy.
  let flightApiKey: string | null | undefined;
  let warnedProvider = false;

  const persistRun = async (extra?: Record<string, unknown>) => {
    await runRef.set({...runDoc, updatedAt: deps.now(), ...extra},
      {merge: false});
  };

  try {
    for (const collection of retentionCollections) {
      const entry = runDoc.phases.find(
        (phase) => phase.collection === collection)!;
      if (entry.completedAtMillis) continue;
      const pageLimit = deps.pageLimit ?? retentionPageLimit;
      let cursor: string | null = entry.cursor;
      for (;;) {
        let query: FirebaseFirestore.Query = db.collection(collection)
          .where("programId", "==", programId)
          .orderBy(FieldPath.documentId())
          .limit(pageLimit);
        if (cursor) query = query.startAfter(cursor);
        const snap = await query.get();
        if (snap.empty) break;
        const batch = db.batch();
        let pending = 0;
        for (const doc of snap.docs) {
          const data = doc.data();
          if (["workspaceFieldAssertions", "workspaceFieldDecisions",
            "workspaceMembershipAssertions", "workspaceMembershipDecisions"]
            .includes(collection) &&
              (data.workspaceRef?.kind !== "program" ||
                data.workspaceRef.id !== programId ||
                data.organizerId !== claimed.program.organizerId)) {
            throw new HttpsError("failed-precondition",
              "Field assertion retention scope needs reconciliation.");
          }
          if (["programLodgingProposals", "programLodgingWorkflows",
            "programLodgingReceipts", "programLodgingSourceVersions",
            "programLodgingConfigs"]
            .includes(collection) &&
              (data.organizerId !== claimed.program.organizerId ||
                (collection === "programLodgingProposals" &&
                  (data.proposal?.scope?.programId !== programId ||
                    data.proposal.scope.organizerId !==
                      claimed.program.organizerId)))) {
            throw new HttpsError("failed-precondition",
              "Lodging retention scope needs reconciliation.");
          }
          // Idempotent re-entry.
          if (data.anonymizedAt || data.programDetails?.anonymizedAt) continue;
          if (collection === "programTravelLegs") {
            const leg = data as ProgramTravelLegDocument;
            if (leg.flightAlertSubscriptionId) {
              flightApiKey ??= await deps.loadFlightApiKey();
              if (flightApiKey) {
                // Delete before scrubbing the id: a transport error keeps the
                // leg unmarked so the next pass retries against evidence.
                await deps.deleteFlightSubscription({
                  subscriptionId: leg.flightAlertSubscriptionId,
                  apiKey: flightApiKey,
                  fetchImpl: deps.fetchImpl,
                });
              } else if (!warnedProvider) {
                logger.warn("Flight provider unconfigured; scrubbing " +
                  "subscription ids without a remote delete", {programId});
                warnedProvider = true;
              }
            }
          }
          const fields = retentionScrub(
            collection, doc.id, data, deps.now());
          if (fields === null) {
            batch.delete(doc.ref);
          } else {
            batch.update(doc.ref, fields);
          }
          if (collection === "programStaffGrants" && fields !== null) {
            // The staff list row carries the same name and phone digits;
            // it is scrubbed in the same commit as its grant (no trigger).
            stageAnonymizedStaffView(batch, db, claimed.program, programId,
              {...data, ...fields} as ProgramStaffGrantDocument,
              deps.now().toMillis());
          }
          pending += 1;
        }
        const lastId = snap.docs[snap.docs.length - 1].id;
        cursor = lastId;
        entry.cursor = lastId;
        entry.processed += pending;
        batch.set(runRef, {...runDoc, updatedAt: deps.now()},
          {merge: false});
        await batch.commit();
        if (snap.size < pageLimit) break;
        if (deps.now().toMillis() >= deadlineMillis) {
          runDoc.leaseUntil = null;
          runDoc.leaseToken = null;
          await persistRun();
          return "running";
        }
      }
      entry.completedAtMillis = deps.now().toMillis();
      entry.cursor = null;
      await persistRun();
    }
    // Private files last: every record that pointed at them is gone, and a
    // failure here leaves the run unfinished so the next pass retries.
    await deps.deleteProgramFiles(programId);
    // Final transaction: mark the program scrubbed and close the journal.
    await db.runTransaction(async (tx) => {
      const programSnap = await tx.get(programRef);
      const program = programSnap.data() as
        OrganizerProgramDocument | undefined;
      if (!program || program.status !== "archived" || program.anonymizedAt) {
        return;
      }
      const now = deps.now();
      tx.update(programRef, {anonymizedAt: now, updatedAt: now});
      runDoc.status = "completed";
      tx.set(runRef, {...runDoc, status: "completed",
        updatedAt: now, completedAt: now, leaseUntil: null,
        leaseToken: null, revision: nextRevision(runDoc.revision, now)},
      {merge: false});
    });
    return "completed";
  } catch (error) {
    runDoc.status = "failed";
    runDoc.error = error instanceof Error ? error.message : String(error);
    runDoc.leaseUntil = null;
    runDoc.leaseToken = null;
    try {
      await persistRun();
    } catch (persistError) {
      logger.warn("Retention run failed to journal its failure",
        {programId, persistError});
    }
    logger.warn("Program anonymization pass failed",
      {programId, error: runDoc.error});
    return "failed";
  }
}

/** Daily sweep: anonymize archived programs whose grace window closed.
 *  Oldest deadlines first; each run re-leases idempotently so a timed-out
 *  day resumes the same cursor the next day. */
export async function anonymizeDuePrograms(
  db: FirebaseFirestore.Firestore,
  deps: RetentionDeps,
  options?: {now?: FirebaseFirestore.Timestamp; limit?: number;
    deadlineMillis?: number}
): Promise<{scanned: number; completed: number; running: number;
  failed: number; skipped: number}> {
  const now = options?.now ?? deps.now();
  const deadline = options?.deadlineMillis ??
    now.toMillis() + sweepDeadlineMillis;
  const snap = await db.collection("organizerPrograms")
    .where("status", "==", "archived")
    .where("anonymizeAt", "<=", now)
    .orderBy("anonymizeAt")
    .limit(options?.limit ?? sweepProgramLimit)
    .get();
  const summary = {scanned: snap.size, completed: 0, running: 0,
    failed: 0, skipped: 0};
  for (const doc of snap.docs) {
    if (deps.now().toMillis() >= deadline) {
      summary.skipped += snap.size -
        (summary.completed + summary.running + summary.failed +
          summary.skipped);
      break;
    }
    const outcome = await anonymizeProgram(db, doc.id, deps, deadline);
    if (outcome === "completed") summary.completed += 1;
    else if (outcome === "running") summary.running += 1;
    else if (outcome === "failed") summary.failed += 1;
    else summary.skipped += 1;
  }
  return summary;
}

export const archiveProgram = callableWithLimits(
  {timeoutSeconds: 60, maxInstances: 20},
  {
    name: "archiveProgram",
    policy: programManagers,
    input: validateArchiveProgramCallablePayload,
    handler: (request) => archiveProgramHandler(request),
  },
);
export const unarchiveProgram = callableWithLimits(
  {timeoutSeconds: 60, maxInstances: 20},
  {
    name: "unarchiveProgram",
    policy: programManagers,
    input: validateUnarchiveProgramCallablePayload,
    handler: (request) => unarchiveProgramHandler(request),
  },
);
export const anonymizeDueProgramsSweep = onSchedule(
  {
    schedule: "every day 03:15",
    timeoutSeconds: 540,
    maxInstances: 1,
    timeZone: "Asia/Kolkata",
  },
  async () => {
    const startedAtMillis = Date.now();
    // Its own trouble never holds up the archive clean-up below.
    try {
      const idDeps = {db: admin.firestore(),
        bucket: admin.storage().bucket(), now: defaultRetentionDeps.now};
      const guestIds = await deleteDueGuestIds({
        ...idDeps,
        deadlineMillis: startedAtMillis + guestIdDeadlineMillis,
      });
      if (guestIds.deleted + guestIds.failed > 0) {
        logger.info("Guest ID deletion completed", guestIds);
      }
      await deleteUnsentGuestIdFiles(idDeps);
    } catch (error) {
      logger.error("Guest ID deletion did not run", error);
    }
    try {
      const asked = await askExistingProgramsToConfirm(admin.firestore(),
        defaultRetentionDeps.now);
      if (asked > 0) logger.info("Programs now ask their host", {asked});
    } catch (error) {
      logger.error("Programs could not start asking their host", {error});
    }
    const summary = await anonymizeDuePrograms(
      admin.firestore(), defaultRetentionDeps,
      {deadlineMillis: startedAtMillis + sweepDeadlineMillis});
    if (summary.scanned > 0) {
      logger.info("Program retention sweep completed", summary);
    }
  }
);

function normalizeRetentionPayload(value: unknown): unknown {
  if (!value || typeof value !== "object" || Array.isArray(value)) {
    return value;
  }
  const input = {...(value as Record<string, unknown>)};
  if (typeof input.programId === "string") {
    input.programId = input.programId.trim();
  }
  return input;
}
