import {Timestamp} from "firebase-admin/firestore";
import {onboardedConnectionId} from "../../payments/hostPaymentAccounts";
import type {PaymentRoutingSnapshot} from "../../payments/paymentRouting";
import {actorUid, org, type Store} from "../seatAuthority/seatTestFixture";

export const phone = "+919999999999";
export const uid = "recipient1";
export const now = 2000;
/** Connects the organizer to Razorpay Route and routes event payments there. */
export function putSeatCheckoutRoute(store: Store):
  {routing: PaymentRoutingSnapshot; bindingId: string} {
  const bindingId = onboardedConnectionId(org, "razorpayRoute", "test");
  store.put(`organizerPaymentConnections/${bindingId}`, {
    organizerId: org, provider: "razorpay",
    connection: "linkedAccount", mode: "test", status: "ready",
    accountId: "acc_host", publicToken: null, secretVersionResource: null,
    tokenExpiresAt: null, webhookId: null, webhookUrl: null,
    webhookVerifiedAt: null, connectedByUid: actorUid, revision: 1,
    refreshLeaseUntil: null, createdAt: Timestamp.fromMillis(now),
    updatedAt: Timestamp.fromMillis(now),
    disconnectedAt: null, lastErrorCode: null,
    onboarding: {country: "IN",
      defaultCurrency: "INR", chargesEnabled: true, payoutsEnabled: true,
      detailsSubmitted: true, status: "complete", disabledReason: null,
      requirementsCurrentlyDue: [], requirementsPastDue: [],
      requirementsPendingVerification: [], razorpayProductId: "accprod_host",
      lastProviderEventId: null},
  });
  const selection = {route: "razorpayRoute" as const, mode: "test" as const,
    currency: "INR", merchantCountry: "IN"};
  store.put("paymentRoutingPolicies/app", {scope: "app", organizerId: null,
    revision: 1, updatedAt: Timestamp.fromMillis(now), formFee: null,
    eventAdmission: selection});
  const routing: PaymentRoutingSnapshot = {version: 1, organizerId: org,
    purpose: "eventAdmission", amountMinor: 10000, selection,
    policySource: "app", appRevision: 1, organizerRevision: 0,
    bindingId, merchantAccountId: "acc_platform",
    destinationAccountId: "acc_host", checkoutKey: "rzp_test_platform",
    configurationVersion: "projects/catch-test/secrets/PLATFORM/versions/1",
    transferAmountMinor: 9500, settlementHold: true};
  return {routing, bindingId};
}
