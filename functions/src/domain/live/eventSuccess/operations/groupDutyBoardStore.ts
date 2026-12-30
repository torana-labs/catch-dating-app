import {HttpsError} from "firebase-functions/v2/https";
import type {DocumentSnapshot, Firestore, Transaction} from
  "firebase-admin/firestore";
import {runAssistanceTransaction} from
  "../../../../platform/records/transactionCallback";
import {eventStaffGrantId, staffTimestampMillis} from
  "../../../../platform/access/eventOperatorAuthority";
import type {EventGroupDutiesCallableResponse as Response} from
  "../../../../platform/generated/eventGroupDutiesCallableResponse";
import {validateGetEventGroupDutiesCallablePayload} from
  "../../../../platform/generated/validators/getEventGroupDutiesInput";
import {validateEventGroupDutiesCallableResponse} from
  "../../../../platform/generated/validators/eventGroupDutiesOutput";
import {eventSuccessPrimitivesFor} from "../../../formats/formatPrimitives";
import {accountabilityResponse} from "./accountabilityStore";
import {checkpointResponse, destinationCheckpointId} from
  "./checkpointRecords";
import {readCheckpoint} from "./checkpointReader";
import {readGroupProgressState} from "./groupProgressReader";
import {invalidSource, ProgressContext} from "./groupProgressSource";
import {groupProgressResponse} from "./groupProgressStore";
import {currentGroupDuty, denied, groupDutySource, parseStaff} from
  "./groupStaffAuthority";
import {guestCollections, guestIdentity, requireDocumentId} from
  "./guestRecords";
import {currentMembership, MEMBERSHIPS, membershipIdentity,
  membershipSourceState} from "./membershipReader";
import {readRecord} from
  "../../../../platform/records/checkedReads";
import {validateEventDocument} from
  "../../../../platform/generated/validators/eventDocument";

/** More checked-in guests than this in one group is refused, never cut. */
export const MAX_DUTY_GUESTS = 1000;
const WHOLE_EVENT = "event:whole";
type Group = Response["groups"][number];

/**
 * What one staff member may see at an event: the groups they hold a duty for
 * now, and nothing about the others. Only the caller's own staff record
 * decides which groups are read, so no input can name another person or
 * group. A guest is a name and a visit review; every command the answer leads
 * to checks the duty again in its own transaction.
 */
export class EventGroupDutyBoardStore {
  constructor(private readonly db: Firestore,
    private readonly clock: () => number = Date.now) {}

  async get(actorUid: string, input: unknown): Promise<Response> {
    if (!validateGetEventGroupDutiesCallablePayload(input)) {
      throw new HttpsError("invalid-argument", "Invalid staff duty scope.");
    }
    const {context} = input;
    requireDocumentId(context.organizerId);
    requireDocumentId(context.eventId);
    return runAssistanceTransaction(this.db, async (tx) => {
      const [staffSnap, eventSnap, planSnap] = await tx.getAll(
        this.db.collection("eventStaffGrants")
          .doc(eventStaffGrantId(context.eventId, actorUid)),
        this.db.collection("events").doc(context.eventId),
        this.db.collection("eventSuccessPlans").doc(context.eventId));
      // Someone with no staff record learns nothing about the event itself.
      if (!staffSnap.exists) throw denied();
      const staff = parseStaff(staffSnap.data(), context, actorUid,
        this.clock());
      const groups: Group[] = [];
      for (const {groupId} of staff?.groupDuties ?? []) {
        const state = await readGroupProgressState(this.db, tx, context,
          groupId, this.clock);
        const event = readRecord(state.eventSnapshot, validateEventDocument);
        const source = groupDutySource(context, groupId, event,
          state.eventSnapshot.createTime);
        const duty = source.configured ?
          currentGroupDuty(staff, groupId, source.hash, state.now) : null;
        if (!duty) continue;
        const access = {role: "groupLead" as const,
          validUntil: duty.validUntil, permissions: duty.permissions};
        const checkpointId =
          destinationCheckpointId(state.progress?.destination);
        const checkpoint = state.progress && checkpointId !== null ?
          checkpointResponse("read", await readCheckpoint(this.db, tx,
            {context, groupId, checkpointId,
              progressRevision: state.progress.revision}, this.clock)) : null;
        groups.push({groupId, label: groupLabel(event, groupId),
          duty: duty.duty, validUntil: duty.validUntil,
          progress: groupProgressResponse("read",
            {...state, access, actorUid}),
          checkpoint: checkpoint && {...checkpoint,
            view: {...checkpoint.view, reporterOptions: null}},
          guests: await this.guests(tx, context, groupId, eventSnap,
            planSnap)});
      }
      const now = this.clock();
      if (!Number.isSafeInteger(now)) throw invalidSource();
      const live = groups.filter((group) => now < group.validUntil);
      if (live.length === 0) throw denied();
      const event = eventSnap.data()!;
      const value: Response = {context, eventTitle: event.name?.trim() || null,
        eventEndsAt: staffTimestampMillis(event.endTime), serverTime: now,
        groups: live};
      if (!validateEventGroupDutiesCallableResponse(value)) {
        throw invalidSource();
      }
      return value;
    });
  }

  /** The group's checked-in guests by name: accepted members, or everyone. */
  private async guests(tx: Transaction, context: ProgressContext,
    groupId: string, eventSnap: DocumentSnapshot,
    planSnap: DocumentSnapshot): Promise<Group["guests"]> {
    const attendees = await this.attendees(tx, context, groupId);
    const guests: Group["guests"] = [];
    for (let offset = 0; offset < attendees.length; offset += 100) {
      const batch = attendees.slice(offset, offset + 100);
      const rows = await tx.getAll(...batch.flatMap(({id}) => [
        this.db.collection(guestCollections.guests)
          .doc(guestIdentity(context, id)),
        this.db.collection(MEMBERSHIPS)
          .doc(membershipIdentity({context, attendeeId: id}))]));
      for (const [i, attendeeSnap] of batch.entries()) {
        const attendeeId = attendeeSnap.id;
        const member = membershipSourceState({scope: {context, attendeeId},
          eventSnap, attendeeSnap, planSnap, guestSnap: rows[i * 2],
          memberSnap: rows[i * 2 + 1], now: this.clock()});
        if (member.attendee.status !== "checkedIn" ||
            groupId !== WHOLE_EVENT && (!currentMembership(member) ||
              member.membership?.accepted?.groupId !== groupId)) continue;
        const sweeps = eventSuccessPrimitivesFor(member.event.eventFormat)
          .accountability === "sweep";
        guests.push({attendeeId, displayName: member.attendee.displayName,
          accountability: sweeps ? accountabilityResponse("read", {
            scope: {context, groupId, attendeeId}, member,
            checkpoint: null}) : null});
      }
    }
    return guests.sort((a, b) => a.displayName.localeCompare(b.displayName) ||
      a.attendeeId.localeCompare(b.attendeeId));
  }

  private async attendees(tx: Transaction, context: ProgressContext,
    groupId: string): Promise<DocumentSnapshot[]> {
    const attendees = this.db.collection("eventAttendees");
    if (groupId === WHOLE_EVENT) {
      const found = await tx.get(attendees
        .where("eventId", "==", context.eventId)
        .where("status", "==", "checkedIn").limit(MAX_DUTY_GUESTS + 1));
      return bounded(found.docs);
    }
    const members = bounded((await tx.get(this.db.collection(MEMBERSHIPS)
      .where("context.eventId", "==", context.eventId)
      .where("accepted.groupId", "==", groupId)
      .limit(MAX_DUTY_GUESTS + 1))).docs);
    const snapshots: DocumentSnapshot[] = [];
    for (let offset = 0; offset < members.length; offset += 100) {
      snapshots.push(...await tx.getAll(...members.slice(offset, offset + 100)
        .map((member) => attendees.doc(member.data().attendeeId as string))));
    }
    return snapshots.filter((snapshot) => snapshot.exists);
  }
}

function bounded<T>(rows: T[]): T[] {
  if (rows.length > MAX_DUTY_GUESTS) {
    throw new HttpsError("resource-exhausted",
      "This group has more guests than the staff screen can show.");
  }
  return rows;
}

function groupLabel(event: Parameters<typeof groupDutySource>[2],
  groupId: string): string | null {
  return event.eventFormat?.activityDetails?.routePlan?.paceGroups
    ?.find((group) => group.id === groupId)?.label ?? null;
}
