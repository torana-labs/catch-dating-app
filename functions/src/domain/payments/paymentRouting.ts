import {createHash} from "node:crypto";
import {HttpsError} from "firebase-functions/v2/https";
import type {PaymentRoutingPolicyDocument as Policy} from
  "../../platform/generated/firestoreAdminTypes";
import type {PaymentRoutingSnapshot} from
  "../../platform/generated/paymentRoutingSnapshot";
import {validatePaymentRoutingPolicyDocument} from
  "../../platform/generated/validators/paymentRoutingPolicyDocument";
import {validatePaymentRoutingSnapshot} from
  "../../platform/generated/validators/paymentRoutingSnapshot";
import {commercialTermsSnapshotsEqual} from "./commercialTerms/terms";
import {PAYMENT_ROUTE_RULES, routeServesMarket} from
  "../../platform/payments/paymentRoutes";
import {marketForIdOrAlias} from "../../platform/locations/marketConfig";

export type PaymentPurpose = "formFee" | "eventAdmission";
/** Routing policies also select the membership money flow. A subscription
 * membership is not an order and has no PaymentRoutingSnapshot; a prepaid
 * membership period is a one-off payment and saves one with this purpose.
 */
export type PaymentRoutingPurpose = PaymentPurpose | "hostMembership";
export type {PaymentRoutingSnapshot};
export type PaymentRouteSelection = PaymentRoutingSnapshot["selection"];
import type {PaymentRoute} from "../../platform/payments/paymentRoutes";
export type {PaymentRoute};
export type PaymentRouteBinding = Pick<PaymentRoutingSnapshot,
  "bindingId" | "merchantAccountId" | "destinationAccountId" |
  "configurationVersion" | "checkoutKey" | "transferAmountMinor" |
  "settlementHold" | "provider">;
export interface SelectedPaymentRoute {
  selection: PaymentRouteSelection;
  policySource: PaymentRoutingSnapshot["policySource"];
  appRevision: number;
  organizerRevision: number;
}

/** Stable hashed ids avoid app/organizer collisions and path interpretation. */
export function organizerPaymentPolicyId(organizerId: string): string {
  assertOrganizerId(organizerId);
  return `org_${createHash("sha256").update(organizerId).digest("hex")}`;
}

/** A market policy replaces the app default for organizers in its country. */
export function marketPaymentPolicyId(countryIsoCode: string): string {
  if (!/^[A-Z]{2}$/.test(countryIsoCode)) {
    throw new HttpsError("invalid-argument", "Invalid country.");
  }
  return `market_${countryIsoCode}`;
}

/** These are server-owned policies, never unchecked client checkout options. */
export async function readPaymentRoute(params: {
  db: FirebaseFirestore.Firestore; tx?: FirebaseFirestore.Transaction;
  organizerId: string; purpose: PaymentRoutingPurpose;
  legacySelection?: PaymentRouteSelection;
}): Promise<SelectedPaymentRoute> {
  const {db, tx, organizerId} = params;
  const read = (ref: FirebaseFirestore.DocumentReference) =>
    tx ? tx.get(ref) : ref.get();
  const policies = db.collection("paymentRoutingPolicies");
  const organizerRef = db.collection("organizers").doc(organizerId);
  const [appSnap, organizerPolicySnap, organizerSnap] = await Promise.all([
    read(policies.doc("app")),
    read(policies.doc(organizerPaymentPolicyId(organizerId))),
    read(organizerRef)]);
  // The organizer's country picks its market policy. An organizer without
  // a known market keeps the app default, as before markets had policies.
  const organizerMarket = organizerSnap.exists ?
    organizerSnap.data()?.locationMarketId : undefined;
  const organizerCountry = marketForIdOrAlias(
    typeof organizerMarket === "string" ? organizerMarket : undefined)
    ?.countryIsoCode ?? null;
  const marketSnap = organizerCountry === null ? null :
    await read(policies.doc(marketPaymentPolicyId(organizerCountry)));
  const parse = (snap: FirebaseFirestore.DocumentSnapshot | null) =>
    snap?.exists ? parsePaymentRoutingPolicy(snap.data()) : null;
  return selectPaymentRoute({...params, app: parse(appSnap),
    market: parse(marketSnap), organizer: parse(organizerPolicySnap),
    organizerCountry});
}

export function selectPaymentRoute(params: {
  organizerId: string; purpose: PaymentRoutingPurpose;
  app: Policy | null; organizer: Policy | null;
  /** The market policy for the organizer's country, when there is one. */
  market?: Policy | null;
  /** The organizer's country, or null when its market is unknown. */
  organizerCountry?: string | null;
  legacySelection?: PaymentRouteSelection;
}): SelectedPaymentRoute {
  const {organizerId, purpose, app, organizer, legacySelection} = params;
  const market = params.market ?? null;
  const organizerCountry = params.organizerCountry ?? null;
  assertOrganizerId(organizerId);
  if (app) parsePaymentRoutingPolicy(app);
  if (market) parsePaymentRoutingPolicy(market);
  if (organizer) parsePaymentRoutingPolicy(organizer);
  if (app && (app.scope !== "app" || app.organizerId !== null) ||
      market && (market.scope !== "market" || market.organizerId !== null ||
        market.countryIsoCode !== organizerCountry) ||
      organizer && (organizer.scope !== "organizer" ||
        organizer.organizerId !== organizerId)) {
    throw new HttpsError("failed-precondition",
      "Payment settings for this country couldn’t be read. Contact support.");
  }
  const override = organizer?.[purpose];
  // A market policy replaces the app default for its country. Absence alone
  // preserves the explicit legacy choice. A present default's null purpose
  // disables that purpose instead of reopening a legacy rail.
  const base = market ?? app;
  const selection = override ??
    (base ? base[purpose] ?? null : legacySelection);
  if (!selection || selection.route === "disabled") {
    throw new HttpsError("failed-precondition",
      "Online payment isn’t available for this yet. Ask the organizer how " +
        "to pay.");
  }
  // A default is for organizers who can hold that merchant account. An
  // organizer override is an operator's deliberate choice and stands.
  if (!override && base && organizerCountry !== null &&
      selection.merchantCountry !== organizerCountry) {
    throw new HttpsError("failed-precondition",
      "Automatic payments are not available in this organizer's country.");
  }
  return {selection: {...selection},
    policySource: override ? "organizer" : market ? "market" :
      app ? "app" : "legacy",
    appRevision: base?.revision ?? 0,
    organizerRevision: organizer?.revision ?? 0};
}

/** Adapters must verify provider/account eligibility, not infer it from config.
 * Readiness may do provider reads BEFORE a reservation transaction. The binding
 * returned to a transaction must be rechecked against its server-owned record.
 */
export interface PaymentRoutingAdapter<Runtime> {
  prepare(input: {organizerId: string; purpose: PaymentPurpose;
    selection: PaymentRouteSelection;
    amountMinor: number}): Promise<PaymentRouteBinding>;
  resume(snapshot: PaymentRoutingSnapshot): Promise<Runtime>;
}

/** Old payments execute only through their saved snapshot. */
export class PaymentRoutingRegistry<Runtime> {
  constructor(private readonly adapters:
    Partial<Record<PaymentRoute, PaymentRoutingAdapter<Runtime>>>) {}

  async prepare(input: {organizerId: string; purpose: PaymentPurpose;
    currency: string; amountMinor: number; selected: SelectedPaymentRoute}):
    Promise<{snapshot: PaymentRoutingSnapshot; runtime: Runtime}> {
    const {selected, organizerId, purpose, currency, amountMinor} = input;
    assertOrganizerId(organizerId);
    if (selected.selection.currency !== currency) {
      throw new HttpsError("failed-precondition",
        "The selected payment route does not support this currency.");
    }
    const minimum = PAYMENT_ROUTE_RULES[selected.selection.route]
      .minimumAmountMinor ?? 1;
    if (amountMinor < minimum) {
      throw new HttpsError("failed-precondition",
        "The amount is below this payment route's minimum.");
    }
    const adapter = this.adapter(selected.selection.route);
    const binding = await adapter.prepare({organizerId, purpose,
      selection: selected.selection, amountMinor});
    const snapshot: PaymentRoutingSnapshot = {version: 1, organizerId,
      purpose, amountMinor, ...selected,
      selection: {...selected.selection}, ...binding};
    assertPaymentRouteSnapshot(snapshot, {organizerId, purpose, currency});
    return {snapshot, runtime: await adapter.resume(snapshot)};
  }

  async resume(snapshot: PaymentRoutingSnapshot,
    expected: {organizerId: string; purpose: PaymentPurpose; currency: string}):
    Promise<Runtime> {
    assertPaymentRouteSnapshot(snapshot, expected);
    // No policy reads, availability fallback or current default here. Refunds
    // and reconciliation must retain their original merchant after a switch.
    return this.adapter(snapshot.selection.route).resume(snapshot);
  }

  private adapter(route: PaymentRoute): PaymentRoutingAdapter<Runtime> {
    const adapter = this.adapters[route];
    if (!adapter) {
      throw new HttpsError("failed-precondition",
        "The selected payment integration is not available yet.");
    }
    return adapter;
  }
}

export function assertPaymentRouteSnapshot(snapshot: PaymentRoutingSnapshot,
  expected: {organizerId: string; purpose: PaymentRoutingPurpose;
    currency: string;
    amountMinor?: number}):
  void {
  if (!validatePaymentRoutingSnapshot(snapshot) ||
      snapshot.organizerId !== expected.organizerId ||
      snapshot.purpose !== expected.purpose ||
      snapshot.selection.currency !== expected.currency ||
      expected.amountMinor !== undefined &&
        snapshot.amountMinor !== expected.amountMinor ||
      !snapshot.bindingId || !snapshot.merchantAccountId ||
      !snapshot.configurationVersion) {
    throw new HttpsError("failed-precondition", "Payment routing mismatch.");
  }
  const {route, mode, currency, merchantCountry} = snapshot.selection;
  const rule = PAYMENT_ROUTE_RULES[route];
  const platform = rule.moneyFlow === "platformSplit";
  if (platform !== !!snapshot.destinationAccountId ||
      platform !== (snapshot.transferAmountMinor !== null) ||
      platform !== (snapshot.settlementHold !== null) ||
      snapshot.transferAmountMinor !== null &&
        snapshot.transferAmountMinor > snapshot.amountMinor ||
      platform &&
        snapshot.destinationAccountId === snapshot.merchantAccountId) {
    throw new HttpsError("failed-precondition",
      "Payment collection account does not match the selected route.");
  }
  // Each market a route serves is a domestic rail with its own eligibility
  // proof; a cross-border payment needs its own contract rather than
  // loosening these.
  if (!routeServesMarket(rule, {currency, merchantCountry})) {
    throw new HttpsError("failed-precondition",
      rule.domestic ? `This route supports ${rule.domestic.currency} ` +
        `payments to ${rule.domestic.merchantCountry} merchants only.` :
        "This route does not support payments in this currency to " +
        "merchants in this country.");
  }
  if (rule.checkoutKeyPrefix !== undefined && !snapshot.checkoutKey
    ?.startsWith(`${rule.checkoutKeyPrefix}${mode}_`)) {
    throw new HttpsError("failed-precondition",
      "Payment checkout key does not match the route and mode.");
  }
  if (rule.providerChoice ?
    !snapshot.provider || !rule.providerChoice.includes(snapshot.provider) :
    snapshot.provider !== undefined) {
    throw new HttpsError("failed-precondition",
      "Payment provider does not match the selected route.");
  }
}

/** Re-read policy in the reservation transaction; checkout preparation is not
 * permission to charge after the operator changes routing or disables fees. */
export async function assertPaymentRouteCurrent(params: {
  db: FirebaseFirestore.Firestore; tx: FirebaseFirestore.Transaction;
  snapshot: PaymentRoutingSnapshot;
}): Promise<void> {
  const {snapshot} = params;
  const current = await readPaymentRoute({...params,
    organizerId: snapshot.organizerId, purpose: snapshot.purpose,
    legacySelection: snapshot.policySource === "legacy" ?
      snapshot.selection : undefined});
  const key = (value: SelectedPaymentRoute) => JSON.stringify([
    value.policySource, value.appRevision, value.organizerRevision,
    value.selection.route, value.selection.mode, value.selection.currency,
    value.selection.merchantCountry,
  ]);
  if (key(current) !== key(snapshot)) {
    throw new HttpsError("aborted",
      "Payment routing changed. Review it again.");
  }
}

export function parsePaymentRoutingPolicy(value: unknown): Policy {
  if (!validatePaymentRoutingPolicyDocument(value)) {
    throw new HttpsError("failed-precondition",
      "Payment settings couldn’t be read. Contact support.");
  }
  return value as unknown as Policy;
}

export function paymentRoutingSnapshotsMatch(left: PaymentRoutingSnapshot,
  right: PaymentRoutingSnapshot): boolean {
  if (!validatePaymentRoutingSnapshot(left) ||
      !validatePaymentRoutingSnapshot(right)) return false;
  for (const field of new Set([...Object.keys(left), ...Object.keys(right)]) as
    Set<keyof PaymentRoutingSnapshot>) {
    if (field === "selection") continue;
    if (field === "commercialTerms") {
      if (!commercialTermsSnapshotsEqual(left.commercialTerms,
        right.commercialTerms)) return false;
      continue;
    }
    if (left[field] !== right[field]) return false;
  }
  return (["route", "mode", "currency", "merchantCountry"] as const)
    .every((field) => left.selection[field] === right.selection[field]);
}

function assertOrganizerId(value: string): void {
  if (!value || value.length > 128 || value.includes("/") ||
      value === "." || value === "..") {
    throw new HttpsError("invalid-argument", "Invalid organizer identity.");
  }
}
