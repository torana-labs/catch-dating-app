import {onRequest} from "firebase-functions/v2/https";
import {releaseCrossPathsPairHold} from "../../../domain/connections/crossPaths/pairHolds";
import {preparePairPlan} from "../../../domain/connections/pairPlanBooking";
import {stripeSecretKey, stripeWebhookSecret} from "../../../domain/payments/stripe";
import {handleStripeLedgerEvent} from "../../../domain/forms/stripe/stripeLedgerWebhook";
import {
  serveStripeWebhook,
  stripeWebhookBookingDeps,
  type StripeWebhookDeps,
} from "../../../domain/bookings/stripeWebhook";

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
