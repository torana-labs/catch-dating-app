import {HttpsError} from "firebase-functions/v2/https";
import type {HostMembershipDocument} from
  "../shared/generated/firestoreAdminTypes";
import {PAYMENT_ROUTE_RULES, type PaymentRoute} from
  "../platform/paymentRoutes";
import {resolveCommercialTermsIfConfigured} from
  "../commercialTerms/resolver";
import {moneyFlowForRoute} from "../commercialTerms/terms";
import {
  assertPaymentRouteSnapshot,
  readPaymentRoute,
  type PaymentRouteBinding,
  type PaymentRoutingSnapshot,
  type SelectedPaymentRoute,
} from "../payments/paymentRouting";
import {assertCollectionRoutingCurrent} from
  "../payments/collectionRouting";
import {prepareKhaltiBinding} from "../payments/khalti/khaltiCollection";
import {PROVIDER_CAPABILITIES, type PaymentProviderId} from
  "../payments/providerPort";
import type {MembershipPaymentBinding} from "./runtime";

type Db = FirebaseFirestore.Firestore;
type Tx = FirebaseFirestore.Transaction;
export type MembershipBilling = HostMembershipDocument["billing"];

/**
 * How a provider bills memberships, from its payments catalog recurring
 * ability: native providers hold a subscription, prepaid ones take each
 * period as a one-off payment.
 * @param {PaymentProviderId} provider The binding's provider.
 * @return {MembershipBilling} subscription or prepaid.
 */
export function membershipBillingOf(provider: PaymentProviderId):
  MembershipBilling {
  return PROVIDER_CAPABILITIES[provider].recurring === "prepaid" ?
    "prepaid" : "subscription";
}

/**
 * How a route bills memberships: prepaid when every provider behind it is
 * prepaid, so a route never mixes the two.
 * @param {PaymentRoute} route The selected membership route.
 * @return {MembershipBilling} subscription or prepaid.
 */
export function routeMembershipBilling(route: PaymentRoute):
  MembershipBilling {
  return PAYMENT_ROUTE_RULES[route].providers.every((provider) =>
    membershipBillingOf(provider) === "prepaid") ? "prepaid" : "subscription";
}

/**
 * The organizer account a new prepaid payment collects into, per route.
 * Each prepares the route's own collection binding, exactly as event and
 * form checkouts do. Only Khalti runs behind the Nepal route; eSewa joins
 * it with #2716, and until then the Nepal binding names Khalti.
 */
const PREPAID_COLLECTION: Partial<Record<PaymentRoute, (db: Db,
  input: {organizerId: string; mode: "test" | "live"}) =>
  Promise<PaymentRouteBinding>>> = {
    nepalDirect: prepareKhaltiBinding,
  };

function unavailable(): never {
  throw new HttpsError("failed-precondition",
    "Prepaid memberships are not available for this organizer yet.");
}

/**
 * The binding a prepaid program is enabled on: the organizer's one ready
 * account for the selected route, as a membership payment binding.
 * @param {Db} db Firestore.
 * @param {object} input The organizer and the selected route and mode.
 * @return {Promise<MembershipPaymentBinding>} The binding.
 */
export async function preparePrepaidBinding(db: Db, input: {
  organizerId: string; route: PaymentRoute; mode: "test" | "live";
}): Promise<MembershipPaymentBinding> {
  return (await prepareCollection(db, input)).binding;
}

async function prepareCollection(db: Db, input: {
  organizerId: string; route: PaymentRoute; mode: "test" | "live";
}): Promise<{collection: PaymentRouteBinding;
  binding: MembershipPaymentBinding}> {
  const prepare = PREPAID_COLLECTION[input.route];
  const moneyFlow = moneyFlowForRoute(input.route);
  if (!prepare || moneyFlow !== "hostCollected" ||
      routeMembershipBilling(input.route) !== "prepaid") unavailable();
  const collection = await prepare(db, {organizerId: input.organizerId,
    mode: input.mode});
  if (!collection.provider ||
      membershipBillingOf(collection.provider) !== "prepaid") unavailable();
  return {collection, binding: {provider: collection.provider, moneyFlow,
    providerAccountId: collection.merchantAccountId,
    bindingId: collection.bindingId, mode: input.mode}};
}

/**
 * The routing snapshot one prepaid membership period is paid on. The policy
 * still selects the membership route, and the route's binding is still the
 * account the program was enabled on; Catch's terms are frozen when
 * configured (a hostCollected period feeds the commission statement).
 * @param {object} input The organizer, the program binding, the amount and
 *   currency, and now.
 * @return {Promise<PaymentRoutingSnapshot>} The snapshot to save.
 */
export async function preparePrepaidRouting(input: {
  db: Db; organizerId: string; binding: MembershipPaymentBinding;
  amountMinor: number; currency: string; nowMillis: number;
}): Promise<PaymentRoutingSnapshot> {
  const {db, organizerId, binding, amountMinor, currency} = input;
  let selected: SelectedPaymentRoute;
  try {
    selected = await readPaymentRoute({db, organizerId,
      purpose: "hostMembership"});
  } catch {
    unavailable();
  }
  const {route, mode} = selected.selection;
  if (mode !== binding.mode || selected.selection.currency !== currency ||
      amountMinor < (PAYMENT_ROUTE_RULES[route].minimumAmountMinor ?? 1)) {
    unavailable();
  }
  const {collection, binding: prepared} = await prepareCollection(db,
    {organizerId, route, mode});
  if (prepared.provider !== binding.provider ||
      prepared.bindingId !== binding.bindingId ||
      prepared.providerAccountId !== binding.providerAccountId) {
    unavailable();
  }
  const commercialTerms = await resolveCommercialTermsIfConfigured({db,
    organizerId, purpose: "hostMembership", moneyFlow: "hostCollected",
    currency, nowMillis: input.nowMillis});
  const snapshot: PaymentRoutingSnapshot = {version: 1, organizerId,
    purpose: "hostMembership", amountMinor, ...selected,
    selection: {...selected.selection}, ...collection,
    ...(commercialTerms ? {commercialTerms} : {})};
  assertPaymentRouteSnapshot(snapshot, {organizerId,
    purpose: "hostMembership", currency, amountMinor});
  return snapshot;
}

/**
 * Inside the checkout transaction: the routing policy has not changed since
 * the snapshot was prepared and its account is still ready, exactly as a new
 * event or form checkout rechecks its route.
 * @param {object} params Firestore, the transaction, the snapshot and now.
 * @return {Promise<void>} Resolves when current.
 */
export async function assertPrepaidRoutingCurrent(params: {
  db: Db; tx: Tx; snapshot: PaymentRoutingSnapshot; nowMillis: number;
}): Promise<void> {
  if (params.snapshot.purpose !== "hostMembership") unavailable();
  await assertCollectionRoutingCurrent(params);
}
