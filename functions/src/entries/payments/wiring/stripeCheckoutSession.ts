import {requireActiveCrossPathsPairHold} from
  "../../../domain/connections/pairHoldValidation";
import {
  type CreateStripeCheckoutSessionDeps,
  createStripeCheckoutSessionHandler,
  stripeCheckoutBookingDeps,
} from "../../../domain/bookings/createStripeCheckoutSession";
import {stripeSecretKey} from "../../../domain/payments/stripe";
import {eligibleGuests} from "../../../platform/callables/policies";
import {validateCreateStripeCheckoutSessionCallablePayload} from
  "../../../platform/generated/validators/createStripeCheckoutSessionInput";
import {callableWithSecrets} from "../../../platform/callables/callable";

export const stripeCheckoutDeps: CreateStripeCheckoutSessionDeps = {
  ...stripeCheckoutBookingDeps,
  requirePairHold: requireActiveCrossPathsPairHold,
};

export const createStripeCheckoutSession = callableWithSecrets(
  [stripeSecretKey],
  {},
  {
    name: "createStripeCheckoutSession",
    policy: eligibleGuests,
    input: validateCreateStripeCheckoutSessionCallablePayload,
    handler: (request) =>
      createStripeCheckoutSessionHandler(request, stripeCheckoutDeps),
  },
);
