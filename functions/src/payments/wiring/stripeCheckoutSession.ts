import {requireActiveCrossPathsPairHold} from
  "../../domain/connections/pairHoldValidation";
import {
  type CreateStripeCheckoutSessionDeps,
  createStripeCheckoutSessionHandler,
  stripeCheckoutBookingDeps,
} from "../createStripeCheckoutSession";
import {stripeSecretKey} from "../stripe";
import {eligibleGuests} from "../../platform/callables/policies";
import {validateCreateStripeCheckoutSessionCallablePayload} from
  "../../shared/generated/validators/createStripeCheckoutSessionInput";
import {callableWithSecrets} from "../../platform/callables/callable";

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
