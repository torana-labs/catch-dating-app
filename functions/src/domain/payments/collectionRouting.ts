import {razorpayConnectionsQuery} from
  "./formPayments/razorpayConnections";
import * as admin from "firebase-admin";
import Razorpay from "razorpay";
import {HttpsError} from "firebase-functions/v2/https";
import type {OrganizerPaymentConnectionDocument as Connection} from
  "../../platform/generated/firestoreAdminTypes";
import {assertOrganizerOpen} from "../../platform/access/organizerClosed";
import {requireDoc} from "../../platform/callables/validation";
import {PAYMENT_ROUTE_RULES, selectionServesRouteMarket} from
  "../../platform/payments/paymentRoutes";
import {PaymentRoutingRegistry, readPaymentRoute, assertPaymentRouteCurrent,
  assertPaymentRouteSnapshot,
  type PaymentPurpose, type PaymentRoutingSnapshot} from "./paymentRouting";
import {RazorpayPlatformPaymentConfigLoader,
  razorpayPlatformPaymentConfigVersion,
  type RazorpayPlatformPaymentConfig} from "./razorpayPlatformPaymentConfig";
import {formPaymentPlatform} from "./formPayments/formPaymentPlatform";
import {resolveCommercialTerms, resolveCommercialTermsIfConfigured} from
  "./commercialTerms/resolver";
import {atSourceFeeMinor, moneyFlowForRoute, type CommercialTermsSnapshot} from
  "./commercialTerms/terms";
import {requireReadyFormPaymentConnection} from
  "./formPayments/formPaymentConnectionPolicy";
import {readReadyRouteAccount} from
  "./formPayments/razorpayRouteFormAuthority";
import {assertKhaltiBindingReady, khaltiCollectionReady,
  prepareKhaltiBinding} from "./khalti/khaltiCollection";
import {assertStripeBindingReady, defaultStripeMerchantDeps, isStripeRoute,
  prepareStripeBinding, stripeCollectionReady,
  type StripeMerchantDeps} from "./stripe/stripeCollection";

/**
 * Collection routing for every route: which merchant a new payment is bound
 * to, whether one could start now, and whether a saved binding is still
 * ready. Each route's account reads live with its provider; this module only
 * dispatches on the route.
 */

let platformConfig: RazorpayPlatformPaymentConfigLoader | undefined;

function platformLoader(): RazorpayPlatformPaymentConfigLoader {
  const projectId = admin.app().options.projectId ??
    process.env.GCLOUD_PROJECT ?? process.env.GOOGLE_CLOUD_PROJECT ?? "";
  platformConfig ??= new RazorpayPlatformPaymentConfigLoader(projectId);
  return platformConfig;
}

export interface CollectionRoutingDeps {
  oauth: typeof formPaymentPlatform;
  platformVersion: () => string;
  platform: (version: string) => Promise<RazorpayPlatformPaymentConfig>;
  verifyDestination: (profile: RazorpayPlatformPaymentConfig,
    accountId: string, productId: string) => Promise<void>;
  /** Injectable clock for the commercial terms snapshot. */
  now?: () => number;
  /** Catch's Stripe platform key, read only when a Stripe payment runs. */
  stripe?: StripeMerchantDeps;
}
export const collectionRoutingDefaults:
  CollectionRoutingDeps = {
    oauth: formPaymentPlatform,
    platformVersion: () => razorpayPlatformPaymentConfigVersion.value().trim(),
    platform: (version) => platformLoader().load(version),
    verifyDestination: async (profile, accountId, productId) => {
      try {
        const client = new Razorpay({key_id: profile.keyId,
          key_secret: profile.keySecret});
        const [account, product] = await Promise.all([
          client.accounts.fetch(accountId),
          client.products.fetch(accountId, productId),
        ]);
        const accountData = account as unknown as {id: string; status: string};
        const productData = product as unknown as {
        id: string; activation_status: string};
        if (accountData.id !== accountId ||
          !["created", "activated"].includes(accountData.status) ||
          productData.id !== productId ||
          productData.activation_status !== "activated") unavailable();
      } catch {
      // Provider replies can include onboarding details. Keep errors bounded.
        unavailable();
      }
    },
    stripe: defaultStripeMerchantDeps,
  };

/** Only new attempts choose policy. */
export async function prepareCollectionRouting(input: {
  db: FirebaseFirestore.Firestore; organizerId: string;
  purpose: PaymentPurpose; connectionId: string | null; amountMinor: number;
}, deps: CollectionRoutingDeps = collectionRoutingDefaults):
  Promise<PaymentRoutingSnapshot> {
  const {db, organizerId, purpose, amountMinor} = input;
  let {connectionId} = input;
  if (!["formFee", "eventAdmission"].includes(purpose)) unavailable();
  assertOrganizerOpen((await db.collection("organizers").doc(organizerId)
    .get()).data());
  const connectionSnap = connectionId ? await db
    .collection("organizerPaymentConnections").doc(connectionId).get() : null;
  let connection = connectionSnap?.exists ? requireDoc<Connection>(
    connectionSnap, "OrganizerPaymentConnectionDocument") : null;
  const selected = await readPaymentRoute({db, organizerId, purpose,
    legacySelection: purpose === "formFee" && connection ? {
      route: "razorpayOAuth", mode: connection.mode,
      ...PAYMENT_ROUTE_RULES.razorpayOAuth.domestic!} :
      undefined});
  if (purpose === "eventAdmission" && !connectionId &&
      selected.selection.route === "razorpayOAuth") {
    const candidates = await razorpayConnectionsQuery(db, {organizerId,
      mode: selected.selection.mode, status: "ready"}).limit(2).get();
    // Multiple merchants require Host reconciliation, never a guessed choice.
    if (candidates.docs.length !== 1) unavailable();
    connectionId = candidates.docs[0].id;
    connection = requireDoc<Connection>(candidates.docs[0],
      "OrganizerPaymentConnectionDocument");
  }
  // Terms are frozen with the attempt. A platformSplit route deducts its fee
  // from them, so it cannot run without them; a hostCollected route only
  // feeds the later commission statement and proceeds without a snapshot.
  const moneyFlow = moneyFlowForRoute(selected.selection.route);
  const termsInput = {db, organizerId, purpose,
    currency: selected.selection.currency,
    nowMillis: (deps.now ?? Date.now)()};
  const commercialTerms: CommercialTermsSnapshot | null =
    moneyFlow === "platformSplit" ?
      await resolveCommercialTerms({...termsInput, moneyFlow}) :
      moneyFlow === "hostCollected" ?
        await resolveCommercialTermsIfConfigured({...termsInput, moneyFlow}) :
        null;
  const registry = new PaymentRoutingRegistry<PaymentRoutingSnapshot>({
    razorpayOAuth: {
      prepare: async ({selection}) => {
        const ready = requireReadyFormPaymentConnection(connection,
          organizerId, Date.now());
        if (!connectionId || ready.mode !== selection.mode) unavailable();
        const runtime = await deps.oauth();
        if (runtime.mode !== selection.mode) unavailable();
        await runtime.credentials.access({organizerId, connectionId,
          accountId: ready.accountId!, mode: ready.mode});
        return {bindingId: connectionId, merchantAccountId: ready.accountId!,
          destinationAccountId: null, checkoutKey: ready.publicToken!,
          configurationVersion: runtime.configurationVersion,
          transferAmountMinor: null, settlementHold: null};
      },
      resume: async (snapshot) => snapshot,
    },
    razorpayRoute: {
      prepare: async ({selection}) => {
        const configurationVersion = deps.platformVersion();
        const profile = await deps.platform(configurationVersion);
        if (profile.mode !== selection.mode) unavailable();
        const {bindingId, account} = await readReadyRouteAccount({db,
          organizerId, mode: profile.mode});
        await deps.verifyDestination(profile, account.providerAccountId,
          account.razorpayProductId);
        if (!commercialTerms) unavailable();
        const feeMinor = atSourceFeeMinor(commercialTerms, amountMinor);
        const transferAmountMinor = amountMinor - feeMinor;
        if (transferAmountMinor < 100) unavailable();
        return {bindingId, merchantAccountId: profile.platformAccountId,
          destinationAccountId: account.providerAccountId,
          checkoutKey: profile.keyId, configurationVersion,
          transferAmountMinor, settlementHold: purpose === "eventAdmission"};
      },
      resume: async (snapshot) => snapshot,
    },
    // Only Khalti is built behind the Nepal route; eSewa joins it (#2716).
    nepalDirect: {
      prepare: ({selection}) => prepareKhaltiBinding(db, {organizerId,
        mode: selection.mode}),
      resume: async (snapshot) => snapshot,
    },
    // A direct charge is the organizer's own; Catch's commission is billed
    // through the later statement, like every hostCollected route.
    stripeConnectDirect: {
      prepare: ({selection}) => prepareStripeBinding(db, {organizerId,
        mode: selection.mode, route: "stripeConnectDirect",
        market: selection}),
      resume: async (snapshot) => snapshot,
    },
    // A destination charge takes Catch's fee at source, as Razorpay Route
    // does, from the same frozen terms.
    stripeConnectDestination: {
      prepare: ({selection}) => {
        if (!commercialTerms) unavailable();
        const transferAmountMinor = amountMinor -
          atSourceFeeMinor(commercialTerms, amountMinor);
        return prepareStripeBinding(db, {organizerId, mode: selection.mode,
          route: "stripeConnectDestination", market: selection,
          transferAmountMinor});
      },
      resume: async (snapshot) => snapshot,
    },
  });
  // The route rule ties each route to its market; the payment charges in the
  // currency the organizer's selected route serves.
  const {currency} = selected.selection;
  const prepared = await registry.prepare({organizerId, purpose,
    currency, amountMinor, selected});
  if (!commercialTerms) return prepared.snapshot;
  const snapshot = {...prepared.snapshot, commercialTerms};
  assertPaymentRouteSnapshot(snapshot, {organizerId, purpose, currency});
  return snapshot;
}

function unavailable(): never {
  throw new HttpsError("failed-precondition",
    "The selected payment collection route is not ready.");
}

/** Read-only answer to "can a new paid event attempt start for this organizer
 * now?". It applies the same policy and account checks as preparation, but
 * loads no credentials and calls no provider. False means paid booking is
 * unavailable: it is never a reason to try another merchant. An OAuth policy
 * needs exactly one ready connection in its mode, so Catch's own account is
 * only ever used when the policy explicitly selects `razorpayRoute`.
 */
export async function eventAdmissionCollectionReady(input: {
  db: FirebaseFirestore.Firestore; organizerId: string; nowMillis: number;
}): Promise<boolean> {
  const {db, organizerId, nowMillis} = input;
  try {
    // No legacy selection: an event with no policy has no collection route.
    const {selection} = await readPaymentRoute({db, organizerId,
      purpose: "eventAdmission"});
    if (!selectionServesRouteMarket(selection)) return false;
    if (selection.route === "razorpayOAuth") {
      const candidates = await razorpayConnectionsQuery(db, {organizerId,
        mode: selection.mode, status: "ready"}).limit(2).get();
      if (candidates.docs.length !== 1) return false;
      requireReadyFormPaymentConnection(requireDoc<Connection>(
        candidates.docs[0], "OrganizerPaymentConnectionDocument"),
      organizerId, nowMillis);
      return true;
    }
    if (selection.route === "razorpayRoute") {
      await readReadyRouteAccount({db, organizerId, mode: selection.mode});
      return true;
    }
    if (selection.route === "nepalDirect") {
      return await khaltiCollectionReady(db, {organizerId,
        mode: selection.mode});
    }
    if (isStripeRoute(selection.route)) {
      return await stripeCollectionReady(db, {organizerId,
        mode: selection.mode, market: selection});
    }
    return false;
  } catch {
    return false;
  }
}

export function loadRazorpayPlatformProfile(configurationVersion: string) {
  return platformLoader().load(configurationVersion);
}

/** Recheck server-owned selection and account binding before a new hold/order.
 * Existing payment recovery uses its snapshot, never current policy selection.
 */
export async function assertCollectionRoutingCurrent(params: {
  db: FirebaseFirestore.Firestore; tx: FirebaseFirestore.Transaction;
  snapshot: PaymentRoutingSnapshot; nowMillis: number;
}): Promise<void> {
  const {snapshot} = params;
  assertPaymentRouteSnapshot(snapshot, {organizerId: snapshot.organizerId,
    purpose: snapshot.purpose, currency: snapshot.selection.currency});
  await assertPaymentRouteCurrent(params);
  if (snapshot.purpose === "eventAdmission" &&
      snapshot.selection.route === "razorpayOAuth") {
    const candidates = await params.tx.get(razorpayConnectionsQuery(
      params.db, {organizerId: snapshot.organizerId,
        mode: snapshot.selection.mode, status: "ready"}).limit(2));
    if (candidates.docs.length !== 1 ||
        candidates.docs[0].id !== snapshot.bindingId) unavailable();
  }
  await assertCollectionBindingReady(params);
}

/** Existing attempts retain policy; new orders check account readiness. */
export async function assertCollectionBindingReady(params: {
  db: FirebaseFirestore.Firestore; tx: FirebaseFirestore.Transaction;
  snapshot: PaymentRoutingSnapshot; nowMillis: number;
}): Promise<void> {
  const {db, tx, snapshot, nowMillis} = params;
  assertPaymentRouteSnapshot(snapshot, {organizerId: snapshot.organizerId,
    purpose: snapshot.purpose, currency: snapshot.selection.currency});
  if (snapshot.selection.route === "nepalDirect") {
    await assertKhaltiBindingReady({db, tx, snapshot});
    return;
  }
  if (isStripeRoute(snapshot.selection.route)) {
    await assertStripeBindingReady({db, tx, snapshot});
    return;
  }
  if (snapshot.selection.route === "razorpayRoute") {
    const {account} = await readReadyRouteAccount({db, tx,
      organizerId: snapshot.organizerId, mode: snapshot.selection.mode,
      expectedBindingId: snapshot.bindingId});
    if (account.providerAccountId !== snapshot.destinationAccountId ||
        snapshot.settlementHold !== (snapshot.purpose === "eventAdmission")) {
      unavailable();
    }
    return;
  }
  if (snapshot.selection.route !== "razorpayOAuth") unavailable();
  const connection = requireDoc<Connection>(await tx.get(db
    .collection("organizerPaymentConnections").doc(snapshot.bindingId)),
  "OrganizerPaymentConnectionDocument");
  const ready = requireReadyFormPaymentConnection(connection,
    snapshot.organizerId, nowMillis);
  if (ready.accountId !== snapshot.merchantAccountId ||
      ready.mode !== snapshot.selection.mode ||
      ready.publicToken !== snapshot.checkoutKey) unavailable();
}
