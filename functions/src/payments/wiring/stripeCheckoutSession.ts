import {onCall} from "firebase-functions/v2/https";
import {requireActiveCrossPathsPairHold} from
  "../../domain/connections/pairHoldValidation";
import {appCheckCallableOptionsWithSecrets} from
  "../../shared/callableOptions";
import {
  type CreateStripeCheckoutSessionDeps,
  createStripeCheckoutSessionHandler,
  stripeCheckoutBookingDeps,
} from "../createStripeCheckoutSession";
import {stripeSecretKey} from "../stripe";

export const stripeCheckoutDeps: CreateStripeCheckoutSessionDeps = {
  ...stripeCheckoutBookingDeps,
  requirePairHold: requireActiveCrossPathsPairHold,
};

export const createStripeCheckoutSession = onCall(
  appCheckCallableOptionsWithSecrets([stripeSecretKey]),
  (request) => createStripeCheckoutSessionHandler(request, stripeCheckoutDeps)
);
