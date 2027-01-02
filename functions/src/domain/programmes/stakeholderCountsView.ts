import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../platform/access/auth";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {
  allowedHotelIds,
  programProjectionExpiresAt,
  requireProgramAccess,
  requireProgramDuty,
} from "../../platform/access/programAuthority";
import type {
  ProgramFunctionGuestDocument,
  ProgramGuestDocument,
  ProgramTravelLegDocument,
} from "../../platform/generated/firestoreAdminTypes";
import type {ProgramIdCallablePayload} from
  "../../platform/generated/programIdCallablePayload";
import type {ProgramStakeholderCountsCallableResponse} from
  "../../platform/generated/programStakeholderCountsCallableResponse";
import {
  validateProgramIdCallablePayload,
} from "../../platform/generated/validators/programIdInput";
import {
  computeStakeholderCounts,
  countFoodNeeds,
  type StakeholderFunctionGuestRow,
  type StakeholderFunctionRow,
  type StakeholderGuestRow,
  type StakeholderLegRow,
} from "./programStakeholderCounts";
import {programTeam} from "../../platform/callables/policies";
import {callableWithLimits} from "../../platform/callables/callable";
import {programFunctionOf, type ProgramFunction} from
  "../../platform/records/programEvents";

// Counts are decision inputs, so this view fails closed rather than
// silently truncating a program past the read cap.
const ROW_LIMIT = 5000;

export interface StakeholderCountsDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
  now: () => FirebaseFirestore.Timestamp;
}

const defaultDeps: StakeholderCountsDeps = {
  firestore: () => admin.firestore(),
  checkRateLimit,
  now: () => admin.firestore.Timestamp.now(),
};

async function collect<T>(
  query: FirebaseFirestore.Query,
  label: string,
  map: (snap: FirebaseFirestore.QueryDocumentSnapshot) => T | null,
): Promise<T[]> {
  const snap = await query.limit(ROW_LIMIT + 1).get();
  if (snap.size > ROW_LIMIT) {
    throw new HttpsError("resource-exhausted",
      `Program ${label} exceed the counts read cap.`);
  }
  const rows: T[] = [];
  for (const doc of snap.docs) {
    const row = map(doc);
    if (row !== null) rows.push(row);
  }
  return rows;
}

/** The rows the counts resolver reads, plus each function's document (the
 *  family view names them). Fails closed past the read cap. */
export async function loadStakeholderRows(
  db: FirebaseFirestore.Firestore,
  programId: string,
): Promise<{
  guests: StakeholderGuestRow[];
  households: {householdId: string}[];
  functions: StakeholderFunctionRow[];
  functionGuests: StakeholderFunctionGuestRow[];
  legs: StakeholderLegRow[];
  functionDocs: Map<string, ProgramFunction>;
}> {
  const functionDocs = new Map<string, ProgramFunction>();
  const [guests, households, functions, functionGuests, legs] =
    await Promise.all([
      collect<StakeholderGuestRow>(
        db.collection("programGuests")
          .where("programId", "==", programId),
        "guests",
        (snap) => {
          const doc = snap.data() as ProgramGuestDocument;
          return {
            guestId: snap.id,
            householdId: doc.householdId ?? null,
            foodNeeds: doc.foodNeeds ?? [],
            invitationStatus: doc.invitationStatus,
          };
        }),
      collect(db.collection("programHouseholds")
        .where("programId", "==", programId),
      "households",
      (snap) => ({householdId: snap.id})),
      collect<StakeholderFunctionRow>(
        db.collection("events")
          .where("programId", "==", programId),
        "functions",
        (snap) => {
          const doc = programFunctionOf(snap.data());
          if (!doc) return null;
          functionDocs.set(snap.id, doc);
          return {
            functionId: snap.id,
            invitationMode: doc.invitationMode,
            status: doc.status,
          };
        }),
      collect<StakeholderFunctionGuestRow>(
        db.collection("programFunctionGuests")
          .where("programId", "==", programId),
        "function guest rows",
        (snap) => {
          const doc = snap.data() as ProgramFunctionGuestDocument;
          return {
            functionId: doc.functionId,
            guestId: doc.guestId,
            invited: doc.invited,
            rsvpStatus: doc.rsvpStatus,
            attendanceStatus: doc.attendanceStatus,
            partySize: doc.partySize ?? null,
            doorParty: doc.doorParty ?? null,
          };
        }),
      collect<StakeholderLegRow>(
        db.collection("programTravelLegs")
          .where("programId", "==", programId),
        "travel legs",
        (snap) => {
          const doc = snap.data() as ProgramTravelLegDocument;
          return {
            legId: snap.id,
            guestId: doc.guestId,
            destinationHotelId: doc.destinationHotelId ?? null,
            passengers: doc.passengers,
            readiness: doc.readiness,
          };
        }),
    ]);
  return {guests, households, functions, functionGuests, legs, functionDocs};
}

/**
 * Counts-only program overview for stakeholderViewer staff and managers.
 * Translates Firestore rows into the resolver's row shapes; the resolver
 * output is the response — no names, contacts, or notes ever cross.
 */
export async function getProgramStakeholderCountsHandler(
  request: CallableRequest<unknown>,
  deps: StakeholderCountsDeps = defaultDeps,
): Promise<ProgramStakeholderCountsCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<ProgramIdCallablePayload>(
    request, validateProgramIdCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "getProgramStakeholderCounts", {
    maxRequests: 60, windowMs: 60 * 1000,
  });
  const access = await requireProgramAccess({
    db, programId: data.programId, actorUid, now: deps.now(),
  });
  const assignments = requireProgramDuty(access, "stakeholderViewer");
  const now = deps.now();

  const {guests, households, functions, functionGuests, legs} =
    await loadStakeholderRows(db, data.programId);

  const counts = computeStakeholderCounts({
    guests, households, functions, functionGuests, legs,
  });

  // stakeholderViewer duties may carry a hotel scope; occupancy outside the
  // granted hotels is not the viewer's business.
  const allowedHotels = allowedHotelIds(access, "stakeholderViewer");
  const hotels = allowedHotels === null ? counts.hotels :
    counts.hotels.filter((row) => allowedHotels.has(row.hotelId));

  return {
    programId: data.programId,
    serverTimeMillis: now.toMillis(),
    accessExpiresAtMillis: programProjectionExpiresAt(access, assignments),
    guestCount: counts.guestCount,
    householdCount: counts.householdCount,
    functions: counts.functions,
    foodNeeds: countFoodNeeds({guests, functions, functionGuests}),
    hotels,
  };
}

export const getProgramStakeholderCounts = callableWithLimits(
  {timeoutSeconds: 60, maxInstances: 20},
  {
    name: "getProgramStakeholderCounts",
    policy: programTeam,
    input: validateProgramIdCallablePayload,
    handler: (request) => getProgramStakeholderCountsHandler(request),
  },
);
