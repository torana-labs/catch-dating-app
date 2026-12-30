// The Functions this area deploys. src/index.ts re-exports this file
// (read by functions/scripts/functionExports.cjs).

export {catchWhatsappWebhook} from "../../domain/messaging/catchMessaging/whatsappWebhook";
export {adminSendCatchWhatsappReply} from
  "../../domain/messaging/catchMessaging/whatsappReplyHandlers";
export {onCatchWhatsappWebhookEventCreated,
  onMessageNominationListingReady} from "./wiring/nominations";
