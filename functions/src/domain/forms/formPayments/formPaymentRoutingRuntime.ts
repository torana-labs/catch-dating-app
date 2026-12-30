import {selectionServesRouteMarket, PAYMENT_ROUTE_RULES} from
  "../../../platform/payments/paymentRoutes";
import {GUEST_PAYMENTS} from "../../payments/guestPayments";
import {watchConnectionAuthorization} from
  "../../payments/formPayments/razorpayAuthorizationRevocation";
import {HttpsError} from "firebase-functions/v2/https";
import type {OrganizerFormPaymentDocument as Payment} from
  "../../../platform/generated/firestoreAdminTypes";
import {readPaymentRoute, assertPaymentRouteSnapshot,
  type PaymentRoutingSnapshot} from "../../payments/paymentRouting";
import {prepareCollectionRouting, loadRazorpayPlatformProfile,
  collectionRoutingDefaults as defaults,
  type CollectionRoutingDeps as RoutingDeps} from
  "../../payments/collectionRouting";
import {FormPaymentProcessor} from "./formPaymentProcessor";
import {RazorpayRouteProvider} from "../../payments/formPayments/razorpayRouteProvider";
import {RazorpayRouteFormAuthority, readReadyRouteAccount} from
  "../../payments/formPayments/razorpayRouteFormAuthority";
import {KhaltiCheckoutProvider} from "../../payments/khalti/khaltiCheckoutProvider";
import {KhaltiFormAuthority} from "../../payments/formPayments/khaltiFormAuthority";
import {khaltiCollectionReady} from "../../payments/khalti/khaltiCollection";
import {StripeFormAuthority} from "../../payments/formPayments/stripeFormAuthority";
import {defaultStripeMerchantDeps, isStripeRoute, stripeCheckoutFor,
  stripeCollectionReady} from "../../payments/stripe/stripeCollection";
import type {HostedCheckoutPage} from "../../payments/khalti/khaltiCheckoutProvider";
import {paysOnHostedPage} from "../../payments/checkout/nextAction";
import {BRAND} from "../../../platform/generated/brand";
import {type FormPaymentAuthority} from "../../payments/formPayments/formPaymentAuthority";
import {readRecord} from
  "../../../platform/records/checkedReads";
import {validateOrganizerFormPaymentDocument} from
  "../../../platform/generated/validators/organizerFormPaymentDocument";

export interface FormPaymentExecution {
  processor: FormPaymentProcessor;
  authority?: FormPaymentAuthority;
}
/** Forms retain their existing OAuth fallback only when no policy is set. */
export async function prepareFormPaymentRouting(input: {
  db: FirebaseFirestore.Firestore; paymentId: string; organizerId: string;
  connectionId: string | null; amountPaise: number;
}, deps: RoutingDeps = defaults):
  Promise<{snapshot: PaymentRoutingSnapshot; runtime: FormPaymentExecution}> {
  const snapshot = await prepareCollectionRouting({
    db: input.db, organizerId: input.organizerId, purpose: "formFee",
    connectionId: input.connectionId, amountMinor: input.amountPaise}, deps);
  const runtime = await executionForSnapshot(input.db, input.paymentId,
    snapshot, deps);
  return {snapshot, runtime};
}

/** Pinned provider and authority are always resolved together, per payment. */
export async function formPaymentExecutionFor(input: {
  db: FirebaseFirestore.Firestore; paymentId: string; payment: Payment;
}, deps: RoutingDeps = defaults): Promise<FormPaymentExecution> {
  const {db, paymentId, payment} = input;
  if (!payment.routing) {
    // Compatibility for the existing, necessarily OAuth-only ledger shape.
    if (!payment.connectionId) unavailable();
    const runtime = await deps.oauth();
    return {processor: new FormPaymentProcessor({...runtime, db,
      provider: watchConnectionAuthorization(runtime.provider,
        payment.connectionId),
      boundPaymentId: paymentId})};
  }
  assertPaymentRouteSnapshot(payment.routing, {
    organizerId: payment.organizerId,
    purpose: "formFee", currency: payment.currency,
    amountMinor: payment.amountPaise});
  const hosted = paysOnHostedPage(payment.routing) ?
    {receipt: payment.receipt, page: await formReturnPage(db, payment)} :
    undefined;
  return executionForSnapshot(db, paymentId, payment.routing, deps, hosted);
}

/**
 * Where a hosted checkout returns the guest: the public form they paid from,
 * which asks the server for the payment's status.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {Payment} payment The form payment.
 * @return {Promise<HostedCheckoutPage>} The return page.
 */
async function formReturnPage(db: FirebaseFirestore.Firestore,
  payment: Payment): Promise<HostedCheckoutPage> {
  const form = (await db.collection("organizerForms").doc(payment.formId)
    .get()).data();
  const publicFormId = form?.publicFormId;
  if (form?.organizerId !== payment.organizerId ||
      typeof publicFormId !== "string") unavailable();
  return {
    returnUrl: new URL(`/f/${encodeURIComponent(publicFormId)}/`,
      BRAND.web.origin).toString(),
    websiteUrl: new URL("/", BRAND.web.origin).toString(),
    title: payment.description,
    expiresAtMillis: payment.checkoutExpiresAt.toMillis(),
  };
}

async function executionForSnapshot(db: FirebaseFirestore.Firestore,
  paymentId: string, snapshot: PaymentRoutingSnapshot, deps: RoutingDeps,
  hosted?: {receipt: string; page: HostedCheckoutPage}):
  Promise<FormPaymentExecution> {
  assertPaymentRouteSnapshot(snapshot, {organizerId: snapshot.organizerId,
    purpose: "formFee", currency: snapshot.selection.currency});
  if (snapshot.selection.route === "razorpayOAuth") {
    const runtime = await deps.oauth(snapshot.configurationVersion);
    if (runtime.mode !== snapshot.selection.mode) unavailable();
    // A 401 on the organizer's token means it revoked Catch's access.
    return {processor: new FormPaymentProcessor({...runtime, db,
      provider: watchConnectionAuthorization(runtime.provider,
        snapshot.bindingId),
      boundPaymentId: paymentId, expectedRouting: snapshot})};
  }
  if (snapshot.selection.route === "nepalDirect" &&
      snapshot.provider === "khalti") {
    // Before a payment exists (route preparation) only the authority is
    // used; its provider has no page and cannot open a checkout.
    const authority = new KhaltiFormAuthority(db, snapshot);
    const provider = new KhaltiCheckoutProvider({
      mode: snapshot.selection.mode, receipt: hosted?.receipt ?? "",
      page: hosted?.page ?? null});
    return {authority, processor: new FormPaymentProcessor({db, provider,
      authority, boundPaymentId: paymentId, expectedRouting: snapshot})};
  }
  if (isStripeRoute(snapshot.selection.route)) {
    // Stripe returns a guest who paid and one who left to the same form.
    const page = hosted?.page;
    const {provider, resolve} = stripeCheckoutFor(snapshot, {
      receipt: hosted?.receipt ?? "",
      page: page ? {successUrl: page.returnUrl, cancelUrl: page.returnUrl,
        title: page.title, expiresAtMillis: page.expiresAtMillis} : null},
    deps.stripe ?? defaultStripeMerchantDeps);
    const authority = new StripeFormAuthority(db, snapshot, resolve);
    return {authority, processor: new FormPaymentProcessor({db, provider,
      authority, boundPaymentId: paymentId, expectedRouting: snapshot})};
  }
  if (snapshot.selection.route !== "razorpayRoute") unavailable();
  const profile = await deps.platform(snapshot.configurationVersion);
  const authority = new RazorpayRouteFormAuthority(db, snapshot, profile);
  const provider = new RazorpayRouteProvider({keyId: profile.keyId,
    keySecret: profile.keySecret, mode: profile.mode, terms: {
      paymentAmountMinor: snapshot.amountMinor,
      destinationAccountId: snapshot.destinationAccountId!,
      transferAmountMinor: snapshot.transferAmountMinor!,
      settlementHold: snapshot.settlementHold!,
      currency: snapshot.selection.currency,
    }});
  return {authority, processor: new FormPaymentProcessor({db, provider,
    authority, boundPaymentId: paymentId, expectedRouting: snapshot})};
}

function unavailable(): never {
  throw new HttpsError("failed-precondition",
    "The selected payment collection route is not ready.");
}

/** Recovery does not depend on current routing configuration. */
export function routedFormPaymentProcessor(db: FirebaseFirestore.Firestore) {
  return {reconcile: async (paymentId: string, providerPaymentId?: string) => {
    const payment = readRecord(await db
      .collection(GUEST_PAYMENTS).doc(paymentId).get(),
      validateOrganizerFormPaymentDocument);
    const {processor} = await formPaymentExecutionFor({db, paymentId, payment});
    return processor.reconcile(paymentId, providerPaymentId);
  }};
}

/** Safe Host setup projection without fallback to another route. */
export async function formPaymentCollectionSetup(input: {
  db: FirebaseFirestore.Firestore; organizerId: string;
}, deps: RoutingDeps = defaults): Promise<{
  route: "disabled" | PaymentRoutingSnapshot["selection"]["route"];
  mode: "test" | "live" | null; currency: string | null; ready: boolean;
} | null> {
  let selected;
  try {
    selected = await readPaymentRoute({...input, purpose: "formFee",
      legacySelection: {route: "razorpayOAuth", mode: "test",
        ...PAYMENT_ROUTE_RULES.razorpayOAuth.domestic!}});
  } catch {
    return {route: "disabled", mode: null, currency: null, ready: false};
  }
  if (selected.policySource === "legacy") return null;
  const {route, mode, currency, merchantCountry} = selected.selection;
  const result = {route, mode, currency, ready: false};
  if (!selectionServesRouteMarket({route, currency, merchantCountry})) {
    return result;
  }
  try {
    if (route === "razorpayRoute") {
      const profile = await deps.platform(deps.platformVersion());
      if (profile.mode !== mode) return result;
      const {account} = await readReadyRouteAccount({...input, mode});
      await deps.verifyDestination(profile, account.providerAccountId,
        account.razorpayProductId);
      return {...result, ready: true};
    }
    if (route === "razorpayOAuth") {
      const runtime = await deps.oauth();
      return {...result, ready: runtime.mode === mode};
    }
    if (route === "nepalDirect") {
      return {...result, ready: await khaltiCollectionReady(input.db,
        {organizerId: input.organizerId, mode})};
    }
    if (isStripeRoute(route)) {
      return {...result, ready: await stripeCollectionReady(input.db,
        {organizerId: input.organizerId, mode,
          market: {currency, merchantCountry}})};
    }
  } catch {
    return result;
  }
  return result;
}

export function loadFormPlatformProfile(configurationVersion: string) {
  return loadRazorpayPlatformProfile(configurationVersion);
}
