import {recordPublicCheckoutAdContext} from
  "../../../domain/supply/acquisition/adConversionContext";
import {stripeSecretKey} from "../../../domain/payments/stripe";
import {
  managePublicEventCheckoutHandler,
  publicCheckoutDefaults,
  type PublicCheckoutDeps,
} from "../../../domain/bookings/publicRegistration/callables";
import {eligibleGuests, withPhone} from "../../../platform/callables/policies";
import {validateManagePublicEventCheckoutCallablePayload} from
  "../../../platform/generated/validators/managePublicEventCheckoutInput";
import {callableWithSecrets} from "../../../platform/callables/callable";

export const publicCheckoutDeps: PublicCheckoutDeps = {
  ...publicCheckoutDefaults,
  adContext: recordPublicCheckoutAdContext,
};

// A checkout runs its saved route, which may be Stripe.
export const managePublicEventCheckout = callableWithSecrets(
  [stripeSecretKey],
  {
    timeoutSeconds: 120,
    maxInstances: 10,
    concurrency: 10,
  },
  {
    name: "managePublicEventCheckout",
    policy: withPhone(eligibleGuests),
    input: validateManagePublicEventCheckoutCallablePayload,
    handler: (request) => managePublicEventCheckoutHandler(request,
      publicCheckoutDeps),
  },
);
