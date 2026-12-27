import {HttpsError} from "firebase-functions/v2/https";
import type {PaymentRoute, PaymentRouteBinding, PaymentRouteSelection,
  PaymentRoutingSnapshot} from "../paymentRouting";
import type {CheckoutMerchant} from "../checkout/checkoutProcessor";
import {findOnboardedConnection, onboardedConnectionId,
  stripeModeFromKey, type OnboardedConnection, type PaymentMode} from
  "../hostPaymentAccounts";
import {stripeSecretKey} from "../stripe";
import {paymentsCatalog} from "../../../platform/generated/paymentsCatalog";
import {currencyForCountry, marketForIdOrAlias} from
  "../../../platform/locations/marketConfig";
import {STRIPE_API_VERSION, type StripeCheckoutClient} from
  "./stripeCheckoutClient";
import {StripeCheckoutProvider, type StripeChargeTerms,
  type StripeCheckoutPage} from "./stripeCheckoutProvider";
import {atSourceFeeMinor} from "../commercialTerms/terms";

/**
 * How the Stripe routes collect through an organizer's Stripe Connect
 * account (#2956). The account is onboarded by Stripe's hosted onboarding
 * and lives at organizerPaymentConnections/{organizerId}_stripe_{mode}. A
 * direct charge runs on that account; a destination charge runs on Catch's
 * platform account and transfers the organizer's share to it. Either way
 * the routing snapshot binds the payment to that one connection.
 */
export type StripeRoute = Extract<PaymentRoute,
  "stripeConnectDirect" | "stripeConnectDestination">;

/** Names the Stripe API version a payment was prepared against. */
export const STRIPE_CONFIGURATION_VERSION =
  `stripe-checkout-${STRIPE_API_VERSION}`;

/** The merchant a destination charge is made on: Catch's own platform
 * account, which the platform key acts as. Stripe needs no id for it. */
export const STRIPE_PLATFORM_MERCHANT = "stripePlatform";

const ACCOUNT_ID = /^acct_[A-Za-z0-9]+$/u;

export function isStripeRoute(route: string): route is StripeRoute {
  return route === "stripeConnectDirect" ||
    route === "stripeConnectDestination";
}

/** The account a ready connection charges or pays out to. */
function readyAccount(connection: OnboardedConnection | null): string {
  if (!connection) unavailable();
  const {onboarding} = connection;
  if (connection.connection !== "hostedOnboarding" ||
      connection.provider !== "stripe" || connection.status !== "ready" ||
      connection.disconnectedAt || connection.lastErrorCode ||
      typeof connection.accountId !== "string" ||
      !ACCOUNT_ID.test(connection.accountId) ||
      onboarding.status !== "complete" || !onboarding.chargesEnabled ||
      !onboarding.payoutsEnabled || onboarding.disabledReason ||
      onboarding.requirementsCurrentlyDue.length > 0 ||
      onboarding.requirementsPastDue.length > 0) unavailable();
  return connection.accountId;
}

/**
 * The organizer's ready Stripe account in a mode, in a market Stripe serves:
 * the organizer's own market, the account's country and the selection's
 * country all agree, and the selection charges in that country's currency.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {object} input The organizer, mode and selected market.
 * @return {Promise<object>} The connection id and its `acct_` id.
 */
async function readReadyStripeAccount(db: FirebaseFirestore.Firestore,
  input: {organizerId: string; mode: PaymentMode;
    market: Pick<PaymentRouteSelection, "currency" | "merchantCountry">;
    tx?: FirebaseFirestore.Transaction}):
  Promise<{connectionId: string; accountId: string}> {
  const {organizerId, mode, market, tx} = input;
  const organizerRef = db.collection("organizers").doc(organizerId);
  const [{connection}, organizerSnap] = await Promise.all([
    findOnboardedConnection(db, organizerId, "stripe", mode, tx),
    tx ? tx.get(organizerRef) : organizerRef.get()]);
  const accountId = readyAccount(connection);
  const marketId = organizerSnap.data()?.locationMarketId;
  const organizerCountry = marketForIdOrAlias(
    typeof marketId === "string" ? marketId : undefined)?.countryIsoCode;
  const country = market.merchantCountry;
  if (!(paymentsCatalog.providers.stripe.countries as readonly string[])
    .includes(country) || organizerCountry !== country ||
      connection!.onboarding.country !== country ||
      currencyForCountry(country) !== market.currency) unavailable();
  return {connectionId: onboardedConnectionId(organizerId, "stripe", mode),
    accountId};
}

/**
 * What a new payment on a Stripe route is bound to. A destination charge
 * also needs the organizer's share, which the caller computes from the
 * frozen commercial terms.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {object} input The organizer, the selection and, for a destination
 *   charge, the organizer's share.
 * @return {Promise<PaymentRouteBinding>} The routing binding.
 */
export async function prepareStripeBinding(db: FirebaseFirestore.Firestore,
  input: {organizerId: string; mode: PaymentMode; route: StripeRoute;
    market: Pick<PaymentRouteSelection, "currency" | "merchantCountry">;
    transferAmountMinor?: number | null}):
  Promise<PaymentRouteBinding> {
  const {connectionId, accountId} = await readReadyStripeAccount(db, input);
  const base = {bindingId: connectionId, checkoutKey: null,
    configurationVersion: STRIPE_CONFIGURATION_VERSION};
  if (input.route === "stripeConnectDirect") {
    return {...base, merchantAccountId: accountId,
      destinationAccountId: null, transferAmountMinor: null,
      settlementHold: null};
  }
  const transfer = input.transferAmountMinor;
  if (typeof transfer !== "number" || !Number.isSafeInteger(transfer) ||
      transfer < 1) unavailable();
  // Stripe pays the transfer out on the organizer's own schedule; Catch
  // holds no settlement of its own.
  return {...base, merchantAccountId: STRIPE_PLATFORM_MERCHANT,
    destinationAccountId: accountId, transferAmountMinor: transfer,
    settlementHold: false};
}

/** Whether a new payment on a Stripe route could start for the organizer. */
export async function stripeCollectionReady(db: FirebaseFirestore.Firestore,
  input: {organizerId: string; mode: PaymentMode;
    market: Pick<PaymentRouteSelection, "currency" | "merchantCountry">}):
  Promise<boolean> {
  try {
    await readReadyStripeAccount(db, input);
    return true;
  } catch {
    return false;
  }
}

/** The organizer's `acct_` id a snapshot charges or pays out to. */
function boundAccount(snapshot: PaymentRoutingSnapshot): string {
  const route = snapshot.selection.route;
  const account = route === "stripeConnectDirect" ?
    snapshot.merchantAccountId : snapshot.destinationAccountId;
  if (!isStripeRoute(route) || snapshot.provider !== undefined ||
      snapshot.configurationVersion !== STRIPE_CONFIGURATION_VERSION ||
      snapshot.checkoutKey !== null || typeof account !== "string" ||
      !ACCOUNT_ID.test(account) ||
      snapshot.bindingId !== onboardedConnectionId(snapshot.organizerId,
        "stripe", snapshot.selection.mode) ||
      (route === "stripeConnectDestination" &&
        (snapshot.merchantAccountId !== STRIPE_PLATFORM_MERCHANT ||
          snapshot.settlementHold !== false))) unavailable();
  return account;
}

/**
 * Inside a reservation or checkout transaction: the payment's connection is
 * still the organizer's ready Stripe account, and still the same account.
 * @param {object} params Firestore, the transaction and the snapshot.
 * @return {Promise<void>} Resolves when ready.
 */
export async function assertStripeBindingReady(params: {
  db: FirebaseFirestore.Firestore; tx: FirebaseFirestore.Transaction;
  snapshot: PaymentRoutingSnapshot;
}): Promise<void> {
  const {db, tx, snapshot} = params;
  const account = boundAccount(snapshot);
  const ready = await readReadyStripeAccount(db, {tx,
    organizerId: snapshot.organizerId, mode: snapshot.selection.mode,
    market: snapshot.selection});
  if (ready.connectionId !== snapshot.bindingId ||
      ready.accountId !== account) unavailable();
}

export interface StripeMerchantDeps {
  /** Catch's platform secret key. Read at call time; never logged. */
  secretKey: () => string;
  /** Tests inject a fake Stripe; the default talks to Stripe's API. */
  client?: Pick<StripeCheckoutClient, "get" | "post">;
  now?: () => number;
}

export const defaultStripeMerchantDeps: StripeMerchantDeps = {
  secretKey: () => stripeSecretKey.value(),
};

/** What a provider for one Stripe payment is built from. */
export interface StripeMerchant extends CheckoutMerchant {
  secretKey: string;
  terms: Omit<StripeChargeTerms, "applicationFeeMinor" |
    "paymentAmountMinor" | "currency">;
}

/**
 * The merchant credential for a saved Stripe payment: Catch's platform key,
 * which acts for the organizer's account on a direct charge. An account
 * that is no longer ready still resolves, so payments already made on it
 * can be looked up and refunded; only new checkouts need a ready one.
 * @param {PaymentRoutingSnapshot} snapshot The payment's saved route.
 * @param {StripeMerchantDeps} deps The platform key.
 * @return {StripeMerchant} The key's handle, the key and the account.
 */
export function resolveStripeMerchant(snapshot: PaymentRoutingSnapshot,
  deps: StripeMerchantDeps = defaultStripeMerchantDeps): StripeMerchant {
  const accountId = boundAccount(snapshot);
  const secretKey = deps.secretKey().trim();
  const mode = stripeModeFromKey(secretKey);
  if (mode !== snapshot.selection.mode) unavailable();
  // The handle names the key without being it; the provider holds the key.
  return {accountId: snapshot.merchantAccountId, mode,
    authorizationHandle: `stripe_platform_${mode}`, checkoutKey: "",
    expiresAtMillis: Number.MAX_SAFE_INTEGER, secretKey,
    terms: {accountId, kind: snapshot.selection.route ===
      "stripeConnectDirect" ? "direct" : "destination"}};
}

/**
 * The provider and merchant for one Stripe payment, built with its frozen
 * charge terms. The processor only ever sees the key's handle.
 * @param {PaymentRoutingSnapshot} snapshot The payment's saved route.
 * @param {object} input The payment's receipt and, to open a checkout, its
 *   page.
 * @param {StripeMerchantDeps} deps The platform key.
 * @return {object} The provider and the merchant resolver.
 */
export function stripeCheckoutFor(snapshot: PaymentRoutingSnapshot,
  input: {receipt: string; page: StripeCheckoutPage | null},
  deps: StripeMerchantDeps = defaultStripeMerchantDeps): {
    provider: StripeCheckoutProvider;
    resolve: () => Promise<CheckoutMerchant>;
  } {
  const merchant = resolveStripeMerchant(snapshot, deps);
  const provider = new StripeCheckoutProvider({
    keyHandle: merchant.authorizationHandle, secretKey: merchant.secretKey,
    mode: merchant.mode, receipt: input.receipt, page: input.page,
    terms: {...merchant.terms, paymentAmountMinor: snapshot.amountMinor,
      applicationFeeMinor: stripeApplicationFeeMinor(snapshot),
      currency: snapshot.selection.currency},
    client: deps.client, now: deps.now});
  const {accountId, mode, authorizationHandle, checkoutKey,
    expiresAtMillis} = merchant;
  return {provider, resolve: async () => ({accountId, mode,
    authorizationHandle, checkoutKey, expiresAtMillis})};
}

/**
 * What Catch takes at source on a Stripe payment, from the terms frozen on
 * it: on a destination charge, the payment less the organizer's share,
 * which preparation computed with atSourceFeeMinor. A direct charge is
 * hostCollected, so atSourceFeeMinor withholds nothing and Catch's
 * commission reaches the organizer's later statement instead.
 * @param {PaymentRoutingSnapshot} snapshot The payment's saved route.
 * @return {number} The application fee, in minor units.
 */
export function stripeApplicationFeeMinor(snapshot: PaymentRoutingSnapshot):
  number {
  if (snapshot.selection.route === "stripeConnectDestination") {
    return snapshot.amountMinor - snapshot.transferAmountMinor!;
  }
  return snapshot.commercialTerms ?
    atSourceFeeMinor(snapshot.commercialTerms, snapshot.amountMinor) : 0;
}

function unavailable(): never {
  throw new HttpsError("failed-precondition",
    "The organizer's Stripe account is not ready.");
}
