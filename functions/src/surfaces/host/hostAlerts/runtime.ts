import * as admin from "firebase-admin";
import * as logger from "firebase-functions/logger";
import {onDocumentCreated, onDocumentWritten} from "firebase-functions/v2/firestore";
import {onSchedule} from "firebase-functions/v2/scheduler";
import {
  defaultHostLeadTemplateDeps,
  sendHostAppLinkForLead,
  sendHostLeadWelcomeForLead,
} from "../../../domain/sales/waitlist/hostLeadTemplates";
import {platformEmailProvider} from "../../../platform/email/platformEmailProvider";
import {
  alertOnListingRequest,
  alertOnOrganizerClaim,
  alertOnSalesIntent,
  alertOnSupportMessage,
  alertOnWalkthroughBooking,
  summariseOverflow,
  type OperatorAlertDeps,
} from "./delivery";

/**
 * Staff alerts for new support conversations, leads, walkthrough bookings,
 * page claims and listing requests (court orders included). Everything is
 * switched off until billingNoticeSettings/platform carries operatorAlerts
 * with enabled true (docs/data_contracts.md, "Operator alerts"),
 * so deploying these Functions emails nobody. The email credential is the
 * pinned catch.transactional-email-credential/v1 version that settings
 * document already names for bill notices.
 */
export const defaultOperatorAlertDeps: OperatorAlertDeps = {
  db: () => admin.firestore(),
  now: Date.now,
  emailSender: platformEmailProvider,
  warn: (message, fields) => logger.warn(message, fields),
};

// One instance each keeps a burst under the email provider's request rate;
// retried events are safe because each source has one receipt.
export const alertOperatorOnSupportMessage = onDocumentCreated({
  document: "supportConversations/{conversationId}/messages/{messageId}",
  retry: true, maxInstances: 1, timeoutSeconds: 60,
}, async (event) => {
  await alertOnSupportMessage(defaultOperatorAlertDeps,
    event.params.conversationId, event.params.messageId);
});

// Before the alert, Catch's WhatsApp number answers the lead
// (domain/sales/waitlist/hostLeadTemplates.ts): a "Text me the link" lead gets the Host
// app link (off unless CATCH_WHATSAPP_HOST_APP_LINK_ENABLED) and a host
// enquiry gets the welcome (off unless
// CATCH_WHATSAPP_HOST_LEAD_WELCOME_ENABLED). A lead fits at most one. Each
// send never throws and is claimed once per lead, so a retry for the alert
// never sends it again.
export const alertOperatorOnSalesLead = onDocumentCreated({
  document: "salesInboundIntents/{intentId}",
  retry: true, maxInstances: 1, timeoutSeconds: 60,
}, async (event) => {
  const intentId = event.params.intentId;
  await sendHostAppLinkForLead(defaultHostLeadTemplateDeps, intentId);
  await sendHostLeadWelcomeForLead(defaultHostLeadTemplateDeps, intentId);
  await alertOnSalesIntent(defaultOperatorAlertDeps, intentId);
});

export const alertOperatorOnWalkthroughBooking = onDocumentCreated({
  document: "walkthroughBookings/{bookingId}",
  retry: true, maxInstances: 1, timeoutSeconds: 60,
}, async (event) => {
  await alertOnWalkthroughBooking(defaultOperatorAlertDeps,
    event.params.bookingId);
});

// A claim made again after a rejection rewrites its document, so this listens
// for a claim becoming pending rather than for a new document.
export const alertOperatorOnOrganizerClaim = onDocumentWritten({
  document: "organizerClaimRequests/{requestId}",
  retry: true, maxInstances: 1, timeoutSeconds: 60,
}, async (event) => {
  if (event.data?.after.get("status") !== "pending" ||
      event.data.before.get("status") === "pending") return;
  await alertOnOrganizerClaim(defaultOperatorAlertDeps, event.params.requestId);
});

export const alertOperatorOnListingRequest = onDocumentCreated({
  document: "takedownRequests/{requestId}",
  retry: true, maxInstances: 1, timeoutSeconds: 60,
}, async (event) => {
  await alertOnListingRequest(defaultOperatorAlertDeps, event.params.requestId);
});

export const summariseOperatorAlertOverflow = onSchedule({
  schedule: "2 * * * *", timeZone: "Asia/Kolkata", timeoutSeconds: 120,
  maxInstances: 1, retryCount: 0,
}, async () => {
  await summariseOverflow(defaultOperatorAlertDeps);
});
