import * as admin from "firebase-admin";
import {createHash} from "node:crypto";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../../platform/access/auth";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import {
  nextRevision,
  requireProgramAccess,
  requireProgramMutable,
} from "../../../platform/access/programAuthority";
import type {
  ProgramDoorJournalDocument,
  ProgramFunctionGuestDocument,
  ProgramGuestDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import type {CreateProgramWalkInCallablePayload} from
  "../../../platform/generated/createProgramWalkInCallablePayload";
import type {ProgramMutationCallableResponse} from
  "../../../platform/generated/programMutationCallableResponse";
import {
  validateCreateProgramWalkInCallablePayload,
} from
  "../../../platform/generated/validators/createProgramWalkInInput";
import {journalIdFor} from "./journalPlan";
import {requireDoorAuthority} from "./recordProgramDoorJournal";
import {programTeam} from "../../../platform/callables/policies";
import {callableWithLimits} from "../../../platform/callables/callable";
import {programFunctionOf, type ProgramFunction} from
  "../../../platform/records/programEvents";
import {updateProgramEvent} from "../../events/programEventWrites";

const WALK_IN_ID_PREFIX = "walkin_";

export interface DoorViewDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
  now: () => FirebaseFirestore.Timestamp;
}

const defaultDeps: DoorViewDeps = {
  firestore: () => admin.firestore(),
  checkRateLimit,
  now: () => admin.firestore.Timestamp.now(),
};

const joinKey = (functionId: string, guestId: string) =>
  `${functionId}_${guestId}`;

/** Deterministic guest id for a walk-in; same inputs replay, never merge. */
const walkInGuestId = (
  programId: string,
  functionId: string,
  clientOperationId: string,
) =>
  WALK_IN_ID_PREFIX +
  createHash("sha256")
    .update(`${programId}|${functionId}|${clientOperationId}`)
    .digest("hex")
    .slice(0, 48);

async function loadFunction(
  db: FirebaseFirestore.Firestore,
  programId: string,
  functionId: string,
): Promise<ProgramFunction> {
  const snap = await db.collection("events").doc(functionId).get();
  const fn = programFunctionOf(snap.data());
  if (!fn) {
    throw new HttpsError("not-found",
      "We couldn't find that function. It may have been removed.");
  }
  if (fn.programId !== programId) {
    throw new HttpsError(
      "not-found", "We couldn't find that function. It may have been removed.");
  }
  return fn;
}

/**
 * Create a walk-in guest and check them in through the durable journal in
 * one transaction. The guest id derives from the clientOperationId, so a
 * retried call replays with alreadyApplied instead of double-creating.
 */
export async function createProgramWalkInHandler(
  request: CallableRequest<unknown>,
  deps: DoorViewDeps = defaultDeps,
): Promise<ProgramMutationCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<CreateProgramWalkInCallablePayload>(
    request, validateCreateProgramWalkInCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "createProgramWalkIn", {
    maxRequests: 60, windowMs: 60 * 1000,
  });
  const access = await requireProgramAccess({
    db, programId: data.programId, actorUid, now: deps.now(),
  });
  const fn = await loadFunction(db, data.programId, data.functionId);
  requireProgramMutable(access.program);
  requireDoorAuthority(access, data.functionId);
  if (fn.status === "cancelled") {
    throw new HttpsError("failed-precondition",
      "This function was canceled, so you can't add walk-ins.");
  }
  if (fn.checkInEnabled === false) {
    throw new HttpsError("failed-precondition",
      "Check-in is disabled for this function.");
  }
  const now = deps.now();
  const guestId = walkInGuestId(
    data.programId, data.functionId, data.clientOperationId);
  const guestRef = db.collection("programGuests").doc(guestId);

  return db.runTransaction(async (tx) => {
    const [guestSnap, checkedInSnap] = await Promise.all([
      tx.get(guestRef),
      // firestore-index: programFunctionGuests(functionId:ASCENDING,attendanceStatus:ASCENDING)
      tx.get(db.collection("programFunctionGuests")
        .where("functionId", "==", data.functionId)
        .where("attendanceStatus", "==", "checkedIn")),
    ]);
    if (guestSnap.exists) {
      const existing = guestSnap.data() as ProgramGuestDocument;
      if (existing.programId !== data.programId) {
        throw new HttpsError("not-found",
          "We couldn't find that guest. They may have been removed.");
      }
      return {
        entityId: guestId,
        revision: existing.revision,
        alreadyApplied: true,
      };
    }

    const journalId = journalIdFor({
      scope: {kind: "program", id: data.programId},
      functionId: data.functionId,
      guestId,
      action: "walkInCreate",
      occurredAtMillis: data.occurredAtMillis,
      actorUid,
    });
    const journalRef = db.collection("programDoorJournal").doc(journalId);
    const journalSnap = await tx.get(journalRef);
    if (journalSnap.exists) {
      return {
        entityId: guestId,
        revision: 0,
        alreadyApplied: true,
      };
    }

    const guestDoc: ProgramGuestDocument = {
      programId: data.programId,
      organizerId: fn.organizerId,
      displayName: data.displayName,
      householdId: null,
      contactId: null,
      phoneE164: null,
      email: null,
      externalReference: null,
      groupIds: [],
      invitationStatus: "notInvited",
      rsvpStatus: "pending",
      source: "manual",
      createdAt: now,
      updatedAt: now,
      revision: 1,
    };
    tx.set(guestRef, guestDoc);

    const partySize = data.partySize ?? null;
    tx.create(db.collection("programFunctionGuests")
      .doc(joinKey(data.functionId, guestId)), {
      programId: data.programId,
      organizerId: fn.organizerId,
      functionId: data.functionId,
      guestId,
      invited: false,
      rsvpStatus: "pending",
      attendanceStatus: "checkedIn",
      partySize,
      respondedAt: null,
      responseNote: null,
      responseSource: "staff",
      recordedByUid: actorUid,
      createdAt: now,
      updatedAt: now,
      revision: 1,
    });

    tx.create(journalRef, {
      programId: data.programId,
      organizerId: fn.organizerId,
      functionId: data.functionId,
      guestId,
      actorUid,
      action: "walkInCreate",
      occurredAtMillis: data.occurredAtMillis,
      deviceId: data.deviceId ?? null,
      partySize,
      note: data.note ?? null,
      createdAt: now,
      updatedAt: now,
      revision: 1,
    } satisfies Partial<ProgramDoorJournalDocument>);

    let checkedInHeads = partySize ?? 1;
    for (const snap of checkedInSnap.docs) {
      const row = snap.data() as ProgramFunctionGuestDocument;
      if (row.programId !== data.programId) continue;
      checkedInHeads += row.partySize ?? 1;
    }
    updateProgramEvent(tx, db, data.functionId, {
      patch: {checkedInCount: checkedInHeads},
      revision: nextRevision(fn.revision, now), now});

    return {entityId: guestId, revision: 1, alreadyApplied: false};
  });
}

export const createProgramWalkIn = callableWithLimits(
  {timeoutSeconds: 60, maxInstances: 20},
  {
    name: "createProgramWalkIn",
    policy: programTeam,
    input: validateCreateProgramWalkInCallablePayload,
    handler: (request) => createProgramWalkInHandler(request),
  },
);
