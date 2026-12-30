import {HttpsError} from "firebase-functions/v2/https";
import type {Firestore, Transaction} from "firebase-admin/firestore";
import {operationContentHash} from "../../../../platform/operations/durableActions";
import {organizerCan} from
  "../../../../platform/access/organizerPermissions";
import {eventStaffGrantId, staffTimestampMillis} from
  "../../../../platform/access/eventOperatorAuthority";
import type {OrganizerDocument, EventStaffGrantDocument as Staff} from
  "../../../../platform/generated/firestoreAdminTypes";
import type {EventDocument} from "../../../../platform/generated/eventDocument";
import {validateEventDocument} from
  "../../../../platform/generated/validators/eventDocument";
import {validateOrganizerDocument} from
  "../../../../platform/generated/validators/organizerDocument";
import {validateEventStaffGrantDocument} from
  "../../../../platform/generated/validators/eventStaffGrantDocument";
import {ProgressContext, invalidSource, timestampEvidence} from
  "./groupProgressSource";
import {requireDocumentId} from "./guestRecords";

import {GROUP_PERMISSIONS, GROUP_DUTY_PERMISSIONS, GroupPermission} from
  "./groupDutyPolicy";
export {GROUP_DUTY_PERMISSIONS, GroupPermission} from
  "./groupDutyPolicy";

/** Routine attendance, progress and schedule changes preserve a duty. */
export function groupDutySource(context: ProgressContext, groupId: string,
  event: Pick<EventDocument, "eventFormat">, generation: unknown) {
  requireDocumentId(context.eventId);
  requireDocumentId(context.organizerId);
  requireDocumentId(groupId);
  if (!event.eventFormat) throw invalidSource();
  const route = event.eventFormat.activityDetails?.routePlan;
  const groups = route?.paceGroups ?? [];
  if (new Set(groups.map((g) => g.id)).size !== groups.length) {
    throw invalidSource();
  }
  const group = groupId === "event:whole" ? {kind: "wholeEvent"} :
    route?.groupStrategy === "paceGroups" ?
      groups.find((g) => g.id === groupId) ?? null : null;
  return {configured: group !== null,
    paceGroup: group !== null && groupId !== "event:whole",
    hash: operationContentHash([
      context, groupId, timestampEvidence(generation),
      event.eventFormat.activityKind,
      route?.groupStrategy ?? null, group])};
}

export function parseStaff(value: unknown, context: ProgressContext,
  uid: string, now: number): Staff | null {
  if (value === undefined) return null;
  if (!validateEventStaffGrantDocument(value) || value.uid !== uid ||
      value.eventId !== context.eventId ||
      value.organizerId !== context.organizerId ||
      staffTimestampMillis(value.createdAt) >
        staffTimestampMillis(value.updatedAt) ||
      staffTimestampMillis(value.updatedAt) > now ||
      new Set((value.groupDuties ?? []).map((d) => d.groupId)).size !==
        (value.groupDuties ?? []).length ||
      (value.groupDuties ?? []).some((d) => d.grantedAtMillis > now ||
        d.expiresAtMillis <= d.grantedAtMillis)) throw invalidSource();
  return value as unknown as Staff;
}

export async function readGroupDutySource(db: Firestore, tx: Transaction,
  context: ProgressContext, groupId: string, clock: () => number) {
  requireDocumentId(context.eventId);
  requireDocumentId(context.organizerId);
  requireDocumentId(groupId);
  const [eventSnap, organizerSnap] = await tx.getAll(
    db.collection("events").doc(context.eventId),
    db.collection("organizers").doc(context.organizerId));
  const event = eventSnap.data();
  const organizer = organizerSnap.data();
  if (!validateEventDocument(event) ||
      event.organizerId !== context.organizerId ||
      !validateOrganizerDocument(organizer)) throw invalidSource();
  const now = clock();
  if (!Number.isSafeInteger(now) || now < 0) throw invalidSource();
  return {event, organizer: organizer as unknown as OrganizerDocument,
    source: groupDutySource(context, groupId, event, eventSnap.createTime),
    now};
}

/** Scoped duties do not inherit the legacy event-wide operator permissions. */
export async function requireGroupPermission(db: Firestore, tx: Transaction,
  context: ProgressContext, groupId: string, actorUid: string,
  permission: GroupPermission, clock: () => number) {
  const state = await readGroupDutySource(db, tx, context, groupId, clock);
  if (!state.source.configured) throw denied();
  if (organizerCan(state.organizer, actorUid, "door")) {
    return {role: "eventLead" as const, validUntil: Number.MAX_SAFE_INTEGER,
      permissions: GROUP_PERMISSIONS};
  }
  const snap = await tx.get(db.collection("eventStaffGrants")
    .doc(eventStaffGrantId(context.eventId, actorUid)));
  const now = clock();
  if (!Number.isSafeInteger(now) || now < state.now) throw invalidSource();
  const staff = parseStaff(snap.data(), context, actorUid, now);
  const duty = currentGroupDuty(staff, groupId, state.source.hash, now);
  if (!duty?.permissions.includes(permission)) throw denied();
  return {role: "groupLead" as const, validUntil: duty.validUntil,
    permissions: duty.permissions};
}

/** One person's duty for one group while it is in force, else null. */
export function currentGroupDuty(staff: Staff | null, groupId: string,
  sourceHash: string, now: number) {
  const saved = staff?.groupDuties?.find((d) => d.groupId === groupId);
  if (!staff || !saved || staff.status !== "active" ||
      saved.sourceHash !== sourceHash) return null;
  const validUntil = Math.min(saved.expiresAtMillis,
    staffTimestampMillis(staff.expiresAt));
  const permissions: readonly GroupPermission[] =
    GROUP_DUTY_PERMISSIONS[saved.duty];
  return now < validUntil ? {duty: saved.duty, validUntil, permissions} : null;
}

export function denied(): HttpsError {
  return new HttpsError("permission-denied",
    "This account has no current duty for this group action.");
}
