import type {OrganizerMessagingWebhookEventDocument} from
  "../../platform/generated/organizerMessagingWebhookEventDocument";

/**
 * Saves how event assistance processed a queued webhook event. The caller
 * read the event in this transaction and passes every field back.
 */
export function stageAssistanceProcessing(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  eventId: string,
  event: OrganizerMessagingWebhookEventDocument
): void {
  tx.set(db.collection("organizerMessagingWebhookEvents").doc(eventId), event);
}
