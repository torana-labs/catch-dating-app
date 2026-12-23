import * as admin from "firebase-admin";
import {HttpsError} from "firebase-functions/v2/https";
import {
  prepareDoorPaymentIn,
} from "../payments/attestedPayments/doorPaymentStore";
import {callable, type CallableSpec} from
  "../platform/callables/callable";
import {type SignedInActor, signedIn} from
  "../platform/callables/policies";
import {requireEventOperatorPermission} from
  "../shared/eventOperatorAuthority";
import {eventOrganizerId, eventOrganizerRef, requireEventOrganizer} from
  "../shared/eventOrganizers";
import type {EventAttendeeDocument, EventDocument} from
  "../shared/generated/firestoreAdminTypes";
import type {RecordDoorPaymentCallableResponse} from
  "../shared/generated/recordDoorPaymentCallableResponse";
import type {RecordEventDoorPaymentCallablePayload} from
  "../shared/generated/recordEventDoorPaymentCallablePayload";
import {validateRecordEventDoorPaymentCallablePayload} from
  "../shared/generated/validators/recordEventDoorPaymentInput";
import {checkRateLimit} from "../shared/rateLimit";
import {requireDoc} from "../shared/validation";

export interface EventDoorPaymentDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
  now: () => FirebaseFirestore.Timestamp;
}

const defaultDeps: EventDoorPaymentDeps = {
  firestore: () => admin.firestore(),
  checkRateLimit,
  now: () => admin.firestore.Timestamp.now(),
};

/**
 * Records cash or a transfer taken from an attendee at an event's door.
 * Anyone who may check guests in at that door may record it. An event or
 * attendee cancelled before an offline device sent the entry still takes
 * it: the money changed hands either way.
 *
 * The attendee points at the payment, and carries its amount as revenue,
 * only when nothing else is recorded there: a second payment keeps its own
 * record and never replaces the first.
 */
export function eventDoorPaymentSpec(
  deps: EventDoorPaymentDeps = defaultDeps,
): CallableSpec<RecordEventDoorPaymentCallablePayload, SignedInActor,
  RecordDoorPaymentCallableResponse> {
  return {
    name: "recordEventDoorPayment",
    policy: signedIn,
    input: validateRecordEventDoorPaymentCallablePayload,
    handle: async ({data, actor}) => {
      const db = deps.firestore();
      await deps.checkRateLimit(db, actor.uid, "recordEventDoorPayment", {
        maxRequests: 60, windowMs: 60 * 1000,
      });
      const now = deps.now();
      const attendeeRef = db.collection("eventAttendees")
        .doc(data.attendeeId);
      return db.runTransaction(async (tx) => {
        const eventSnap = await tx.get(
          db.collection("events").doc(data.eventId));
        if (!eventSnap.exists) {
          throw new HttpsError("not-found", "Event not found.");
        }
        const event = requireDoc<EventDocument>(eventSnap, "EventDocument");
        const organizer = requireEventOrganizer(
          await tx.get(eventOrganizerRef(db, event)), event);
        await requireEventOperatorPermission({db, organizer, event,
          eventId: data.eventId, actorUid: actor.uid,
          permission: "setAttendance", now, transaction: tx});
        const attendeeSnap = await tx.get(attendeeRef);
        const attendee = attendeeSnap.exists ?
          requireDoc<EventAttendeeDocument>(attendeeSnap,
            "EventAttendeeDocument") : null;
        if (attendee?.eventId !== data.eventId) {
          throw new HttpsError("not-found", "Attendee not found.");
        }
        const prepared = await prepareDoorPaymentIn({db, tx,
          subject: {kind: "eventDoor", attendeeId: data.attendeeId,
            operationId: data.clientOperationId},
          organizerId: eventOrganizerId(event), organizer,
          eventId: data.eventId, priceCurrency: event.currency ?? null,
          entry: data, actorUid: actor.uid, now});
        prepared.apply();
        if (!prepared.result.alreadyRecorded &&
            (attendee.payment ?? null) === null) {
          const {payment, result} = prepared;
          tx.update(attendeeRef, {
            payment: {paymentId: result.paymentId, method: payment.method,
              confirmation: payment.confirmation},
            ...((attendee.revenueAmountMinor ?? null) !== null ? {} : {
              revenueAmountMinor: payment.amountMinor,
              revenueCurrency: payment.currency,
              // No source means the organizer attested it; installed Host
              // apps cannot read a row whose source is "hostAttested".
              revenueSource: null,
              revenueAllocation: "perAttendee",
              revenueOrderReference: null, revenueOrderAmountMinor: null}),
            updatedAt: now,
          });
        }
        return prepared.result;
      });
    },
  };
}

export const recordEventDoorPayment = callable(eventDoorPaymentSpec());
