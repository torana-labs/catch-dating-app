import * as admin from "firebase-admin";
import {HttpsError} from "firebase-functions/v2/https";
import type {
  OrganizerDocument,
  OrganizerProgramDocument,
  ProgramStaffGrantDocument,
  ProgramStaffInviteDocument,
} from "../generated/firestoreAdminTypes";
import {staffTimestampMillis} from "./eventOperatorAuthority";
import {readRecord} from
  "../records/checkedReads";
import {validateOrganizerDocument} from
  "../generated/validators/organizerDocument";
import {validateOrganizerProgramDocument} from
  "../generated/validators/organizerProgramDocument";

export type ProgramStaffDuty =
  ProgramStaffGrantDocument["duties"][number]["duty"];

export type ProgramDutyAssignment =
  ProgramStaffGrantDocument["duties"][number];

const FUNCTION_SCOPED_DUTIES: ReadonlySet<ProgramStaffDuty> = new Set([
  "functionCheckIn",
  "functionLead",
]);

/** Named duties have fixed resource dimensions, not arbitrary expressions. */
export function supportsProgramDutyScope(assignment: Pick<ProgramDutyAssignment,
  "duty" | "pickupPointIds" | "hotelIds"> &
  {functionIds?: string[]}): boolean {
  const functionIds = assignment.functionIds ?? [];
  return ((assignment.duty !== "programCoordinator" &&
    assignment.duty !== "programAdmin") ||
    (assignment.pickupPointIds.length === 0 &&
      assignment.hotelIds.length === 0 &&
      functionIds.length === 0)) &&
    (assignment.duty !== "hotelDesk" ||
      assignment.pickupPointIds.length === 0) &&
    (functionIds.length === 0 || FUNCTION_SCOPED_DUTIES.has(assignment.duty));
}

export const programStaffDuties: ProgramStaffDuty[] = [
  "programAdmin",
  "programCoordinator",
  "guestRelations",
  "communications",
  "functionCheckIn",
  "functionLead",
  "airportGreeter",
  "hotelDesk",
  "transportDispatcher",
  "reconciliationViewer",
  "stakeholderViewer",
];

export function programStaffGrantId(programId: string, uid: string): string {
  return `${programId}__${uid}`;
}

export interface ProgramAccess {
  program: OrganizerProgramDocument;
  organizer: OrganizerDocument;
  role: "manager" | "staff";
  grant: ProgramStaffGrantDocument | null;
}

export type ProgramAuthorization =
  NonNullable<ProgramStaffGrantDocument["programAuthorization"]>;

/** Bind server approval to the immutable creator; reject malformed markers. */
export function programOwnerAuthorizationDeadline(
  program: OrganizerProgramDocument,
  record: ProgramStaffGrantDocument | ProgramStaffInviteDocument
): number | null {
  if (typeof program.createdBy !== "string" || !program.createdBy) return null;
  const proof = record.programAuthorization;
  if (proof === undefined) {
    const expiry = staffTimestampMillis(record.expiresAt);
    return record.createdBy === program.createdBy &&
      Number.isSafeInteger(expiry) && expiry > 0 ? expiry : null;
  }
  if (!proof || proof.ownerUid !== program.createdBy ||
      typeof proof.approvedByUid !== "string" || !proof.approvedByUid ||
      !Number.isSafeInteger(proof.approvedAtMillis) ||
      proof.approvedAtMillis <= 0 ||
      !Number.isSafeInteger(proof.authorizedUntilMillis) ||
      proof.authorizedUntilMillis <= proof.approvedAtMillis ||
      proof.authorizedUntilMillis >
        staffTimestampMillis(record.expiresAt)) return null;
  return proof.authorizedUntilMillis;
}

export async function requireActiveProgramActor(params: {
  db: FirebaseFirestore.Firestore;
  actorUid: string;
  transaction?: FirebaseFirestore.Transaction;
}): Promise<void> {
  const ref = params.db.collection("deletedUsers").doc(params.actorUid);
  const account = params.transaction ?
    await params.transaction.get(ref) : await ref.get();
  if (account.exists) {
    throw new HttpsError("permission-denied",
      "This account cannot access private program operations.");
  }
}

export async function loadProgramBundle(params: {
  db: FirebaseFirestore.Firestore;
  programId: string;
  transaction?: FirebaseFirestore.Transaction;
}): Promise<{program: OrganizerProgramDocument;
  organizer: OrganizerDocument}> {
  const programRef = params.db.collection("organizerPrograms")
    .doc(params.programId);
  const programSnap = params.transaction ?
    await params.transaction.get(programRef) : await programRef.get();
  if (!programSnap.exists) {
    throw new HttpsError("not-found", "Program not found.");
  }
  const program = readRecord(programSnap, validateOrganizerProgramDocument);
  const organizerSnap = params.transaction ?
    await params.transaction.get(
      params.db.collection("organizers").doc(program.organizerId)) :
    await params.db.collection("organizers").doc(program.organizerId).get();
  if (!organizerSnap.exists) {
    throw new HttpsError("failed-precondition", "Program organizer missing.");
  }
  const organizer = readRecord(organizerSnap, validateOrganizerDocument);
  return {program, organizer};
}

/** Program ownership is independent of organizer membership or role changes. */
export async function requireProgramAccess(params: {
  db: FirebaseFirestore.Firestore;
  programId: string;
  actorUid: string;
  now?: FirebaseFirestore.Timestamp;
  transaction?: FirebaseFirestore.Transaction;
}): Promise<ProgramAccess> {
  const {program, organizer} = await loadProgramBundle(params);
  await requireActiveProgramActor(params);
  if (program.createdBy === params.actorUid) {
    return {program, organizer, role: "manager", grant: null};
  }
  const grantRef = params.db.collection("programStaffGrants")
    .doc(programStaffGrantId(params.programId, params.actorUid));
  const grantSnap = params.transaction ?
    await params.transaction.get(grantRef) : await grantRef.get();
  const grant = grantSnap.data() as ProgramStaffGrantDocument | undefined;
  const now = params.now ?? admin.firestore.Timestamp.now();
  if (!grant || grant.programId !== params.programId ||
      grant.organizerId !== program.organizerId ||
      grant.uid !== params.actorUid || grant.status !== "active" ||
      grant.revokedAt != null || grant.revokedBy != null ||
      staffTimestampMillis(grant.expiresAt) <= now.toMillis()) {
    throw new HttpsError(
      "permission-denied",
      "This account does not have active program access."
    );
  }
  if (programOwnerAuthorizationDeadline(program, grant) === null ||
      (grant.programAuthorization !== undefined &&
        grant.programAuthorization.approvedAtMillis > now.toMillis())) {
    throw new HttpsError("permission-denied",
      "The program owner must approve this program access.");
  }
  const duties = activeProgramDuties(grant, now.toMillis());
  if (duties.length === 0) {
    throw new HttpsError("permission-denied",
      "No active program duties. Ask a manager to reissue access.");
  }
  return {program, organizer, role: "staff", grant: {...grant, duties}};
}

/** Legacy assignments without their own expiry cannot prove authority. */
export function activeProgramDuties(grant: ProgramStaffGrantDocument,
  nowMillis: number): ProgramDutyAssignment[] {
  if (grant.status !== "active" || grant.revokedAt != null ||
      grant.revokedBy != null ||
      staffTimestampMillis(grant.expiresAt) <= nowMillis ||
      (grant.programAuthorization !== undefined &&
        (!grant.programAuthorization ||
          grant.programAuthorization.approvedAtMillis > nowMillis))) return [];
  const deadline = grant.programAuthorization?.authorizedUntilMillis ??
    staffTimestampMillis(grant.expiresAt);
  return (grant.duties ?? []).filter((assignment) =>
    programStaffDuties.includes(assignment.duty) &&
    Number.isSafeInteger(assignment.expiresAtMillis) &&
    assignment.expiresAtMillis > nowMillis &&
    assignment.expiresAtMillis <= staffTimestampMillis(grant.expiresAt) &&
    assignment.expiresAtMillis <= deadline &&
    Array.isArray(assignment.pickupPointIds) &&
    Array.isArray(assignment.hotelIds) &&
    (assignment.functionIds === undefined ||
      Array.isArray(assignment.functionIds)) &&
    supportsProgramDutyScope(assignment));
}

/** Coordinators implicitly satisfy every operational duty. Preserve tuples. */
export function dutyAssignments(access: ProgramAccess,
  duty: ProgramStaffDuty): ProgramDutyAssignment[] {
  if (access.role === "manager") return [];
  return access.grant!.duties.filter((assignment) =>
    (duty !== "programAdmin" &&
      assignment.duty === "programCoordinator") || assignment.duty === duty);
}

export function requireProgramDuty(access: ProgramAccess,
  duty: ProgramStaffDuty): ProgramDutyAssignment[] {
  const assignments = dutyAssignments(access, duty);
  if (access.role !== "manager" && assignments.length === 0) {
    throw new HttpsError(
      "permission-denied",
      `This account lacks the ${duty} duty for this program.`
    );
  }
  return assignments;
}

/** Full contact inventories require one duty covering the whole program. */
export function requireProgramGuestDirectoryAccess(access: ProgramAccess):
  ProgramDutyAssignment[] {
  const assignments = requireProgramDuty(access, "guestRelations");
  const wholeProgram = assignments.filter((assignment) =>
    assignment.pickupPointIds.length === 0 &&
    assignment.hotelIds.length === 0 &&
    (assignment.functionIds ?? []).length === 0);
  if (access.role !== "manager" && wholeProgram.length === 0) {
    throw new HttpsError("permission-denied",
      "Program-wide guest relations access is required.");
  }
  return wholeProgram;
}

/** Recheck time after resolving private rows, including read-only previews. */
export function assertProgramGuestDirectoryCurrent(access: ProgramAccess,
  nowMillis: number): void {
  const assignments = requireProgramGuestDirectoryAccess(access)
    .filter((assignment) => assignment.expiresAtMillis > nowMillis);
  const expiry = programProjectionExpiresAt(access, assignments);
  if (expiry !== null && expiry <= nowMillis) {
    throw new HttpsError("permission-denied", "Guest directory duty expired.");
  }
}

export function dutyCoversHotel(assignments: ProgramDutyAssignment[],
  hotelId: string): boolean {
  return assignments.some((assignment) =>
    assignment.hotelIds.length === 0 ||
    assignment.hotelIds.includes(hotelId));
}

/** Both resource restrictions must be met by the same duty assignment. */
export function dutyCoversTransportRoute(assignments: ProgramDutyAssignment[],
  pickupPointId: string, hotelId: string | null): boolean {
  return assignments.some((assignment) =>
    (assignment.pickupPointIds.length === 0 ||
      assignment.pickupPointIds.includes(pickupPointId)) &&
    (assignment.hotelIds.length === 0 ||
      (hotelId !== null && assignment.hotelIds.includes(hotelId))));
}

export function allowedHotelIds(access: ProgramAccess,
  duty: ProgramStaffDuty): Set<string> | null {
  if (access.role === "manager") return null;
  const scoped = new Set<string>();
  let unrestricted = false;
  for (const assignment of dutyAssignments(access, duty)) {
    if (assignment.hotelIds.length === 0) unrestricted = true;
    for (const id of assignment.hotelIds) scoped.add(id);
  }
  return unrestricted ? null : scoped;
}

/** Empty functionIds means the duty covers every program function. */
export function dutyCoversFunction(assignments: ProgramDutyAssignment[],
  functionId: string): boolean {
  return assignments.some((assignment) =>
    (assignment.functionIds ?? []).length === 0 ||
    assignment.functionIds!.includes(functionId));
}

/** A projection must be refreshed when any contributing scope can shrink. */
export function programProjectionExpiresAt(access: ProgramAccess,
  assignments: ProgramDutyAssignment[]): number | null {
  if (access.role === "manager") return null;
  if (assignments.length === 0) {
    throw new HttpsError("permission-denied", "No duties authorize this view.");
  }
  return Math.min(staffTimestampMillis(access.grant!.expiresAt),
    ...assignments.map((assignment) => assignment.expiresAtMillis));
}

/** Archived programs are read-only pending retention; the dedicated
 *  unarchiveProgram callable is the only way back. Mutation handlers call
 *  this after requireProgramAccess/requireProgramManager; read paths skip it
 *  so staff surfaces keep working through the grace window and afterward. */
export function requireProgramMutable(
  program: Pick<OrganizerProgramDocument, "status">
): void {
  if (program.status === "archived") {
    throw new HttpsError(
      "failed-precondition",
      "This program is archived and read-only. Restore it to make changes."
    );
  }
}

export function assertRevision(actual: number, expected: number | undefined):
  void {
  if (expected !== undefined && actual !== expected) {
    throw new HttpsError(
      "aborted",
      "Record changed since you loaded it. Reload and retry."
    );
  }
}

export function nextRevision(current: number | undefined,
  now: FirebaseFirestore.Timestamp): number {
  return Math.max((current ?? 0) + 1, now.toMillis());
}
