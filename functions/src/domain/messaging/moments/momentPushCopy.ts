import type {Firestore} from "firebase-admin/firestore";
import {
  eventActivityNotificationCopy,
  eventFeedbackNotificationCopy,
  type ActivityNotificationType,
} from "../../../platform/push/notifications";
import type {MomentDefinition} from "./momentModel";
import {readRecordIfAny} from
  "../../../platform/records/checkedReads";
import {validateEventDocument} from
  "../../../platform/generated/validators/eventDocument";

export const ACTIVITY_TYPES: ReadonlySet<string> = new Set([
  "message", "match", "eventReminder", "eventSignup", "waitlistPromotion",
  "waitlistOffer", "waitlistOfferExpiring", "waitlistOfferExpired",
  "eventCancelled", "eventUpdated", "organizerUpdate",
  "formResponse", "crossPathsInvitation", "crossPathsInvitationAccepted",
  "crossPathsInvitationDeclined", "crossPathsPlanCancelled",
]);

/** The words a push moment sends: its event's copy, or the moment's name. */
export async function momentPushCopy(
  db: Firestore,
  moment: MomentDefinition,
): Promise<{title: string; body: string}> {
  if (moment.scope.kind === "event" &&
      moment.action.kind === "push" &&
      moment.action.notificationType === "eventFeedback") {
    const event = readRecordIfAny(await db.collection("events")
      .doc(moment.scope.eventId).get(),
      validateEventDocument);
    if (event) {
      return eventFeedbackNotificationCopy(event,
        await organizerName(db, event.organizerId));
    }
  }
  if (moment.scope.kind === "event" &&
      moment.action.kind === "push" &&
      ACTIVITY_TYPES.has(moment.action.notificationType)) {
    const eventSnap = await db.collection("events")
      .doc(moment.scope.eventId).get();
    const event = readRecordIfAny(eventSnap, validateEventDocument);
    if (event) {
      return eventActivityNotificationCopy(
        moment.action.notificationType as ActivityNotificationType, event);
    }
  }
  return {title: moment.name, body: ""};
}

async function organizerName(
  db: Firestore,
  organizerId: unknown,
): Promise<string | null> {
  if (typeof organizerId !== "string" || organizerId.length === 0) {
    return null;
  }
  const name = (await db.collection("organizers").doc(organizerId).get())
    .data()?.name;
  return typeof name === "string" && name.trim() ? name.trim() : null;
}
