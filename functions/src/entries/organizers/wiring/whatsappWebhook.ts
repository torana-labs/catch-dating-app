import {onDocumentCreated} from "firebase-functions/v2/firestore";
import {programWhatsappSteps} from "../../../domain/programmes/whatsappSteps";
import {consumeOrganizerMessagingWebhookEvent} from
  "../../../domain/messaging/organizerWhatsappWebhook";

export const onOrganizerMessagingWebhookEventCreated = onDocumentCreated(
  {document: "organizerMessagingWebhookEvents/{eventId}", retry: true},
  (event) => consumeOrganizerMessagingWebhookEvent(event, programWhatsappSteps)
);
