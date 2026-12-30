import {logger} from "firebase-functions";
import type {HostEventAccountabilityViewDocument as ViewDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {validateEventDocument} from
  "../../../platform/generated/validators/eventDocument";
import {validateEventAttendeeDocument} from
  "../../../platform/generated/validators/eventAttendeeDocument";
import {eventSuccessPrimitivesFor} from "../../../domain/formats/formatPrimitives";
import {accountabilityState} from
  "../../../domain/live/eventSuccess/operations/accountabilityProjection";
import {operableEvent} from "./movementViewSupport";
import {isAssistanceId} from "./support/ids";
import {parsing, SourceInvalidError} from "./support/sourceInvalid";
import {planViewWrite, ViewOutcome} from "./support/viewWrite";
import {
  accountabilityViewsCollection,
  defaultGuestViewDeps,
  GuestViewDeps,
  readManagerMembership,
} from "./guestViewSupport";
import {readCopy} from
  "../../../platform/records/checkedReads";
import {validateHostEventAccountabilityViewDocument} from
  "../../../platform/generated/validators/hostEventAccountabilityViewDocument";

export function accountabilityViewId(eventId: string, attendeeId: string) {
  return `${eventId}_${attendeeId}`;
}

/**
 * Re-evaluates one guest's sweep accountability view (the scope
 * {context, groupId: event:whole, attendeeId}) in one transaction: the event,
 * the attendee, the organizer, the event success plan, the guest's episode
 * and membership, as the retired getEventAssistanceAccountability read them.
 * Deleted when the attendee or the event is gone, or the format has no sweep.
 * A source that fails validation records invalidSource and keeps the
 * previous view; nothing it causes throws.
 */
export async function reconcileAccountabilityView(
  db: FirebaseFirestore.Firestore,
  eventId: string,
  attendeeId: string,
  deps: GuestViewDeps = defaultGuestViewDeps
): Promise<ViewOutcome> {
  const id = accountabilityViewId(eventId, attendeeId);
  const outcome = await db.runTransaction(async (tx):
    Promise<ViewOutcome> => {
    const viewRef = db.collection(accountabilityViewsCollection).doc(id);
    const [viewSnap, eventSnap, attendeeSnap] = await tx.getAll(viewRef,
      db.collection("events").doc(eventId),
      db.collection("eventAttendees").doc(attendeeId));
    const previous = viewSnap.exists ? readCopy(viewSnap,
      validateHostEventAccountabilityViewDocument) : null;
    const event = eventSnap.data();
    const attendee = attendeeSnap.data();
    const operable = operableEvent(eventId, event);
    if (!operable || !attendee || attendee.eventId !== eventId ||
        !isAssistanceId(attendeeId) ||
        eventSuccessPrimitivesFor(event!.eventFormat).accountability !==
          "sweep") {
      if (viewSnap.exists) tx.delete(viewRef);
      return {kind: "removed", existed: viewSnap.exists};
    }
    const {context} = operable;
    const nowStamp = deps.now();
    const now = nowStamp.toMillis();
    const keys = {accountabilityViewId: id, eventId,
      organizerId: context.organizerId, attendeeId};
    let view: NonNullable<ViewDocument["view"]>;
    try {
      const member = await parsing(!validateEventDocument(event) ? "events" :
        !validateEventAttendeeDocument(attendee) ? "eventAttendees" :
          "eventAssistanceGuests", () => readManagerMembership(db, tx,
        {context, attendeeId}, now));
      view = accountabilityState({scope: {context, groupId: "event:whole",
        attendeeId}, member, checkpoint: null});
    } catch (error) {
      if (!(error instanceof SourceInvalidError)) throw error;
      const plan = planViewWrite(previous, {schemaVersion: 1 as const,
        ...keys, sourceCoverage: "invalidSource" as const,
        incompleteSource: error.source, view: previous?.view ?? null},
      nowStamp);
      if (!plan.unchanged) tx.set(viewRef, plan.document);
      return {kind: "invalidSource", source: error.source,
        detail: error.detail, revision: plan.revision,
        written: !plan.unchanged};
    }
    const plan = planViewWrite(previous, {schemaVersion: 1 as const, ...keys,
      sourceCoverage: "complete" as const, incompleteSource: null, view},
    nowStamp);
    if (plan.unchanged) return {kind: "unchanged", revision: plan.revision};
    tx.set(viewRef, plan.document);
    return {kind: "complete", revision: plan.revision};
  });
  // Logged once per committed evaluation, not once per transaction attempt.
  if (outcome.kind === "invalidSource") {
    logger.error("Live accountability view read an invalid source.", {
      eventId, attendeeId, source: outcome.source, detail: outcome.detail});
  }
  return outcome;
}
