import {HttpsError} from "firebase-functions/v2/https";
import type {DocumentSnapshot} from "firebase-admin/firestore";
import {operationContentHash as hash} from "../../platform/operations/durableActions";
import {organizerCan, type OrganizerNeed} from
  "../../platform/access/organizerPermissions";
import type {OrganizerDocument} from
  "../../platform/generated/firestoreAdminTypes";
import type {GetEventAttendanceDispositionCallablePayload as Scope} from
  "../../platform/generated/getEventAttendanceDispositionCallablePayload";
import {validateEventDocument} from
  "../../platform/generated/validators/eventDocument";
import {validateEventAttendeeDocument} from
  "../../platform/generated/validators/eventAttendeeDocument";
import {validateOrganizerDocument} from
  "../../platform/generated/validators/organizerDocument";
import {validateEventSuccessPlanDocument} from
  "../../platform/generated/validators/eventSuccessPlanDocument";
import {validateEventAttendanceDispositionDocument} from
  "../../platform/generated/validators/eventAttendanceDispositionDocument";
import {guestIdentity, parseGuest, guestSourceFactsFromSnapshots} from
  "./eventSuccess/operations/guestRecords";
import {invalidSource} from "./eventSuccess/operations/groupProgressSource";
import {DispositionSource, dispositionIdentity} from
  "./attendanceDispositionPolicy";
import {requireDoc} from "../../platform/callables/validation";

export const dispositionCollections = {records: "eventAttendanceDispositions",
  receipts: "eventAttendanceDispositionReceipts"} as const;

/**
 * Shared authority and source validation for individual and roster reviews.
 * Running the door covers marking who came; a report that is only read may
 * ask for something else.
 */
export function attendanceEventAuthority(actorUid: string,
  context: Scope["context"], eventSnap: DocumentSnapshot,
  organizerSnap: DocumentSnapshot, planSnap: DocumentSnapshot,
  need: OrganizerNeed = "door") {
  const source = attendanceEventSource(context, eventSnap, organizerSnap,
    planSnap);
  if (!organizerCan(
    requireDoc<OrganizerDocument>(organizerSnap, "OrganizerDocument"), actorUid, need)) {
    throw new HttpsError("permission-denied",
      "Only an organizer manager can review attendance closeout.");
  }
  return source;
}

/**
 * Source validation without an actor, for the server's own roster report:
 * the event, its organizer and its plan, when there is one.
 * @param {Scope["context"]} context The live event context.
 * @param {DocumentSnapshot} eventSnap The event.
 * @param {DocumentSnapshot} organizerSnap Its organizer.
 * @param {DocumentSnapshot} planSnap Its Event Success plan, if any.
 * @return {object} The validated sources.
 */
export function attendanceEventSource(context: Scope["context"],
  eventSnap: DocumentSnapshot, organizerSnap: DocumentSnapshot,
  planSnap: DocumentSnapshot) {
  const event = eventSnap.data();
  const organizer = organizerSnap.data();
  const plan = planSnap.data() ?? null;
  if (!validateEventDocument(event) ||
      event.organizerId !== context.organizerId ||
      !validateOrganizerDocument(organizer) ||
      (plan !== null && (!validateEventSuccessPlanDocument(plan) ||
        plan.eventId !== context.eventId ||
        (plan.organizerId) !== context.organizerId))) {
    throw invalidSource();
  }
  return {context, event, plan, eventSnap, planGeneration: planSnap.createTime};
}

export function attendanceDispositionStateFromSnapshots(
  authority: ReturnType<typeof attendanceEventAuthority>,
  attendeeSnap: DocumentSnapshot, guestSnap: DocumentSnapshot,
  recordSnap: DocumentSnapshot, now: number) {
  const {context, event, plan, eventSnap, planGeneration} = authority;
  const attendeeId = attendeeSnap.id;
  const attendee = attendeeSnap.data();
  const id = dispositionIdentity(context, attendeeId);
  if (!validateEventAttendeeDocument(attendee) ||
      attendee.eventId !== context.eventId ||
      attendee.organizerId !== context.organizerId ||
      !Number.isSafeInteger(now) || now < 0) throw invalidSource();
  const facts = guestSourceFactsFromSnapshots(context, attendeeId,
    eventSnap, attendeeSnap);
  const guest = guestSnap.exists ? parseGuest(guestSnap.data()) : null;
  if (guest && (guest.guestId !== guestIdentity(context, attendeeId) ||
      guest.updatedAt > now)) throw invalidSource();
  const record = recordSnap.data() ?? null;
  if (record !== null &&
      (!validateEventAttendanceDispositionDocument(record) ||
        record.dispositionId !== id || record.attendeeId !== attendeeId ||
        hash(record.context) !== hash(context) || record.recordedAt > now)) {
    throw invalidSource();
  }
  const source: DispositionSource = {context, attendeeId, event, attendee,
    plan, planGeneration, guest, facts, now};
  return {id, source, record};
}
