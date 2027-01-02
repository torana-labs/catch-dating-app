/* firestore-index: programStays (
  programId:ASCENDING,
  organizerId:ASCENDING,
  guestId:ASCENDING
) */
/* firestore-index: programRoomBlocks (
  programId:ASCENDING,
  organizerId:ASCENDING,
  hotelId:ASCENDING
) */
/* firestore-index: programStays (
  programId:ASCENDING,
  organizerId:ASCENDING,
  hotelId:ASCENDING
) */
/* firestore-index: programStays (
  programId:ASCENDING,
  organizerId:ASCENDING,
  roomBlockId:ASCENDING
) */
/* Hotel desk stays and room blocks (R5/E): the commands behind the room board
 * in programHotelRoomViews. Writes are transactional with revision fences,
 * and block capacity rollups are recomputed from live stays on every write so
 * a stale counter can never overbook.
 */
import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../platform/access/auth";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {staffTimestampMillis} from "../../platform/access/eventOperatorAuthority";
import {
  assertRevision,
  dutyAssignments,
  dutyCoversHotel,
  nextRevision,
  requireProgramAccess,
  requireProgramMutable,
  requireProgramDuty,
} from "../../platform/access/programAuthority";
import {defaultProgramDataDeps} from "./programDataDeps";
import type {ProgramDataDeps} from "./programDataDeps";
import {consumesRoom, occupancyId, peakRoomOccupancy,
  validateRoomOccupancy} from "./programRoomOccupancy";
import type {RoomBlockRow, StayRow} from "./programStayAllocation";
import type {
  ProgramGuestDocument,
  ProgramHotelDocument,
  ProgramRoomBlockDocument,
  ProgramStayDocument,
} from "../../platform/generated/firestoreAdminTypes";
import type {UpsertProgramStayCallablePayload} from
  "../../platform/generated/upsertProgramStayCallablePayload";
import type {UpsertProgramRoomBlockCallablePayload} from
  "../../platform/generated/upsertProgramRoomBlockCallablePayload";
import type {ProgramMutationCallableResponse} from
  "../../platform/generated/programMutationCallableResponse";
import {
  validateUpsertProgramStayCallablePayload,
} from "../../platform/generated/validators/upsertProgramStayInput";
import {
  validateUpsertProgramRoomBlockCallablePayload,
} from "../../platform/generated/validators/upsertProgramRoomBlockInput";
import {programTeam} from "../../platform/callables/policies";
import {callableWithLimits} from "../../platform/callables/callable";

// A hotel's stays are bounded by its rooms; past this many a write is refused.
const roomsReadCap = 2000;
const roomsCallableLimits = {timeoutSeconds: 60, maxInstances: 20};

export async function upsertProgramStayHandler(
  request: CallableRequest<unknown>,
  deps: ProgramDataDeps = defaultProgramDataDeps
): Promise<ProgramMutationCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<UpsertProgramStayCallablePayload>(
    request, validateUpsertProgramStayCallablePayload, normalizePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "upsertProgramStay", {
    maxRequests: 120, windowMs: 60 * 1000,
  });
  const ref = data.stayId ?
    db.collection("programStays").doc(data.stayId) :
    db.collection("programStays").doc();
  const newOccupancyId = db.collection("programStays").doc().id;
  let committedRevision = 0;
  await db.runTransaction(async (tx) => {
    const access = await requireProgramAccess({
      db, programId: data.programId, actorUid, now: deps.now(),
      transaction: tx,
    });
    requireProgramMutable(access.program);
    const hotelDuties = access.role === "manager" ? [] :
      dutyAssignments(access, "hotelDesk");
    if (access.role !== "manager" && hotelDuties.length === 0) {
      throw new HttpsError("permission-denied",
        "This account lacks the hotelDesk duty for this program.");
    }
    if (!["draft", "active"].includes(access.program.status)) {
      throw new HttpsError("failed-precondition", "This program is closed.");
    }
    const [staySnap, guestSnap, hotelSnap] = await Promise.all([
      tx.get(ref),
      tx.get(db.collection("programGuests").doc(data.guestId)),
      tx.get(db.collection("programHotels").doc(data.hotelId)),
    ]);
    const guest = guestSnap.data() as ProgramGuestDocument | undefined;
    if (!guest || guest.programId !== data.programId ||
        guest.organizerId !== access.program.organizerId) {
      throw new HttpsError("invalid-argument",
        "Guest is not in this program.");
    }
    const hotel = hotelSnap.data() as ProgramHotelDocument | undefined;
    if (!hotel || hotel.programId !== data.programId ||
        hotel.organizerId !== access.program.organizerId) {
      throw new HttpsError("invalid-argument",
        "Hotel is not in this program.");
    }
    const existing = staySnap.data() as ProgramStayDocument | undefined;
    if ((data.stayId && !existing) ||
        (existing && (existing.programId !== data.programId ||
          existing.organizerId !== access.program.organizerId))) {
      throw new HttpsError("not-found",
        "We couldn't find that guest's stay. It may have been removed.");
    }
    if (existing && data.expectedRevision === undefined) {
      throw new HttpsError("failed-precondition",
        "This stay changed on another screen. Refresh and try again.");
    }
    assertRevision(existing?.revision ?? 0, staySnap.exists ?
      data.expectedRevision : undefined);
    if (existing && (existing.guestId !== data.guestId ||
        existing.hotelId !== data.hotelId)) {
      throw new HttpsError("failed-precondition",
        "Guest and hotel cannot change. Cancel this stay and create " +
        "a new one.");
    }
    if (access.role !== "manager" &&
        !dutyCoversHotel(hotelDuties, data.hotelId)) {
      throw new HttpsError("permission-denied",
        "This hotel is outside your assigned scope.");
    }
    const roomBlockId = data.roomBlockId === undefined ?
      existing?.roomBlockId ?? null : data.roomBlockId;
    const status = data.status ?? existing?.status ?? "held";
    if (existing?.status === "checkedIn" &&
        status !== "checkedIn" && status !== "checkedOut") {
      throw new HttpsError("failed-precondition",
        "A checked-in stay can only remain checked in or check out.");
    }

    const affectedBlockIds = new Set<string>();
    if (existing?.roomBlockId) affectedBlockIds.add(existing.roomBlockId);
    if (roomBlockId) affectedBlockIds.add(roomBlockId);
    const blockSnaps = await Promise.all([...affectedBlockIds]
      .map((id) => tx.get(db.collection("programRoomBlocks").doc(id))));
    const blocks = new Map<string, ProgramRoomBlockDocument>();
    for (const snap of blockSnaps) {
      const block = snap.data() as ProgramRoomBlockDocument | undefined;
      if (!block || block.programId !== data.programId ||
          block.organizerId !== access.program.organizerId ||
          block.hotelId !== data.hotelId) {
        throw new HttpsError("invalid-argument",
          "Room block is not at this hotel.");
      }
      blocks.set(snap.id, block);
    }
    if (data.shareWithStayId && data.separateRoom) {
      throw new HttpsError("invalid-argument",
        "Choose either joining a room or a separate room.");
    }
    let roomOccupancyId = existing?.roomOccupancyId ??
      (existing ? ref.id : undefined);
    if (!roomOccupancyId || data.separateRoom ||
        (existing && existing.roomBlockId !== roomBlockId)) {
      roomOccupancyId = newOccupancyId;
    }
    if (data.shareWithStayId) {
      const targetSnap = await tx.get(db.collection("programStays")
        .doc(data.shareWithStayId));
      const target = targetSnap.data() as ProgramStayDocument | undefined;
      if (!target || target.programId !== data.programId ||
          target.organizerId !== access.program.organizerId ||
          target.hotelId !== data.hotelId || !roomBlockId ||
          target.roomBlockId !== roomBlockId || !consumesRoom(target) ||
          targetSnap.id === ref.id) {
        throw new HttpsError("failed-precondition",
          "Choose a current roommate in this hotel and room block.");
      }
      if (data.shareWithStayRevision === undefined) {
        throw new HttpsError("failed-precondition",
          "The roommate’s stay changed on another screen. Refresh and try " +
            "again.");
      }
      assertRevision(target.revision, data.shareWithStayRevision);
      roomOccupancyId = target.roomOccupancyId ?? targetSnap.id;
    }
    // Complete block snapshots own capacity, never the old guest-count
    // rollup. Guest reads include other hotels so duplicate lodging cannot
    // slip past a hotel-scoped board.
    const stayLists = await Promise.all([...affectedBlockIds].map((id) =>
      tx.get(db.collection("programStays")
        .where("programId", "==", data.programId)
        .where("organizerId", "==", access.program.organizerId)
        .where("roomBlockId", "==", id).limit(roomsReadCap + 1))));
    const guestStays = await tx.get(db.collection("programStays")
      .where("programId", "==", data.programId)
      .where("organizerId", "==", access.program.organizerId)
      .where("guestId", "==", data.guestId).limit(roomsReadCap + 1));
    if ([...stayLists, guestStays].some((snap) => snap.size > roomsReadCap)) {
      throw new HttpsError("resource-exhausted",
        "Too many stays to verify complete room capacity.");
    }
    const liveByBlock = new Map<string, StayRow[]>();
    [...affectedBlockIds].forEach((blockId, index) => {
      liveByBlock.set(blockId, stayLists[index].docs.map((doc) =>
        stayRow(doc.id, doc.data() as ProgramStayDocument)));
    });
    const now = deps.now();
    const document: ProgramStayDocument = {
      programId: data.programId,
      organizerId: access.program.organizerId,
      guestId: data.guestId,
      hotelId: data.hotelId,
      roomBlockId,
      roomOccupancyId,
      roomLabel: data.roomLabel === undefined ?
        existing?.roomLabel ?? null : data.roomLabel,
      startsAt: data.startsAtMillis === undefined ?
        existing?.startsAt ?? null :
        data.startsAtMillis === null ? null :
          admin.firestore.Timestamp.fromMillis(data.startsAtMillis),
      endsAt: data.endsAtMillis === undefined ?
        existing?.endsAt ?? null :
        data.endsAtMillis === null ? null :
          admin.firestore.Timestamp.fromMillis(data.endsAtMillis),
      status,
      roomReadyAt: data.markRoomReady ? now : existing?.roomReadyAt ?? null,
      hotelArrivedAt: data.markHotelArrived ? now :
        existing?.hotelArrivedAt ?? null,
      notes: data.notes === undefined ?
        existing?.notes ?? null : data.notes,
      source: existing?.source ??
        (access.role === "manager" ? "planner" : "manual"),
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
      revision: nextRevision(existing?.revision, now),
    };
    const proposed = stayRow(ref.id, document);
    if (existing?.status === "checkedIn" &&
        (occupancyId(stayRow(ref.id, existing)) !== roomOccupancyId ||
         existing.roomBlockId !== roomBlockId ||
         millisOrNull(existing.startsAt) !== proposed.startsAtMillis ||
         millisOrNull(existing.endsAt) !== proposed.endsAtMillis ||
         document.roomLabel !== existing.roomLabel)) {
      throw new HttpsError("failed-precondition",
        "A checked-in stay cannot be moved by allocation edits.");
    }
    // Keep verified planner links only while the same allocation remains.
    // Desk readiness/check-in edits preserve them; a manual move must be
    // explicitly adopted again before a planner can treat it as known stock.
    if (existing?.lodgingPartyId && existing.lodgingInventoryId &&
        existing.roomBlockId === document.roomBlockId &&
        existing.roomLabel === document.roomLabel &&
        occupancyId(stayRow(ref.id, existing)) === document.roomOccupancyId &&
        millisOrNull(existing.startsAt) === proposed.startsAtMillis &&
        millisOrNull(existing.endsAt) === proposed.endsAtMillis) {
      document.lodgingPartyId = existing.lodgingPartyId;
      document.lodgingInventoryId = existing.lodgingInventoryId;
    }
    const allRows = new Map<string, StayRow>();
    for (const rows of liveByBlock.values()) {
      for (const row of rows) allRows.set(row.stayId, row);
    }
    for (const doc of guestStays.docs) {
      allRows.set(doc.id, stayRow(doc.id, doc.data() as ProgramStayDocument));
    }
    allRows.set(ref.id, proposed);
    assertOccupancy([...allRows.values()], [...blocks].map(([id, block]) =>
      blockRow(id, block)), access.program.timezone);
    committedRevision = document.revision;
    tx.set(ref, document);
    // A shared guest write fences simultaneous empty-query assignments at
    // different hotels, even when neither transaction touches a common block.
    tx.update(guestSnap.ref, {updatedAt: now,
      revision: nextRevision(guest.revision, now)});
    for (const [blockId, rows] of liveByBlock) {
      const nextRows = rows.filter((row) => row.stayId !== ref.id);
      if (roomBlockId === blockId) nextRows.push(proposed);
      const block = blocks.get(blockId)!;
      const next = peakRoomOccupancy(nextRows, access.program.timezone);
      // Always touch the block to serialize concurrent room/roommate writes.
      tx.update(db.collection("programRoomBlocks").doc(blockId), {
        assignedCount: next, updatedAt: now,
        revision: nextRevision(block.revision, now),
      });
    }
  });
  return {entityId: ref.id, revision: committedRevision,
    alreadyApplied: false};
}

export async function upsertProgramRoomBlockHandler(
  request: CallableRequest<unknown>,
  deps: ProgramDataDeps = defaultProgramDataDeps
): Promise<ProgramMutationCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<UpsertProgramRoomBlockCallablePayload>(
    request, validateUpsertProgramRoomBlockCallablePayload, normalizePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "upsertProgramRoomBlock", {
    maxRequests: 60, windowMs: 60 * 1000,
  });
  const ref = data.roomBlockId ?
    db.collection("programRoomBlocks").doc(data.roomBlockId) :
    db.collection("programRoomBlocks").doc();
  let committedRevision = 0;
  await db.runTransaction(async (tx) => {
    const access = await requireProgramAccess({
      db, programId: data.programId, actorUid, now: deps.now(),
      transaction: tx,
    });
    requireProgramMutable(access.program);
    // Inventory definition is coordinator/manager work; hotelDesk consumes it.
    requireProgramDuty(access, "programCoordinator");
    if (!["draft", "active"].includes(access.program.status)) {
      throw new HttpsError("failed-precondition", "This program is closed.");
    }
    const hotelSnap = await tx.get(db.collection("programHotels")
      .doc(data.hotelId));
    const hotel = hotelSnap.data() as ProgramHotelDocument | undefined;
    if (!hotel || hotel.programId !== data.programId ||
        hotel.organizerId !== access.program.organizerId) {
      throw new HttpsError("invalid-argument",
        "Hotel is not in this program.");
    }
    const snap = await tx.get(ref);
    const existing = snap.data() as ProgramRoomBlockDocument | undefined;
    if ((data.roomBlockId && !existing) ||
        (existing && (existing.programId !== data.programId ||
          existing.organizerId !== access.program.organizerId))) {
      throw new HttpsError("not-found",
        "We couldn't find that group of rooms. It may have been removed.");
    }
    if (existing && data.expectedRevision === undefined) {
      throw new HttpsError("failed-precondition",
        "These rooms changed on another screen. Refresh and try again.");
    }
    assertRevision(existing?.revision ?? 0, snap.exists ?
      data.expectedRevision : undefined);
    if (existing && existing.hotelId !== data.hotelId) {
      throw new HttpsError("failed-precondition",
        "A room block cannot move hotels. Create a new block instead.");
    }
    const liveSnap = await tx.get(db.collection("programStays")
      .where("programId", "==", data.programId)
      .where("organizerId", "==", access.program.organizerId)
      .where("roomBlockId", "==", ref.id).limit(roomsReadCap + 1));
    if (liveSnap.size > roomsReadCap) {
      throw new HttpsError("resource-exhausted",
        "Too many stays to verify complete room capacity.");
    }
    const liveStays = liveSnap.docs.map((doc) =>
      stayRow(doc.id, doc.data() as ProgramStayDocument));
    const liveCount = peakRoomOccupancy(liveStays, access.program.timezone);
    const now = deps.now();
    const document: ProgramRoomBlockDocument = {
      programId: data.programId,
      organizerId: access.program.organizerId,
      hotelId: data.hotelId,
      label: data.label,
      roomType: data.roomType === undefined ?
        existing?.roomType ?? null : data.roomType,
      totalRooms: data.totalRooms,
      maxOccupantsPerRoom: data.maxOccupantsPerRoom ??
        existing?.maxOccupantsPerRoom ?? 1,
      assignedCount: liveCount,
      heldForGroupIds: data.heldForGroupIds,
      startsAt: data.startsAtMillis === undefined ?
        existing?.startsAt ?? requireBlockWindow(existing, "startsAt") :
        admin.firestore.Timestamp.fromMillis(data.startsAtMillis),
      endsAt: data.endsAtMillis === undefined ?
        existing?.endsAt ?? requireBlockWindow(existing, "endsAt") :
        admin.firestore.Timestamp.fromMillis(data.endsAtMillis),
      notes: data.notes === undefined ?
        existing?.notes ?? null : data.notes,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
      revision: nextRevision(existing?.revision, now),
    };
    assertBlockFitsStays(liveStays, blockRow(ref.id, document),
      access.program.timezone);
    committedRevision = document.revision;
    tx.set(ref, document);
  });
  return {entityId: ref.id, revision: committedRevision,
    alreadyApplied: false};
}

function millisOrNull(value: FirebaseFirestore.Timestamp | null |
    undefined): number | null {
  return value == null ? null : staffTimestampMillis(value);
}

/** Block windows are required fields — a create must supply both ends. */
function requireBlockWindow(
  existing: ProgramRoomBlockDocument | undefined,
  field: "startsAt" | "endsAt",
): FirebaseFirestore.Timestamp {
  if (!existing) {
    throw new HttpsError("invalid-argument",
      `A room block needs its ${field === "startsAt" ? "start" : "end"} ` +
      "time.");
  }
  return existing[field];
}

function stayRow(id: string, stay: ProgramStayDocument): StayRow {
  return {
    stayId: id, guestId: stay.guestId, hotelId: stay.hotelId,
    roomBlockId: stay.roomBlockId, roomLabel: stay.roomLabel,
    roomOccupancyId: stay.roomOccupancyId ?? id, status: stay.status,
    startsAtMillis: millisOrNull(stay.startsAt),
    endsAtMillis: millisOrNull(stay.endsAt),
  };
}

function blockRow(id: string, block: ProgramRoomBlockDocument): RoomBlockRow {
  return {
    roomBlockId: id, hotelId: block.hotelId, label: block.label,
    totalRooms: block.totalRooms, assignedCount: block.assignedCount,
    maxOccupantsPerRoom: block.maxOccupantsPerRoom ?? 1,
    heldForGroupIds: block.heldForGroupIds,
    startsAtMillis: staffTimestampMillis(block.startsAt),
    endsAtMillis: staffTimestampMillis(block.endsAt),
  };
}

/**
 * Refuses a block change that leaves out guests already placed in it, in
 * words the planner reads (the apps show a refusal written as a sentence).
 */
function assertBlockFitsStays(stays: StayRow[], block: RoomBlockRow,
  timezone: string): void {
  const violations = validateRoomOccupancy(stays, [block], timezone);
  if (violations.length === 0) return;
  let message = "These rooms do not fit the guests already placed in them.";
  if (violations.includes("invalidDates")) {
    message = "Check-out has to be at least one night after check-in.";
  } else if (violations.includes("outsideBlockDates")) {
    message = "Some guests here stay outside these nights. " +
      "Change their rooms first, or keep the nights.";
  } else if (violations.includes("blockCapacity")) {
    message = "Guests already have more rooms than that. " +
      "Move some of them first, or hold more rooms.";
  } else if (violations.includes("roomCapacity")) {
    message = "Some of these rooms already have more people than that. " +
      "Move someone first, or allow more people per room.";
  }
  throw new HttpsError("failed-precondition", message, {violations});
}

function assertOccupancy(stays: StayRow[], blocks: RoomBlockRow[],
  timezone: string): void {
  const violations = validateRoomOccupancy(stays, blocks, timezone);
  if (violations.length > 0) {
    throw new HttpsError("failed-precondition",
      "There aren’t enough rooms for these stays. Add rooms or change the " +
        "dates.",
      {violations});
  }
}

function normalizePayload(value: unknown): unknown {
  if (!value || typeof value !== "object" || Array.isArray(value)) {
    return value;
  }
  const input = value as Record<string, unknown>;
  const trimmed = {...input};
  for (const key of ["programId", "hotelId", "guestId", "stayId",
    "roomBlockId", "roomLabel", "label", "roomType", "shareWithStayId"]) {
    if (typeof trimmed[key] === "string") {
      trimmed[key] = (trimmed[key] as string).trim();
    }
  }
  return trimmed;
}

export const upsertProgramStay = callableWithLimits(roomsCallableLimits, {
  name: "upsertProgramStay",
  policy: programTeam,
  input: validateUpsertProgramStayCallablePayload,
  handler: (request) => upsertProgramStayHandler(request),
});
export const upsertProgramRoomBlock = callableWithLimits(roomsCallableLimits, {
  name: "upsertProgramRoomBlock",
  policy: programTeam,
  input: validateUpsertProgramRoomBlockCallablePayload,
  handler: (request) => upsertProgramRoomBlockHandler(request),
});
