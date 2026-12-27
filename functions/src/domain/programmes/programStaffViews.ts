import type {
  OrganizerProgramDocument,
  ProgramStaffGrantDocument,
  ProgramStaffViewDocument,
} from "../../platform/generated/firestoreAdminTypes";
import {staffTimestampMillis} from "../../platform/access/eventOperatorAuthority";
import {
  activeProgramDuties,
  programOwnerAuthorizationDeadline,
  programStaffGrantId,
} from "../../platform/access/programAuthority";

export const programStaffViewsCollection = "programStaffViews";

/** programStaffViews document id: one row per programme and staff member. */
export const programStaffViewId = programStaffGrantId;

/**
 * One staff member's row for the administrators' staff list, exactly the
 * member row the retired listProgramStaff callable returned, with the
 * clock-dependent status replaced by the facts it derives from (see the
 * contract).
 * @param {OrganizerProgramDocument} program The programme.
 * @param {string} programId The programme document id.
 * @param {ProgramStaffGrantDocument} grant The staff grant.
 * @param {number} nowMillis The evaluation time.
 * @return {ProgramStaffViewDocument|null} The row, or null when the grant
 *   does not belong to the programme and account its id names.
 */
export function programStaffView(program: OrganizerProgramDocument,
  programId: string, grant: ProgramStaffGrantDocument,
  nowMillis: number): ProgramStaffViewDocument | null {
  if (grant.programId !== programId ||
      grant.organizerId !== program.organizerId) return null;
  let deadline: number | null;
  try {
    deadline = programOwnerAuthorizationDeadline(program, grant);
  } catch {
    deadline = null;
  }
  const activeFromMillis = grant.programAuthorization?.approvedAtMillis ?? 0;
  let activeUntilMillis: number | null = null;
  if (deadline !== null) {
    // Authority starts at the approval instant, so evaluate from there on.
    const live = activeProgramDuties(grant,
      Math.max(nowMillis, activeFromMillis));
    if (live.length > 0) {
      activeUntilMillis = Math.max(...live.map((a) => a.expiresAtMillis));
    }
  }
  return {programId, organizerId: grant.organizerId, uid: grant.uid,
    displayName: grant.displayName ?? null,
    phoneLastFour: grant.phoneLastFour ?? null,
    duties: grant.duties.map((assignment) => ({...assignment,
      expiresAtMillis: Number.isSafeInteger(assignment.expiresAtMillis) &&
        assignment.expiresAtMillis > 0 ? assignment.expiresAtMillis : 1})),
    revoked: grant.status === "revoked" || grant.revokedAt != null ||
      grant.revokedBy != null,
    ownerApproved: deadline !== null, activeFromMillis, activeUntilMillis,
    expiresAtMillis: staffTimestampMillis(grant.expiresAt),
    revision: grant.revision, version: 1};
}
