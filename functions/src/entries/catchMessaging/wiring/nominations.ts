import {getAuth} from "firebase-admin/auth";
import {onDocumentCreated, onDocumentUpdated} from
  "firebase-functions/v2/firestore";
import {defaultListingApprovalDeps} from "../../../domain/supply/listingApproval";
import {listingSuppressionHmacKey} from "../../../platform/listingSuppressions/registry";
import {autoPublishNominatedListing} from
  "../../../domain/supply/supplyIntake/autoPublish";
import {
  defaultMessageNominationDeps,
  whatsappNominationSteps,
} from "../../../domain/supply/supplyIntake/messageNominations";
import {
  answerFinishedNomination,
  type PublishNominatedListing,
} from "../../../domain/messaging/catchMessaging/listingReadyReply";
import {CATCH_RECEIPTS} from "../../../domain/messaging/catchMessaging/whatsappEndpointStops";
import {consumeCatchWhatsappReceipt} from "../../../domain/messaging/catchMessaging/whatsappReceiptConsumer";

export const onCatchWhatsappWebhookEventCreated = onDocumentCreated({
  document: `${CATCH_RECEIPTS}/{eventId}` as const,
  maxInstances: 2, concurrency: 10, retry: true,
  // Message nominations reach the do-not-list check in Supply Intake.
  secrets: [listingSuppressionHmacKey],
}, (event) => consumeCatchWhatsappReceipt(event, (db) =>
  whatsappNominationSteps(defaultMessageNominationDeps(db,
    (uid) => getAuth().getUser(uid)))));

const publishNominatedListing: PublishNominatedListing =
  (requestId, state) => autoPublishNominatedListing({
    ...defaultListingApprovalDeps,
    getUser: (uid) => getAuth().getUser(uid),
  }, requestId, state);

export const onMessageNominationListingReady = onDocumentUpdated({
  document: "supplyIntakeRequests/{requestId}", maxInstances: 2, retry: true,
  // Auto-publishing approves the listing, which checks the do-not-list
  // registry.
  secrets: [listingSuppressionHmacKey],
}, (event) => answerFinishedNomination(event, publishNominatedListing));
