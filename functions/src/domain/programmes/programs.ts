/* firestore-index: organizerPrograms (
  organizerId:ASCENDING,
  startsAt:DESCENDING
) */
/* firestore-index: organizerPrograms (
  organizerId:ASCENDING,
  createdBy:ASCENDING,
  startsAt:DESCENDING
) */
/* firestore-index: programTravelLegs (
  programId:ASCENDING,
  kind:ASCENDING
) */
/* firestore-index: programStaffGrants (
  programId:ASCENDING,
  status:ASCENDING
) */
import {createHash} from "node:crypto";
import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {logger} from "firebase-functions";
import {requireAuth} from "../../platform/access/auth";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {requireDoc, validateCallableWithAjv} from "../../platform/callables/validation";
import {requireOrganizerManager} from "../../platform/access/organizerManagerAuthority";
import {organizerCan} from "../../platform/access/organizerPermissions";
import {programAdministrationDeadline, requireProgramManager} from
  "./programStaffPolicy";
import type {ProgramAccess} from "../../platform/access/programAuthority";
import {
  assertRevision,
  loadProgramBundle,
  nextRevision,
  requireProgramMutable,
} from "../../platform/access/programAuthority";
import {stageCoManagerViews, stageProgramAuthority} from
  "./programAuthorityWrites";
import {replanProgramMoments} from "../messaging/moments/momentRunner";
import type {
  OrganizerProgramDocument,
  ProgramHotelDocument,
  ProgramPickupPointDocument,
} from "../../platform/generated/firestoreAdminTypes";
import type {CreateOrganizerProgramCallablePayload} from
  "../../platform/generated/createOrganizerProgramCallablePayload";
import type {UpdateOrganizerProgramCallablePayload} from
  "../../platform/generated/updateOrganizerProgramCallablePayload";
import type {ProgramIdCallablePayload} from
  "../../platform/generated/programIdCallablePayload";
import type {OrganizerProgramCallableResponse} from
  "../../platform/generated/organizerProgramCallableResponse";
import type {ProgramMutationCallableResponse} from
  "../../platform/generated/programMutationCallableResponse";
import {
  validateCreateOrganizerProgramCallablePayload,
} from "../../platform/generated/validators/createOrganizerProgramInput";
import {
  validateUpdateOrganizerProgramCallablePayload,
} from "../../platform/generated/validators/updateOrganizerProgramInput";
import {
  validateProgramIdCallablePayload,
} from "../../platform/generated/validators/programIdInput";
import {organizerManagers, programManagers, programTeam} from
  "../../platform/callables/policies";
import {callableWithLimits} from "../../platform/callables/callable";
import {unconfirmedProgram} from "./programWhatsappAsking";
import {programWhatsappConfirmationView} from
  "./programWhatsappConfirmationView";
import {
  PROGRAM_FUNCTION_LIMIT, programEventLocalStart, programFunctionOf,
} from "../../platform/records/programEvents";

export interface ProgramDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
  now: () => FirebaseFirestore.Timestamp;
}

export async function requireActiveProgramAccount(params: {
  db: FirebaseFirestore.Firestore;
  actorUid: string;
  transaction?: FirebaseFirestore.Transaction;
}): Promise<void> {
  const ref = params.db.collection("deletedUsers").doc(params.actorUid);
  const snapshot = params.transaction ?
    await params.transaction.get(ref) : await ref.get();
  if (snapshot.exists) {
    throw new HttpsError(
      "permission-denied",
      "This account cannot access private program operations."
    );
  }
}

export const defaultProgramDeps: ProgramDeps = {
  firestore: () => admin.firestore(),
  checkRateLimit,
  now: () => admin.firestore.Timestamp.now(),
};

const defaultTransportSettings:
  OrganizerProgramDocument["transportSettings"] = {
    bandWindowMillis: 30 * 60 * 1000,
    maxReadyWaitMillis: 10 * 60 * 1000,
    domesticExitLagMillis: 25 * 60 * 1000,
    internationalExitLagMillis: 60 * 60 * 1000,
    vehicleClasses: [
      {id: "sedan", label: "Sedan", passengerCapacity: 3,
        luggageCapacity: 3, capabilities: [], sortOrder: 0},
      {id: "suv", label: "Innova / SUV", passengerCapacity: 6,
        luggageCapacity: 8, capabilities: ["extraLuggage"], sortOrder: 1},
      {id: "tempo", label: "Tempo Traveller", passengerCapacity: 12,
        luggageCapacity: 16, capabilities: ["extraLuggage"], sortOrder: 2},
    ],
  };

const programCallableLimits = {timeoutSeconds: 60, maxInstances: 20};

/** Setup is for hosts who can create and edit events, without granting guest access or
 * creator-only retention authority. A creator or approved program admin can
 * also reopen this exact program after losing organizer membership. */
export async function requireProgramSetupAccess(params: {
  db: FirebaseFirestore.Firestore;
  programId: string;
  actorUid: string;
  transaction: FirebaseFirestore.Transaction;
  now: FirebaseFirestore.Timestamp;
}): Promise<{program: OrganizerProgramDocument;
  administration: ProgramAccess | null}> {
  const {program, organizer} = await loadProgramBundle(params);
  if (program.createdBy === params.actorUid ||
      organizerCan(organizer, params.actorUid, "events")) {
    return {program, administration: null};
  }
  const administration = await requireProgramManager(params.db,
    params.programId, params.actorUid, params.transaction, params.now);
  programAdministrationDeadline(administration, params.now.toMillis());
  return {program: administration.program, administration};
}

export async function createOrganizerProgramHandler(
  request: CallableRequest<unknown>,
  deps: ProgramDeps = defaultProgramDeps
): Promise<ProgramMutationCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<CreateOrganizerProgramCallablePayload>(
    request,
    validateCreateOrganizerProgramCallablePayload,
    normalizeProgramPayload
  );
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "createOrganizerProgram", {
    maxRequests: 10, windowMs: 60 * 1000,
  });
  if (data.endsAtMillis <= data.startsAtMillis) {
    throw new HttpsError(
      "invalid-argument", "Program end must be after its start."
    );
  }
  if (!isIanaTimeZone(data.timezone)) {
    throw new HttpsError(
      "invalid-argument", "Program timezone must be a valid IANA identifier."
    );
  }
  const settings = data.transportSettings ?? defaultTransportSettings;
  validateVehicleClasses(settings.vehicleClasses);
  const requestHash = data.requestId === undefined ? undefined :
    createHash("sha256").update(canonicalProgramCreateJson(data)).digest("hex");
  const programId = data.requestId === undefined ? undefined :
    "program_" + createHash("sha256")
      .update(JSON.stringify([actorUid, data.organizerId, data.requestId]))
      .digest("hex");
  const programs = db.collection("organizerPrograms");
  const ref = programId === undefined ?
    programs.doc() : programs.doc(programId);
  return db.runTransaction(async (tx) => {
    await requireActiveProgramAccount({db, actorUid, transaction: tx});
    await requireOrganizerManager({
      db, organizerId: data.organizerId, actorUid, need: "events",
      transaction: tx,
    });
    if (requestHash !== undefined) {
      const existing = await tx.get(ref);
      if (existing.exists) {
        const program = requireDoc<OrganizerProgramDocument>(
          existing, "OrganizerProgramDocument");
        if (program.organizerId !== data.organizerId ||
            program.createdBy !== actorUid ||
            program.createRequestHash !== requestHash) {
          throw new HttpsError("failed-precondition",
            "Program create request was already used with different details.");
        }
        return {entityId: ref.id, revision: program.revision,
          alreadyApplied: true};
      }
    }
    const organizerSnap = await tx.get(
      db.collection("organizers").doc(data.organizerId));
    const now = deps.now();
    const document: OrganizerProgramDocument = {
      organizerId: data.organizerId,
      kind: data.kind,
      title: data.title,
      timezone: data.timezone,
      startsAt: admin.firestore.Timestamp.fromMillis(data.startsAtMillis),
      endsAt: admin.firestore.Timestamp.fromMillis(data.endsAtMillis),
      rsvpDeadlineAt: data.rsvpDeadlineAtMillis == null ? null :
        admin.firestore.Timestamp.fromMillis(data.rsvpDeadlineAtMillis),
      // Nothing in a program is public and the planner approves each message,
      // so there is no draft step: messages, cars and arrivals need "active".
      status: "active",
      capabilities: data.capabilities,
      transportSettings: settings,
      whatsappConfirmation: unconfirmedProgram,
      createdBy: actorUid,
      createdAt: now,
      updatedAt: now,
      revision: 1,
      ...(requestHash === undefined ? {} : {createRequestHash: requestHash}),
    };
    tx.set(ref, document);
    // The owner's authority commits with the programme (FIX-10).
    stageProgramAuthority(tx, db, {programId: ref.id, program: document,
      uid: actorUid, grant: undefined, organizer: organizerSnap.data(),
      nowMillis: now.toMillis(), updatedAt: now});
    // The organizer's other managers list the programme from the start.
    stageCoManagerViews(tx, db, {programId: ref.id, program: document,
      organizer: organizerSnap.data()});
    return {entityId: ref.id, revision: 1, alreadyApplied: false};
  });
}

/** Branding as stored: the cover photo must sit in this programme's own
 *  branding folder. */
export function programBrandingFor(
  programId: string,
  branding: NonNullable<UpdateOrganizerProgramCallablePayload["branding"]>,
): NonNullable<UpdateOrganizerProgramCallablePayload["branding"]> {
  if (branding.coverImagePath !== null &&
      !branding.coverImagePath.startsWith(`programs/${programId}/branding/`)) {
    throw new HttpsError("invalid-argument",
      "The cover photo must be in this programme's branding folder.");
  }
  return {
    color: branding.color,
    coverImagePath: branding.coverImagePath,
    creditLine: branding.creditLine === null ?
      null : branding.creditLine.trim() || null,
  };
}

/** A wedding's own number must be a WhatsApp sender of the same organizer.
 *  Pending or degraded numbers may be bound; sends still require active. */
async function requireProgramSenderConnection(
  db: FirebaseFirestore.Firestore,
  tx: FirebaseFirestore.Transaction,
  connectionId: string,
  organizerId: string,
): Promise<void> {
  const snap = await tx.get(
    db.collection("organizerSenderConnections").doc(connectionId));
  const connection = snap.data() as
    {organizerId?: unknown; channel?: unknown} | undefined;
  if (!connection || connection.organizerId !== organizerId ||
      connection.channel !== "whatsapp") {
    throw new HttpsError("failed-precondition",
      "Connect this WhatsApp number to the organizer first.");
  }
}

export async function updateOrganizerProgramHandler(
  request: CallableRequest<unknown>,
  deps: ProgramDeps = defaultProgramDeps
): Promise<ProgramMutationCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<UpdateOrganizerProgramCallablePayload>(
    request,
    validateUpdateOrganizerProgramCallablePayload,
    normalizeProgramPayload
  );
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "updateOrganizerProgram", {
    maxRequests: 30, windowMs: 60 * 1000,
  });
  const ref = db.collection("organizerPrograms").doc(data.programId);
  let committedRevision = 0;
  await db.runTransaction(async (tx) => {
    await requireActiveProgramAccount({db, actorUid, transaction: tx});
    const {program, administration} = await requireProgramSetupAccess({
      db, programId: data.programId, actorUid,
      transaction: tx, now: deps.now(),
    });
    assertRevision(program.revision, data.expectedRevision);
    // Archive/unarchive are dedicated lifecycle callables; the generic
    // update path may never enter or leave the archived state.
    requireProgramMutable(program);
    if (data.status === "archived") {
      throw new HttpsError(
        "failed-precondition",
        "Use Archive to close this program."
      );
    }
    if (data.transportSettings) {
      validateVehicleClasses(data.transportSettings.vehicleClasses);
    }
    if (data.timezone !== undefined && !isIanaTimeZone(data.timezone)) {
      throw new HttpsError(
        "invalid-argument", "Program timezone must be a valid IANA identifier."
      );
    }
    const startsAtMillis = data.startsAtMillis ?? program.startsAt.toMillis();
    const endsAtMillis = data.endsAtMillis ?? program.endsAt.toMillis();
    if (endsAtMillis <= startsAtMillis) {
      throw new HttpsError(
        "invalid-argument", "Program end must be after its start."
      );
    }
    const now = deps.now();
    if (administration !== null) {
      programAdministrationDeadline(administration, now.toMillis());
    }
    const update: Record<string, unknown> = {
      updatedAt: now,
      revision: nextRevision(program.revision, now),
    };
    if (data.title !== undefined) update.title = data.title;
    if (data.timezone !== undefined) update.timezone = data.timezone;
    if (data.status !== undefined) update.status = data.status;
    if (data.capabilities !== undefined) {
      update.capabilities = data.capabilities;
    }
    if (data.transportSettings !== undefined) {
      update.transportSettings = data.transportSettings;
    }
    if (data.startsAtMillis !== undefined) {
      update.startsAt =
        admin.firestore.Timestamp.fromMillis(data.startsAtMillis);
    }
    if (data.endsAtMillis !== undefined) {
      update.endsAt =
        admin.firestore.Timestamp.fromMillis(data.endsAtMillis);
    }
    if (data.rsvpDeadlineAtMillis !== undefined) {
      update.rsvpDeadlineAt = data.rsvpDeadlineAtMillis === null ? null :
        admin.firestore.Timestamp.fromMillis(data.rsvpDeadlineAtMillis);
    }
    if (data.branding !== undefined) {
      update.branding = data.branding === null ? null :
        programBrandingFor(data.programId, data.branding);
    }
    if (data.whatsappSenderConnectionId !== undefined) {
      if (data.whatsappSenderConnectionId !== null) {
        await requireProgramSenderConnection(db, tx,
          data.whatsappSenderConnectionId, program.organizerId);
      }
      update.whatsappSenderConnectionId = data.whatsappSenderConnectionId;
    }
    const timezone = data.timezone;
    if (timezone !== undefined && timezone !== program.timezone) {
      // Its functions are events, and each keeps its own local start.
      const events = await tx.get(db.collection("events")
        .where("programId", "==", data.programId)
        .limit(PROGRAM_FUNCTION_LIMIT));
      for (const doc of events.docs) {
        const fn = programFunctionOf(doc.data());
        if (fn) {
          tx.update(doc.ref, {...programEventLocalStart(fn.startsAt, timezone),
            updatedAt: now});
        }
      }
    }
    committedRevision = update.revision as number;
    tx.update(ref, update);
  });
  // Anchor-bearing edits (dates, deadline, timezone, status) move every
  // scope-anchored occurrence; replan the program's armed moments inline
  // rather than leaving stale plans until the sweep cursor reaches them.
  // Bounded and best-effort — the sweep converges whatever is missed.
  if (data.startsAtMillis !== undefined || data.endsAtMillis !== undefined ||
      data.timezone !== undefined || data.status !== undefined ||
      data.rsvpDeadlineAtMillis !== undefined) {
    try {
      const {capped} = await replanProgramMoments(
        db, data.programId, deps.now().toMillis());
      if (capped) {
        logger.warn(
          "Program replan hit the inline bound; sweep covers the rest",
          {programId: data.programId});
      }
    } catch (error) {
      logger.warn("Program-update replan deferred to sweep",
        {programId: data.programId, error});
    }
  }
  return {
    entityId: data.programId,
    revision: committedRevision,
    alreadyApplied: false,
  };
}

export async function getOrganizerProgramHandler(
  request: CallableRequest<unknown>,
  deps: ProgramDeps = defaultProgramDeps
): Promise<OrganizerProgramCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<ProgramIdCallablePayload>(
    request, validateProgramIdCallablePayload, normalizeProgramPayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "getOrganizerProgram", {
    maxRequests: 60, windowMs: 60 * 1000,
  });
  return db.runTransaction(async (tx) => {
    await requireActiveProgramAccount({db, actorUid, transaction: tx});
    const {program, administration} = await requireProgramSetupAccess({
      db, programId: data.programId, actorUid, transaction: tx, now: deps.now(),
    });
    const read = (query: FirebaseFirestore.Query) => tx.get(query);
    const [functionsSnap, pickupsSnap, hotelsSnap, guestsSnap,
      householdsSnap, legsSnap, staffSnap] = await Promise.all([
      read(db.collection("events")
        .where("programId", "==", data.programId).limit(40)),
      read(db.collection("programPickupPoints")
        .where("programId", "==", data.programId).limit(32)),
      read(db.collection("programHotels")
        .where("programId", "==", data.programId).limit(64)),
      read(db.collection("programGuests")
        .where("programId", "==", data.programId).limit(501)),
      read(db.collection("programHouseholds")
        .where("programId", "==", data.programId).limit(501)),
      read(db.collection("programTravelLegs")
        .where("programId", "==", data.programId)
        .where("kind", "==", "inbound").limit(501)),
      read(db.collection("programStaffGrants")
        .where("programId", "==", data.programId)
        .where("status", "==", "active").limit(101)),
    ]);
    if (administration !== null) {
      programAdministrationDeadline(administration, deps.now().toMillis());
    }
    const capped = (snap: FirebaseFirestore.QuerySnapshot) =>
      Math.min(snap.size, 500);
    return {
      program: {
        programId: data.programId,
        organizerId: program.organizerId,
        kind: program.kind,
        title: program.title,
        timezone: program.timezone,
        status: program.status,
        startsAtMillis: program.startsAt.toMillis(),
        endsAtMillis: program.endsAt.toMillis(),
        rsvpDeadlineAtMillis: program.rsvpDeadlineAt?.toMillis() ?? null,
        capabilities: program.capabilities,
        transportSettings: program.transportSettings,
        archivedAtMillis: program.archivedAt?.toMillis() ?? null,
        anonymizeAtMillis: program.anonymizeAt?.toMillis() ?? null,
        anonymizedAtMillis: program.anonymizedAt?.toMillis() ?? null,
        revision: program.revision,
        whatsappConfirmation: programWhatsappConfirmationView(program),
        ...(program.branding ? {branding: {...program.branding}} : {}),
      },
      functions: functionsSnap.docs.flatMap((doc) => {
        const fn = programFunctionOf(doc.data());
        return fn ? [{
          functionId: doc.id,
          name: fn.name,
          startsAtMillis: fn.startsAt.toMillis(),
          endsAtMillis: fn.endsAt.toMillis(),
          venueName: fn.venueName,
          venueLocation: fn.venueLocation,
          status: fn.status,
          invitationMode: fn.invitationMode,
          checkInEnabled: fn.checkInEnabled,
          dressCode: fn.dressCode,
          instructions: fn.instructions,
          expectedCount: fn.expectedCount,
          checkedInCount: fn.checkedInCount,
          revision: fn.revision,
        }] : [];
      }),
      pickupPoints: pickupsSnap.docs.map((doc) => {
        const point = doc.data() as ProgramPickupPointDocument;
        return {
          pickupPointId: doc.id,
          kind: point.kind,
          label: point.label,
          iataCode: point.iataCode,
          terminal: point.terminal,
          meetingZone: point.meetingZone,
          instructions: point.instructions,
          active: point.active,
          revision: point.revision,
        };
      }),
      hotels: hotelsSnap.docs.map((doc) => {
        const hotel = doc.data() as ProgramHotelDocument;
        return {
          hotelId: doc.id,
          name: hotel.name,
          address: hotel.address,
          latitude: hotel.latitude,
          longitude: hotel.longitude,
          receptionContact: hotel.receptionContact,
          active: hotel.active,
          revision: hotel.revision,
        };
      }),
      counts: {
        guests: capped(guestsSnap),
        households: capped(householdsSnap),
        inboundLegs: capped(legsSnap),
        activeStaff: Math.min(staffSnap.size, 100),
      },
    };
  });
}

export function validateVehicleClasses(
  classes: OrganizerProgramDocument["transportSettings"]["vehicleClasses"]
): void {
  const ids = new Set<string>();
  for (const vehicle of classes) {
    if (ids.has(vehicle.id)) {
      throw new HttpsError(
        "invalid-argument", `Duplicate vehicle class "${vehicle.id}".`
      );
    }
    ids.add(vehicle.id);
  }
}

function canonicalProgramCreateJson(value: unknown): string {
  if (Array.isArray(value)) {
    return `[${value.map(canonicalProgramCreateJson).join(",")}]`;
  }
  if (value && typeof value === "object") {
    const record = value as Record<string, unknown>;
    return `{${Object.keys(record).sort()
      .filter((key) => record[key] !== undefined)
      .map((key) =>
        `${JSON.stringify(key)}:${canonicalProgramCreateJson(record[key])}`)
      .join(",")}}`;
  }
  return JSON.stringify(value);
}

function isIanaTimeZone(value: string): boolean {
  try {
    new Intl.DateTimeFormat("en-US", {timeZone: value}).format(0);
    return true;
  } catch {
    return false;
  }
}

function normalizeProgramPayload(value: unknown): unknown {
  if (!value || typeof value !== "object" || Array.isArray(value)) {
    return value;
  }
  const input = value as Record<string, unknown>;
  const trimmed = {...input};
  for (const key of [
    "programId", "organizerId", "title", "timezone", "name", "label",
    "venueName", "address",
  ]) {
    if (typeof trimmed[key] === "string") {
      trimmed[key] = (trimmed[key] as string).trim();
    }
  }
  return trimmed;
}

export const createOrganizerProgram = callableWithLimits(
  programCallableLimits,
  {
    name: "createOrganizerProgram",
    policy: organizerManagers,
    input: validateCreateOrganizerProgramCallablePayload,
    handler: (request) => createOrganizerProgramHandler(request),
  },
);
export const updateOrganizerProgram = callableWithLimits(
  programCallableLimits,
  {
    name: "updateOrganizerProgram",
    policy: programManagers,
    input: validateUpdateOrganizerProgramCallablePayload,
    handler: (request) => updateOrganizerProgramHandler(request),
  },
);
export const getOrganizerProgram = callableWithLimits(programCallableLimits, {
  name: "getOrganizerProgram",
  policy: programTeam,
  input: validateProgramIdCallablePayload,
  handler: (request) => getOrganizerProgramHandler(request),
});
