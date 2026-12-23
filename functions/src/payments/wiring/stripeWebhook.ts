import {onRequest} from "firebase-functions/v2/https";
import {releaseCrossPathsPairHold} from "../../crossPaths/pairHolds";
import {preparePairPlan} from "../../domain/connections/pairPlanBooking";
import {stripeSecretKey, stripeWebhookSecret} from "../stripe";
import {handleStripeLedgerEvent} from "../stripe/stripeLedgerWebhook";
import {
  serveStripeWebhook,
  stripeWebhookBookingDeps,
  type StripeWebhookDeps,
} from "../stripeWebhook";

export const stripeWebhookDeps: StripeWebhookDeps = {
  ...stripeWebhookBookingDeps,
  ledgerEvent: handleStripeLedgerEvent,
  preparePairPlan,
  releasePairHold: releaseCrossPathsPairHold,
};

export const stripeWebhook = onRequest(
  {secrets: [stripeSecretKey, stripeWebhookSecret]},
  (request, response) => serveStripeWebhook(request, response,
    stripeWebhookSecret.value(), stripeWebhookDeps)
);
