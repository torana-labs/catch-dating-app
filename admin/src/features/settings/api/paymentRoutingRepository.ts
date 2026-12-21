import {managePaymentRoutingPolicy} from "../../../shared/api/adminApi";
import type {
  RoutingPolicy,
  RoutingReplacement,
  RoutingScope,
} from "../controllers/paymentRoutingForm";

/**
 * Catch's routing default for every market (null) or one country's market
 * policy; organizer overrides are not edited here.
 */
export function loadAppPaymentRouting(countryIsoCode: RoutingScope = null):
  Promise<RoutingPolicy> {
  return managePaymentRoutingPolicy({action: "read", organizerId: null,
    ...(countryIsoCode === null ? {} : {countryIsoCode}),
    expectedRevision: null, formFee: null, eventAdmission: null,
    hostMembership: null});
}

export function replaceAppPaymentRouting(
  payload: RoutingReplacement
): Promise<RoutingPolicy> {
  return managePaymentRoutingPolicy(payload);
}
