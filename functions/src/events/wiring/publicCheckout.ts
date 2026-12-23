import {onCall} from "firebase-functions/v2/https";
import {recordPublicCheckoutAdContext} from
  "../../acquisition/adConversionContext";
import {stripeSecretKey} from "../../payments/stripe";
import {appCheckCallableOptionsWithSecrets} from
  "../../shared/callableOptions";
import {
  managePublicEventCheckoutHandler,
  publicCheckoutDefaults,
  type PublicCheckoutDeps,
} from "../publicRegistration/callables";

export const publicCheckoutDeps: PublicCheckoutDeps = {
  ...publicCheckoutDefaults,
  adContext: recordPublicCheckoutAdContext,
};

// A checkout runs its saved route, which may be Stripe.
export const managePublicEventCheckout = onCall(
  appCheckCallableOptionsWithSecrets([stripeSecretKey], {
    timeoutSeconds: 120,
    maxInstances: 10,
    concurrency: 10,
  }),
  (request) => managePublicEventCheckoutHandler(request,
    publicCheckoutDeps),
);
