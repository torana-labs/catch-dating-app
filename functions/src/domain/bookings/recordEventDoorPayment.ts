import * as admin from "firebase-admin";
import {HttpsError} from "firebase-functions/v2/https";
import {
  prepareDoorPaymentIn,
} from "../payments/attestedPayments/doorPaymentStore";
import {callable, type CallableSpec} from
  "../../platform/callables/callable";
import {eventTeam, type SignedInActor} from "../../platform/callables/policies";
import {requireEventOperatorPermission} from
  "../../platform/access/eventOperatorAuthority";
import {eventOrganizerId, eventOrganizerRef, requireEventOrganizer} from
  "../../platform/access/eventOrganizers";
import type {RecordDoorPaymentCallableResponse} from
  "../../platform/generated/recordDoorPaymentCallableResponse";
import type {RecordEventDoorPaymentCallablePayload} from
  "../../platform/generated/recordEventDoorPaymentCallablePayload";
import {validateRecordEventDoorPaymentCallablePayload} from
  "../../platform/generated/validators/recordEventDoorPaymentInput";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {readRecord} from
  "../../platform/records/checkedReads";
import {validateEventAttendeeDocument} from
  "../../platform/generated/validators/eventAttendeeDocument";
import {validateEventDocument} from
  "../../platform/generated/validators/eventDocument";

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
    policy: eventTeam,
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
        const event = readRecord(eventSnap, validateEventDocument);
        const organizer = requireEventOrganizer(
          await tx.get(eventOrganizerRef(db, event)), event);
        await requireEventOperatorPermission({db, organizer, event,
          eventId: data.eventId, actorUid: actor.uid,
          permission: "setAttendance", now, transaction: tx});
        const attendeeSnap = await tx.get(attendeeRef);
        const attendee = attendeeSnap.exists ?
          readRecord(attendeeSnap, validateEventAttendeeDocument) : null;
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
