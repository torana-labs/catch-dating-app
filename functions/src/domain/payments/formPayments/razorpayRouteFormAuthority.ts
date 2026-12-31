import {RAZORPAY_MARKET} from "../../../platform/payments/paymentRoutes";
import {HttpsError} from "firebase-functions/v2/https";
import type {OrganizerFormPaymentDocument as Payment} from
  "../../../platform/generated/firestoreAdminTypes";
import {validateOrganizerPaymentConnectionDocument} from
  "../../../platform/generated/validators/organizerPaymentConnectionDocument";
import {findOnboardedConnection, onboardedConnectionId,
  type OnboardedConnection} from "../hostPaymentAccounts";
import {assertPaymentRouteSnapshot, paymentRoutingSnapshotsMatch,
  type PaymentRoutingSnapshot} from
  "../paymentRouting";
import type {RazorpayPlatformPaymentConfig} from
  "../razorpayPlatformPaymentConfig";
import type {FormPaymentAuthority, FormPaymentMerchant} from
  "./formPaymentAuthority";
import {BRAND} from "../../../platform/generated/brand";

/** A ready Route linked account: its connection id (the binding) and the
 * provider ids a transfer is sent to. */
export interface ReadyRouteAccount {
  bindingId: string;
  account: {providerAccountId: string; razorpayProductId: string};
  connection: OnboardedConnection;
}

/** Reads the organizer's Route linked-account connection in the platform
 * mode; provider readiness is checked before reservation. */
export async function readReadyRouteAccount(params: {
  db: FirebaseFirestore.Firestore; tx?: FirebaseFirestore.Transaction;
  organizerId: string; mode: "test" | "live"; expectedBindingId?: string;
}): Promise<ReadyRouteAccount> {
  const {db, tx, organizerId, mode} = params;
  const bindingId = onboardedConnectionId(organizerId, "razorpayRoute", mode);
  if (params.expectedBindingId && params.expectedBindingId !== bindingId) {
    unavailable();
  }
  const {connection} = await findOnboardedConnection(db, organizerId,
    "razorpayRoute", mode, tx);
  if (!connection || !validateOrganizerPaymentConnectionDocument(connection)) {
    unavailable();
  }
  const {onboarding, accountId} = connection;
  if (connection.provider !== "razorpay" ||
      connection.status !== "ready" || connection.disconnectedAt ||
      connection.connection !== "linkedAccount" ||
      onboarding.country !== RAZORPAY_MARKET.merchantCountry ||
      onboarding.defaultCurrency.toUpperCase() !== RAZORPAY_MARKET.currency ||
      !onboarding.chargesEnabled || !onboarding.payoutsEnabled ||
      !onboarding.detailsSubmitted || onboarding.status !== "complete" ||
      !accountId || !onboarding.razorpayProductId ||
      onboarding.disabledReason ||
      onboarding.requirementsCurrentlyDue.length > 0 ||
      onboarding.requirementsPastDue.length > 0) unavailable();
  return {bindingId, connection, account: {providerAccountId: accountId,
    razorpayProductId: onboarding.razorpayProductId}};
}

/** One authority is constructed with one payment's immutable platform profile.
 * Existing captures/refunds continue on that profile even after owner/default
 * changes. Only a new order requires the current organizer binding to be ready.
 */
export class RazorpayRouteFormAuthority implements FormPaymentAuthority {
  constructor(private readonly db: FirebaseFirestore.Firestore,
    private readonly snapshot: PaymentRoutingSnapshot,
    private readonly config: RazorpayPlatformPaymentConfig) {
    assertPaymentRouteSnapshot(snapshot, {organizerId: snapshot.organizerId,
      purpose: "formFee", currency: snapshot.selection.currency});
    if (snapshot.selection.route !== "razorpayRoute" ||
        snapshot.selection.mode !== config.mode ||
        snapshot.merchantAccountId !== config.platformAccountId ||
        snapshot.checkoutKey !== config.keyId || snapshot.settlementHold) {
      unavailable();
    }
  }

  async resolve(payment: Payment): Promise<FormPaymentMerchant> {
    this.assertBound(payment);
    return {accountId: this.config.platformAccountId, mode: this.config.mode,
      authorizationHandle: this.config.keyId, checkoutKey: this.config.keyId,
      expiresAtMillis: Number.MAX_SAFE_INTEGER};
  }

  async assertReady(tx: FirebaseFirestore.Transaction, payment: Payment,
    merchant: FormPaymentMerchant): Promise<void> {
    this.assertBound(payment);
    const {account} = await readReadyRouteAccount({db: this.db, tx,
      organizerId: payment.organizerId, mode: this.config.mode,
      expectedBindingId: this.snapshot.bindingId});
    if (account.providerAccountId !== this.snapshot.destinationAccountId ||
        merchant.accountId !== this.config.platformAccountId ||
        merchant.checkoutKey !== this.config.keyId ||
        merchant.mode !== this.config.mode) unavailable();
  }

  private assertBound(payment: Payment): void {
    if (!payment.routing) unavailable();
    assertPaymentRouteSnapshot(payment.routing, {
      organizerId: payment.organizerId,
      purpose: "formFee", currency: payment.currency,
      amountMinor: payment.amountPaise});
    if (!paymentRoutingSnapshotsMatch(payment.routing, this.snapshot)) {
      unavailable();
    }
    if (payment.connectionId !== null ||
        payment.accountId !== this.config.platformAccountId ||
        payment.mode !== this.config.mode) unavailable();
  }
}

function unavailable(): never {
  throw new HttpsError("failed-precondition",
    `The organizer's ${BRAND.name} collection account is not ready for this ` +
    "payment.");
}
