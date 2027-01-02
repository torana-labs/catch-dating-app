/* firestore-index: programFunctionGuests (
  functionId:ASCENDING,
  attendanceStatus:ASCENDING
) */
import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../../platform/access/auth";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import {
  dutyAssignments,
  dutyCoversFunction,
  nextRevision,
  requireProgramAccess,
  requireProgramMutable,
  type ProgramAccess,
} from "../../../platform/access/programAuthority";
import type {
  ProgramDoorJournalDocument,
  ProgramFunctionGuestDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import type {RecordProgramDoorJournalCallablePayload} from
  "../../../platform/generated/recordProgramDoorJournalCallablePayload";
import type {RecordProgramDoorJournalCallableResponse} from
  "../../../platform/generated/recordProgramDoorJournalCallableResponse";
import {
  validateRecordProgramDoorJournalCallablePayload,
} from
  "../../../platform/generated/validators/recordProgramDoorJournalInput";
import {
  journalIdFor,
  planJournalWrite,
  type JournalExisting,
  type JournalRequest,
} from "./journalPlan";
import {checkInParty, noShowParty, resizeParty, undoParty, type PartyState}
  from "./partyExpectation";
import {programTeam} from "../../../platform/callables/policies";
import {callableWithLimits} from "../../../platform/callables/callable";
import {programFunctionOf, type ProgramFunction} from
  "../../../platform/records/programEvents";
import {updateProgramEvent} from "../../events/programEventWrites";

interface DoorJournalDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
  now: () => FirebaseFirestore.Timestamp;
}

const defaultDeps: DoorJournalDeps = {
  firestore: () => admin.firestore(),
  checkRateLimit,
  now: () => admin.firestore.Timestamp.now(),
};

const joinKey = (functionId: string, guestId: string) =>
  `${functionId}_${guestId}`;

// Managers and programCoordinators are unrestricted; otherwise a
// functionCheckIn or functionLead assignment must cover the function.
// dutyAssignments already folds coordinator into every duty query.
export function requireDoorAuthority(access: ProgramAccess,
  functionId: string): void {
  if (access.role === "manager") return;
  const covering =
    dutyCoversFunction(dutyAssignments(access, "functionCheckIn"),
      functionId) ||
    dutyCoversFunction(dutyAssignments(access, "functionLead"),
      functionId);
  if (!covering) {
    throw new HttpsError("permission-denied",
      "This account lacks function check-in authority for this " +
      "function.");
  }
}

/**
 * Whether the door takes a guest who has no join row yet, as the door list
 * does (programDoorRow): where everyone is invited, every guest of the
 * programme is on the list, also one who never answered.
 */
export function invitedWithoutRow(fn: ProgramFunction,
  guest: FirebaseFirestore.DocumentData | undefined): boolean {
  return fn.invitationMode === "allGuests" &&
    guest?.programId === fn.programId;
}

const headsOf = (state: PartyState | null) =>
  state?.attendanceStatus === "checkedIn" ? state.partySize ?? 1 : 0;

export async function recordProgramDoorJournalHandler(
  request: CallableRequest<unknown>,
  deps: DoorJournalDeps = defaultDeps,
): Promise<RecordProgramDoorJournalCallableResponse> {
  const actorUid = requireAuth(request);
  const data =
    validateCallableWithAjv<RecordProgramDoorJournalCallablePayload>(
      request, validateRecordProgramDoorJournalCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "recordProgramDoorJournal", {
    maxRequests: 60, windowMs: 60 * 1000,
  });
  const access = await requireProgramAccess({
    db, programId: data.programId, actorUid, now: deps.now(),
  });
  requireProgramMutable(access.program);
  requireDoorAuthority(access, data.functionId);
  const now = deps.now();
  type Response =
    RecordProgramDoorJournalCallableResponse;
  type Result = Response["results"][number];
  return db.runTransaction(async (tx) => {
    const functionRef = db.collection("events")
      .doc(data.functionId);
    const guestIds = [...new Set(
      data.operations.map((op) => op.guestId))];
    const journalIds = data.operations.map((op) =>
      journalIdFor({
        scope: {kind: "program", id: data.programId},
        functionId: data.functionId,
        guestId: op.guestId,
        action: op.action,
        occurredAtMillis: op.occurredAtMillis,
        actorUid,
      }));
    const [functionSnap, journalSnaps, rowSnaps, checkedInSnap] =
      await Promise.all([
        tx.get(functionRef),
        Promise.all(journalIds.map((id) =>
          tx.get(db.collection("programDoorJournal").doc(id)))),
        Promise.all(guestIds.map((guestId) =>
          tx.get(db.collection("programFunctionGuests")
            .doc(joinKey(data.functionId, guestId))))),
        tx.get(db.collection("programFunctionGuests")
          .where("functionId", "==", data.functionId)
          .where("attendanceStatus", "==", "checkedIn")),
      ]);
    const fn = programFunctionOf(functionSnap.data());
    if (!fn) {
      throw new HttpsError("not-found", "Function not found.");
    }
    if (fn.programId !== data.programId) {
      throw new HttpsError("not-found",
        "Function not found in this program.");
    }
    if (fn.status === "cancelled") {
      throw new HttpsError("failed-precondition",
        "This function was canceled, so you can't check anyone in.");
    }
    const existingJournalIds = new Set<string>();
    for (const snap of journalSnaps) {
      if (snap.exists) existingJournalIds.add(snap.id);
    }
    // Document ids are authoritative; field values are payload.
    const states = new Map<string, PartyState>();
    const rowDocs = new Map<string,
      ProgramFunctionGuestDocument>();
    for (const [index, snap] of rowSnaps.entries()) {
      if (!snap.exists) continue;
      const row = snap.data() as ProgramFunctionGuestDocument;
      if (row.programId !== data.programId) continue;
      const guestId = guestIds[index];
      rowDocs.set(guestId, row);
      states.set(guestId, {
        attendanceStatus: row.attendanceStatus,
        partySize: row.partySize ?? null,
        doorParty: row.doorParty ?? null,
      });
    }
    // A guest without a row must name a real programGuests record: where
    // everyone is invited they are expected, elsewhere only walkInCreate may
    // write them. Listed guests need no lookup.
    const knownGuests = new Set<string>();
    const expectedGuests = new Set<string>();
    await Promise.all(guestIds.filter((id) => !rowDocs.has(id))
      .map(async (guestId) => {
        states.set(guestId, {
          attendanceStatus: "expected", partySize: null,
          doorParty: null,
        });
        const guest = (await tx.get(
          db.collection("programGuests").doc(guestId))).data();
        if (guest?.programId === data.programId) knownGuests.add(guestId);
        if (invitedWithoutRow(fn, guest)) expectedGuests.add(guestId);
      }));
    let checkedInHeads = 0;
    for (const doc of checkedInSnap.docs) {
      const row = doc.data() as ProgramFunctionGuestDocument;
      if (row.programId !== data.programId) continue;
      checkedInHeads += row.partySize ?? 1;
    }
    const results: Result[] = [];
    let appended = 0;
    let duplicates = 0;
    let rejected = 0;
    for (const [index, op] of data.operations.entries()) {
      const journalId = journalIds[index];
      const request: JournalRequest = {
        scope: {kind: "program", id: data.programId},
        functionId: data.functionId,
        guestId: op.guestId,
        actorUid,
        action: op.action,
        occurredAtMillis: op.occurredAtMillis,
        deviceId: op.deviceId ?? null,
        partySize: op.partySize ?? null,
        note: op.note ?? null,
      };
      const listed = rowDocs.has(op.guestId) ||
        expectedGuests.has(op.guestId);
      // A walk-in for an unlisted guest must still name a real
      // programGuests record in this program; staff create the guest
      // first, then check them in.
      if (op.action === "walkInCreate" && !listed &&
          !knownGuests.has(op.guestId)) {
        rejected++;
        results.push({
          guestId: op.guestId, action: op.action,
          outcome: "rejected", journalId: null,
          reason: "invalidTransition",
        });
        continue;
      }
      const existing: JournalExisting = {
        guest: listed ?
          {attendanceStatus: states.get(op.guestId)!.attendanceStatus,
            partySize: states.get(op.guestId)!.partySize,
            lastJournalId: null} : null,
        checkInEnabled: fn.checkInEnabled,
        journalIds: existingJournalIds,
      };
      let plan;
      try {
        plan = planJournalWrite(existing, request);
      } catch {
        rejected++;
        results.push({
          guestId: op.guestId, action: op.action,
          outcome: "rejected", journalId: null,
          reason: "invalidTransition",
        });
        continue;
      }
      if (plan.kind === "reject") {
        if (plan.reason === "duplicateJournalId") {
          duplicates++;
          results.push({
            guestId: op.guestId, action: op.action,
            outcome: "duplicate", journalId, reason: plan.reason,
          });
        } else {
          rejected++;
          results.push({
            guestId: op.guestId, action: op.action,
            outcome: "rejected", journalId: null, reason: plan.reason,
          });
        }
        continue;
      }
      const entry = plan.entry;
      const previousHeads = listed ? headsOf(states.get(op.guestId)!) : 0;
      const journalDoc: ProgramDoorJournalDocument = {
        programId: data.programId,
        organizerId: fn.organizerId,
        functionId: data.functionId,
        guestId: op.guestId,
        actorUid,
        action: entry.action,
        occurredAtMillis: entry.occurredAtMillis,
        deviceId: entry.deviceId,
        partySize: entry.partySize,
        note: entry.note,
        createdAt: now,
        updatedAt: now,
        revision: 1,
      };
      tx.create(
        db.collection("programDoorJournal").doc(entry.journalId),
        journalDoc);
      const row = rowDocs.get(op.guestId);
      const promised = row?.invited === true && row.rsvpStatus === "attending";
      let state = states.get(op.guestId)!;
      switch (entry.action) {
      case "checkIn":
        state = checkInParty(state, entry.occurredAtMillis);
        break;
      case "walkInCreate":
        state = {attendanceStatus: "checkedIn", doorParty: null,
          partySize: entry.partySize ?? state.partySize};
        break;
      case "undoCheckIn":
        state = undoParty(state);
        break;
      case "markNoShow":
        state = noShowParty(state, entry.occurredAtMillis);
        break;
      case "partySizeAdjust":
        if (entry.partySize !== null) {
          state = resizeParty(state, entry.partySize, entry.occurredAtMillis,
            promised);
        }
        break;
      }
      states.set(op.guestId, state);
      const rowRef = db.collection("programFunctionGuests")
        .doc(joinKey(data.functionId, op.guestId));
      if (row) {
        tx.update(rowRef, {
          attendanceStatus: state.attendanceStatus,
          partySize: state.partySize,
          doorParty: state.doorParty,
          updatedAt: now,
          revision: nextRevision(row.revision, now),
        });
      } else {
        const created: ProgramFunctionGuestDocument = {
          programId: data.programId,
          organizerId: fn.organizerId,
          functionId: data.functionId,
          guestId: op.guestId,
          // Only a walk-in reaches here without being on the list.
          invited: expectedGuests.has(op.guestId),
          rsvpStatus: "pending",
          attendanceStatus: state.attendanceStatus,
          partySize: state.partySize,
          respondedAt: null,
          responseNote: null,
          createdAt: now,
          updatedAt: now,
          revision: 1,
        };
        tx.create(rowRef, created);
        rowDocs.set(op.guestId, created);
      }
      checkedInHeads += headsOf(state) - previousHeads;
      existingJournalIds.add(entry.journalId);
      appended++;
      results.push({
        guestId: op.guestId, action: op.action,
        outcome: "appended", journalId: entry.journalId, reason: null,
      });
    }
    let revision = fn.revision;
    if (appended > 0) {
      revision = nextRevision(fn.revision, now);
      updateProgramEvent(tx, db, data.functionId,
        {patch: {checkedInCount: checkedInHeads}, revision, now});
    }
    return {
      entityId: data.functionId,
      revision,
      results,
      appendedCount: appended,
      duplicateCount: duplicates,
      rejectedCount: rejected,
      alreadyApplied: appended === 0 && rejected === 0,
    };
  });
}

export const recordProgramDoorJournal = callableWithLimits(
  {timeoutSeconds: 60, maxInstances: 20},
  {
    name: "recordProgramDoorJournal",
    policy: programTeam,
    input: validateRecordProgramDoorJournalCallablePayload,
    handler: (request) => recordProgramDoorJournalHandler(request),
  },
);
