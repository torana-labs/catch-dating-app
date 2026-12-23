import {onDocumentCreated} from "firebase-functions/v2/firestore";
import {ProgramWhatsappDeliveryStore} from
  "../../programs/programWhatsappDeliveryStore";
import {
  consumeEventAssistanceWhatsappEvent,
  type ProgramReceiptConsumer,
} from "../operations/whatsappWebhookProcessing";

export const programReceiptConsumer: ProgramReceiptConsumer = (db, clock) =>
  new ProgramWhatsappDeliveryStore(db, clock);

export const onEventAssistanceWhatsappEventCreated = onDocumentCreated({
  document: "organizerMessagingWebhookEvents/{eventId}", retry: true,
  timeoutSeconds: 60,
}, (event) =>
  consumeEventAssistanceWhatsappEvent(event, programReceiptConsumer));
