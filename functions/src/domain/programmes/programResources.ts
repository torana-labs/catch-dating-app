/* firestore-index: transportVendors (
  organizerId:ASCENDING,
  active:ASCENDING
) */
/* firestore-index: transportVendors (
  organizerId:ASCENDING,
  active:ASCENDING,
  programIds:CONTAINS
) */
import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {logger} from "firebase-functions";
import {requireAuth} from "../../platform/access/auth";
import {replanProgramMoments} from "../messaging/moments/momentRunner";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {requireOrganizerManager} from "../../platform/access/organizerManagerAuthority";
import {
  assertRevision,
  nextRevision,
  requireProgramAccess,
  requireProgramMutable,
  requireProgramDuty,
} from "../../platform/access/programAuthority";
import type {
  EventDocument,
  OrganizerProgramDocument,
  ProgramHotelDocument,
  ProgramPickupPointDocument,
  TransportVendorDocument,
} from "../../platform/generated/firestoreAdminTypes";
import type {UpsertProgramFunctionCallablePayload} from
  "../../platform/generated/upsertProgramFunctionCallablePayload";
import type {UpsertProgramPickupPointCallablePayload} from
  "../../platform/generated/upsertProgramPickupPointCallablePayload";
import type {UpsertProgramHotelCallablePayload} from
  "../../platform/generated/upsertProgramHotelCallablePayload";
import type {UpsertTransportVendorCallablePayload} from
  "../../platform/generated/upsertTransportVendorCallablePayload";
import type {ProgramMutationCallableResponse} from
  "../../platform/generated/programMutationCallableResponse";
import {
  validateUpsertProgramFunctionCallablePayload,
} from "../../platform/generated/validators/upsertProgramFunctionInput";
import {
  validateUpsertProgramPickupPointCallablePayload,
} from "../../platform/generated/validators/upsertProgramPickupPointInput";
import {
  validateUpsertProgramHotelCallablePayload,
} from "../../platform/generated/validators/upsertProgramHotelInput";
import {
  validateUpsertTransportVendorCallablePayload,
} from "../../platform/generated/validators/upsertTransportVendorInput";
import {organizerManagers, programTeam} from "../../platform/callables/policies";
import {callableWithLimits} from "../../platform/callables/callable";
import {programSaveOnce, type SaveOnce} from "./programSaveOnce";
import {programFunctionEvent, programFunctionOf, type ProgramFunction} from
  "../../platform/records/programEvents";
import {errorFacts} from "../../platform/callables/errorFacts";

interface ResourceDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
  now: () => FirebaseFirestore.Timestamp;
}

const defaultDeps: ResourceDeps = {
  firestore: () => admin.firestore(),
  checkRateLimit,
  now: () => admin.firestore.Timestamp.now(),
};

const resourceCallableLimits = {timeoutSeconds: 60, maxInstances: 20};

export async function upsertProgramFunctionHandler(
  request: CallableRequest<unknown>,
  deps: ResourceDeps = defaultDeps
): Promise<ProgramMutationCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<UpsertProgramFunctionCallablePayload>(
    request, validateUpsertProgramFunctionCallablePayload, normalizePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "upsertProgramFunction", {
    maxRequests: 60, windowMs: 60 * 1000,
  });
  if (data.endsAtMillis <= data.startsAtMillis) {
    throw new HttpsError(
      "invalid-argument", "Function end must be after its start.");
  }
  const once = programSaveOnce({db, command: "upsertProgramFunction", actorUid,
    data, existingId: data.functionId, now: deps.now});
  const ref = data.functionId ?
    db.collection("events").doc(data.functionId) :
    db.collection("events").doc();
  const result = await runUpsert(db, ref, data.expectedRevision,
    data.programId, actorUid, deps, (existing, now, program) => {
      const doc = programFunctionOf(existing);
      // Only a server-made id may name a function: an id that isn't stored
      // here belongs to a deleted function or to something else.
      if (data.functionId && !doc) {
        throw new HttpsError("not-found", "Function not found.");
      }
      // Keep what the form doesn't send, and what it never edits: the
      // invitation mode and the counts.
      const fn: ProgramFunction = {
        invitationMode: doc?.invitationMode ?? "allGuests",
        expectedCount: doc?.expectedCount ?? null,
        checkedInCount: doc?.checkedInCount ?? null,
        anonymizedAt: doc?.anonymizedAt ?? null,
        programId: data.programId,
        organizerId: program.organizerId,
        name: data.name,
        startsAt:
          admin.firestore.Timestamp.fromMillis(data.startsAtMillis),
        endsAt: admin.firestore.Timestamp.fromMillis(data.endsAtMillis),
        venueName: data.venueName,
        venueNotes: data.venueNotes === undefined ?
          doc?.venueNotes ?? null : data.venueNotes,
        venueLocation: data.venueLocation === undefined ?
          doc?.venueLocation ?? null : data.venueLocation,
        dressCode: data.dressCode === undefined ?
          doc?.dressCode ?? null : data.dressCode,
        instructions: data.instructions === undefined ?
          doc?.instructions ?? null : data.instructions,
        checkInEnabled: data.checkInEnabled ?? doc?.checkInEnabled ?? true,
        status: data.status ?? doc?.status ?? "scheduled",
        createdAt: doc?.createdAt ?? now,
        updatedAt: now,
        revision: nextRevision(doc?.revision, now),
      };
      return {document: programFunctionEvent(fn, program.timezone,
        existing as EventDocument | undefined), revision: fn.revision};
    }, (existing) => programFunctionOf(existing)?.revision, once);
  // Function times/status move every anchored occurrence — replan the
  // program's armed moments inline. Bounded; the sweep converges the rest.
  try {
    const {capped} = await replanProgramMoments(
      db, data.programId, deps.now().toMillis());
    if (capped) {
      logger.warn("Function-upsert replan hit the inline bound",
        {programId: data.programId, functionId: result.entityId});
    }
  } catch (error) {
    logger.warn("Function-upsert replan deferred to sweep",
      {programId: data.programId, functionId: result.entityId,
        error: errorFacts(error)});
  }
  return result;
}

export async function upsertProgramPickupPointHandler(
  request: CallableRequest<unknown>,
  deps: ResourceDeps = defaultDeps
): Promise<ProgramMutationCallableResponse> {
  const actorUid = requireAuth(request);
  const data =
    validateCallableWithAjv<UpsertProgramPickupPointCallablePayload>(
      request, validateUpsertProgramPickupPointCallablePayload,
      normalizePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "upsertProgramPickupPoint", {
    maxRequests: 60, windowMs: 60 * 1000,
  });
  const once = programSaveOnce({db, command: "upsertProgramPickupPoint", actorUid,
    data, existingId: data.pickupPointId, now: deps.now});
  const ref = data.pickupPointId ?
    db.collection("programPickupPoints").doc(data.pickupPointId) :
    db.collection("programPickupPoints").doc();
  return runUpsert(db, ref, data.expectedRevision,
    data.programId, actorUid, deps, (existing, now, {organizerId}) => {
      const doc = existing as ProgramPickupPointDocument | undefined;
      const document: ProgramPickupPointDocument = {
        programId: data.programId,
        organizerId,
        kind: data.kind,
        label: data.label,
        iataCode: data.iataCode === undefined ?
          doc?.iataCode ?? null : data.iataCode,
        terminal: data.terminal === undefined ?
          doc?.terminal ?? null : data.terminal,
        meetingZone: data.meetingZone === undefined ?
          doc?.meetingZone ?? null : data.meetingZone,
        latitude: data.latitude === undefined ?
          doc?.latitude ?? null : data.latitude,
        longitude: data.longitude === undefined ?
          doc?.longitude ?? null : data.longitude,
        instructions: data.instructions === undefined ?
          doc?.instructions ?? null : data.instructions,
        active: data.active ?? doc?.active ?? true,
        createdAt: doc?.createdAt ?? now,
        updatedAt: now,
        revision: nextRevision(doc?.revision, now),
      };
      return {document, revision: document.revision};
    }, undefined, once);
}

export async function upsertProgramHotelHandler(
  request: CallableRequest<unknown>,
  deps: ResourceDeps = defaultDeps
): Promise<ProgramMutationCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<UpsertProgramHotelCallablePayload>(
    request, validateUpsertProgramHotelCallablePayload, normalizePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "upsertProgramHotel", {
    maxRequests: 60, windowMs: 60 * 1000,
  });
  const once = programSaveOnce({db, command: "upsertProgramHotel", actorUid,
    data, existingId: data.hotelId, now: deps.now});
  const ref = data.hotelId ?
    db.collection("programHotels").doc(data.hotelId) :
    db.collection("programHotels").doc();
  return runUpsert(db, ref, data.expectedRevision,
    data.programId, actorUid, deps, (existing, now, {organizerId}) => {
      const doc = existing as ProgramHotelDocument | undefined;
      const document: ProgramHotelDocument = {
        programId: data.programId,
        organizerId,
        name: data.name,
        address: data.address,
        latitude: data.latitude === undefined ?
          doc?.latitude ?? null : data.latitude,
        longitude: data.longitude === undefined ?
          doc?.longitude ?? null : data.longitude,
        receptionContact: data.receptionContact === undefined ?
          doc?.receptionContact ?? null : data.receptionContact,
        notes: data.notes === undefined ? doc?.notes ?? null : data.notes,
        active: data.active ?? doc?.active ?? true,
        createdAt: doc?.createdAt ?? now,
        updatedAt: now,
        revision: nextRevision(doc?.revision, now),
      };
      return {document, revision: document.revision};
    }, undefined, once);
}

/** Vendors are organizer-owned; program binding is explicit. */
export async function upsertTransportVendorHandler(
  request: CallableRequest<unknown>,
  deps: ResourceDeps = defaultDeps
): Promise<ProgramMutationCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<UpsertTransportVendorCallablePayload>(
    request, validateUpsertTransportVendorCallablePayload, normalizePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "upsertTransportVendor", {
    maxRequests: 60, windowMs: 60 * 1000,
  });
  const once = programSaveOnce({db, command: "upsertTransportVendor", actorUid,
    data, existingId: data.vendorId, now: deps.now});
  const ref = data.vendorId ?
    db.collection("transportVendors").doc(data.vendorId) :
    db.collection("transportVendors").doc();
  return db.runTransaction(async (tx) => {
    await requireOrganizerManager({
      db, organizerId: data.organizerId, actorUid, transaction: tx,
      need: "events",
    });
    const saved = await once.saved(tx);
    if (saved) return saved;
    const snap = await tx.get(ref);
    const existing = snap.data() as TransportVendorDocument | undefined;
    if (snap.exists && existing!.organizerId !== data.organizerId) {
      throw new HttpsError(
        "not-found", "Vendor not found for this organizer.");
    }
    if (!snap.exists && data.expectedRevision !== undefined) {
      throw new HttpsError("failed-precondition", "Vendor does not exist yet.");
    }
    assertRevision(existing?.revision ?? 0, data.expectedRevision);
    const programIds = data.programIds ??
      (existing ? existing.programIds : []);
    if (!Array.isArray(programIds) || programIds.length > 100 ||
        programIds.some((id) => typeof id !== "string" || !id) ||
        new Set(programIds).size !== programIds.length) {
      throw new HttpsError("failed-precondition",
        "This vendor’s programs couldn’t be read. Contact support.");
    }
    const programs = await Promise.all(programIds.map((programId) =>
      tx.get(db.collection("organizerPrograms").doc(programId))));
    for (const programSnap of programs) {
      const program = programSnap.data() as OrganizerProgramDocument |
        undefined;
      if (!program || program.organizerId !== data.organizerId) {
        throw new HttpsError("invalid-argument",
          "Every vendor program must belong to this organizer.");
      }
    }
    const now = deps.now();
    const document: TransportVendorDocument = {
      organizerId: data.organizerId,
      name: data.name,
      contactName: data.contactName === undefined ?
        existing?.contactName ?? null : data.contactName,
      phoneE164: data.phoneE164 === undefined ?
        existing?.phoneE164 ?? null : data.phoneE164,
      programIds,
      active: data.active ?? existing?.active ?? true,
      notes: data.notes === undefined ? existing?.notes ?? null : data.notes,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
      revision: nextRevision(existing?.revision, now),
    };
    tx.set(ref, document);
    once.remember(tx, {entityId: ref.id, revision: document.revision});
    return {entityId: ref.id, revision: document.revision,
      alreadyApplied: false};
  });
}

async function runUpsert(
  db: FirebaseFirestore.Firestore,
  ref: FirebaseFirestore.DocumentReference,
  expectedRevision: number | undefined,
  programId: string,
  actorUid: string,
  deps: ResourceDeps,
  build: (existing: FirebaseFirestore.DocumentData | undefined,
    now: FirebaseFirestore.Timestamp, program: OrganizerProgramDocument) =>
    {document: {programId?: string; organizerId: string}; revision: number},
  revisionOf = (existing: FirebaseFirestore.DocumentData | undefined):
    number | undefined => existing?.revision,
  once?: SaveOnce
): Promise<ProgramMutationCallableResponse> {
  return db.runTransaction(async (tx) => {
    const access = await requireProgramAccess({
      db, programId, actorUid, now: deps.now(), transaction: tx,
    });
    requireProgramMutable(access.program);
    requireProgramDuty(access, "programCoordinator");
    const saved = await once?.saved(tx);
    if (saved) return saved;
    const organizerId = access.program.organizerId;
    const snap = await tx.get(ref);
    const existing = snap.data();
    if (existing && (existing.programId !== programId ||
        existing.organizerId !== organizerId)) {
      throw new HttpsError("not-found", "Record not found in this program.");
    }
    if (!snap.exists && expectedRevision !== undefined) {
      throw new HttpsError("failed-precondition", "Record does not exist yet.");
    }
    assertRevision(revisionOf(existing) ?? 0, expectedRevision);
    const {document, revision} = build(existing, deps.now(), access.program);
    tx.set(ref, document);
    once?.remember(tx, {entityId: ref.id, revision});
    return {entityId: ref.id, revision, alreadyApplied: false};
  });
}

function normalizePayload(value: unknown): unknown {
  if (!value || typeof value !== "object" || Array.isArray(value)) {
    return value;
  }
  const input = value as Record<string, unknown>;
  const trimmed = {...input};
  for (const key of ["programId", "organizerId", "functionId",
    "pickupPointId", "hotelId", "vendorId", "name", "label", "venueName",
    "address", "iataCode", "terminal"]) {
    if (typeof trimmed[key] === "string") {
      trimmed[key] = (trimmed[key] as string).trim();
    }
  }
  return trimmed;
}

export const upsertProgramFunction = callableWithLimits(
  resourceCallableLimits,
  {
    name: "upsertProgramFunction",
    policy: programTeam,
    input: validateUpsertProgramFunctionCallablePayload,
    handler: (request) => upsertProgramFunctionHandler(request),
  },
);
export const upsertProgramPickupPoint = callableWithLimits(
  resourceCallableLimits,
  {
    name: "upsertProgramPickupPoint",
    policy: programTeam,
    input: validateUpsertProgramPickupPointCallablePayload,
    handler: (request) => upsertProgramPickupPointHandler(request),
  },
);
export const upsertProgramHotel = callableWithLimits(resourceCallableLimits, {
  name: "upsertProgramHotel",
  policy: programTeam,
  input: validateUpsertProgramHotelCallablePayload,
  handler: (request) => upsertProgramHotelHandler(request),
});
export const upsertTransportVendor = callableWithLimits(
  resourceCallableLimits,
  {
    name: "upsertTransportVendor",
    policy: organizerManagers,
    input: validateUpsertTransportVendorCallablePayload,
    handler: (request) => upsertTransportVendorHandler(request),
  },
);
