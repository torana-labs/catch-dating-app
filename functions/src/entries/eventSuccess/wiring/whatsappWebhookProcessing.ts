import {onDocumentCreated} from "firebase-functions/v2/firestore";
import {ProgramWhatsappDeliveryStore} from
  "../../../domain/programmes/programWhatsappDeliveryStore";
import {
  consumeEventAssistanceWhatsappEvent,
  type ProgramReceiptConsumer,
} from "../../../domain/live/eventSuccess/operations/whatsappWebhookProcessing";

export const programReceiptConsumer: ProgramReceiptConsumer = (db, clock) =>
  new ProgramWhatsappDeliveryStore(db, clock);

export const onEventAssistanceWhatsappEventCreated = onDocumentCreated({
  document: "organizerMessagingWebhookEvents/{eventId}", retry: true,
  timeoutSeconds: 60,
}, (event) =>
  consumeEventAssistanceWhatsappEvent(event, programReceiptConsumer));
