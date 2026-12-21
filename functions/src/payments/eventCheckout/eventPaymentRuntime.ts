import {watchConnectionAuthorization} from
  "../formPayments/razorpayAuthorizationRevocation";
import {HttpsError} from "firebase-functions/v2/https";
import {assertPaymentRouteSnapshot} from "../paymentRouting";
import {collectionRoutingDefaults,
  assertCollectionBindingReady,
  type CollectionRoutingDeps} from "../collectionRouting";
import {RazorpayRouteProvider} from "../formPayments/razorpayRouteProvider";
import type {EventPaymentAuthority, EventPaymentProcessorDeps} from
  "./eventPaymentProcessor";
import type {EventPaymentState} from "./eventPaymentState";
import type {PaymentRoutingSnapshot} from "../paymentRouting";
import type {PaymentCurrency} from "../../platform/paymentRoutes";
import {KhaltiCheckoutProvider, type KhaltiCheckoutPage} from
  "../khalti/khaltiCheckoutProvider";
import {resolveKhaltiMerchant} from "../khalti/khaltiCollection";
import {defaultStripeMerchantDeps, isStripeRoute, stripeCheckoutFor} from
  "../stripe/stripeCollection";

/**
 * The page a hosted checkout sends the guest to and back from, whichever
 * provider runs it. The return URL names the payment, so the page asks the
 * server for its status; the hold's end bounds the provider's own page.
 */
export interface HostedCheckoutPage extends KhaltiCheckoutPage {
  /** When the payment's hold ends. */
  expiresAtMillis: number;
}

/** Recovery loads the frozen configuration, regardless of today's default. */
export async function eventPaymentProviderFor(input: {
  db: FirebaseFirestore.Firestore; routing: PaymentRoutingSnapshot;
  organizerId: string; currency: PaymentCurrency; amountPaise: number;
  receipt: string;
  /** Where a hosted checkout returns the guest. Absent for runtimes that
   * only recover or settle existing payments. */
  page?: HostedCheckoutPage | null;
}, deps: CollectionRoutingDeps = collectionRoutingDefaults) {
  const {db, routing: snapshot, organizerId, currency, amountPaise} = input;
  assertPaymentRouteSnapshot(snapshot, {organizerId,
    purpose: "eventAdmission", currency, amountMinor: amountPaise});
  let provider: EventPaymentProcessorDeps<EventPaymentState>["provider"];
  let resolve: EventPaymentAuthority["resolve"];
  if (snapshot.selection.route === "razorpayRoute") {
    const profile = await deps.platform(snapshot.configurationVersion);
    if (profile.mode !== snapshot.selection.mode ||
        profile.platformAccountId !== snapshot.merchantAccountId ||
        profile.keyId !== snapshot.checkoutKey || !snapshot.settlementHold) {
      unavailable();
    }
    provider = new RazorpayRouteProvider({keyId: profile.keyId,
      keySecret: profile.keySecret, mode: profile.mode, terms: {
        paymentAmountMinor: snapshot.amountMinor,
        destinationAccountId: snapshot.destinationAccountId!,
        transferAmountMinor: snapshot.transferAmountMinor!,
        settlementHold: true, currency: snapshot.selection.currency}});
    resolve = async () => ({accountId: profile.platformAccountId,
      mode: profile.mode, authorizationHandle: profile.keyId,
      checkoutKey: profile.keyId, expiresAtMillis: Number.MAX_SAFE_INTEGER});
  } else if (snapshot.selection.route === "razorpayOAuth") {
    const runtime = await deps.oauth(snapshot.configurationVersion);
    if (runtime.mode !== snapshot.selection.mode) unavailable();
    // A 401 on the organizer's token means it revoked Catch's access.
    provider = watchConnectionAuthorization(runtime.provider,
      snapshot.bindingId);
    resolve = async () => {
      const credential = await runtime.credentials.access({
        organizerId: snapshot.organizerId, connectionId: snapshot.bindingId,
        accountId: snapshot.merchantAccountId, mode: snapshot.selection.mode});
      if (credential.accountId !== snapshot.merchantAccountId ||
          credential.mode !== snapshot.selection.mode ||
          credential.token.publicToken !== snapshot.checkoutKey ||
          credential.token.expiresAt <= Date.now()) unavailable();
      return {accountId: credential.accountId, mode: credential.mode,
        authorizationHandle: credential.token.accessToken,
        checkoutKey: credential.token.publicToken,
        expiresAtMillis: credential.token.expiresAt};
    };
  } else if (snapshot.selection.route === "nepalDirect" &&
      snapshot.provider === "khalti") {
    provider = new KhaltiCheckoutProvider({mode: snapshot.selection.mode,
      receipt: input.receipt, page: input.page ?? null});
    resolve = () => resolveKhaltiMerchant(db, snapshot);
  } else if (isStripeRoute(snapshot.selection.route)) {
    const page = input.page;
    ({provider, resolve} = stripeCheckoutFor(snapshot, {
      receipt: input.receipt,
      // Stripe returns a guest who paid and one who left to the same page.
      page: page ? {successUrl: page.returnUrl, cancelUrl: page.returnUrl,
        title: page.title, expiresAtMillis: page.expiresAtMillis} : null},
    deps.stripe ?? defaultStripeMerchantDeps));
  } else {
    unavailable();
  }
  const authority: EventPaymentAuthority = {resolve,
    assertReady: (tx) => assertCollectionBindingReady({db, tx,
      snapshot, nowMillis: Date.now()})};
  return {db, routing: snapshot, authority, provider};
}
function unavailable(): never {
  throw new HttpsError("failed-precondition", "Payment route is unavailable.");
}
