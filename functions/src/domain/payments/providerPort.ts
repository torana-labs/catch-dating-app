/**
 * The one interface every payment provider implements (#2954).
 *
 * Processors for event admission, offers and form fees talk to this port,
 * never to a provider class. A provider plugs in by implementing
 * {@link CheckoutProvider} and declaring its {@link ProviderCapabilities};
 * routing (paymentRoutes.ts) decides which provider and money flow a payment
 * uses, and the saved routing snapshot pins that choice for the payment's
 * whole life.
 *
 * Vocabulary, provider-neutral on purpose:
 * - checkout: what the guest is asked to pay (a Razorpay order, a Stripe
 *   Checkout Session, a Khalti pidx, an eSewa transaction).
 * - payment: one attempt by the guest against a checkout.
 * - refund: money returned against one payment.
 * Amounts are integers in the currency's minor unit; adapters convert at
 * their own edge when a provider wants major units.
 */

import {OutsideServiceError} from "../../platform/callables/outsideService";
import {paymentsCatalog} from "../../platform/generated/paymentsCatalog";

export type PaymentProviderId = keyof typeof paymentsCatalog.providers;

/** What a provider can do. Processors branch on these, never on identity. */
export interface ProviderCapabilities {
  /** How a payment's outcome is learned. Truth always comes from a lookup;
   * `lookupOnly` providers send no webhook, so reconciliation must poll. */
  confirmation: "webhookThenLookup" | "lookupOnly";
  /** `manual`: an authorized payment must be captured by the processor. */
  capture: "manual" | "automatic";
  /** `manual`: the organizer refunds in their own dashboard and confirms. */
  refund: "api" | "manual";
  partialRefund: boolean;
  /** `prepaid`: no automatic debit; a membership period is a one-off payment
   * with renewal reminders. */
  recurring: "native" | "prepaid";
  /** What the guest's client does to pay. */
  guestAction: "sdk" | "redirect" | "formPost";
  /** How an organizer's own account is connected. */
  accountConnection: "oauth" | "hostedOnboarding" | "apiKeys";
  /** Whether Catch can take its fee at source and settle the rest. */
  split: boolean;
  /** The smallest charge, in the merchant currency's minor units. */
  minimumAmountMinor: number;
}

/**
 * Declared capabilities per provider, from contracts/catalogs/payments.json.
 * Razorpay's are exercised in production code today. The others come from
 * the providers' published documentation and are confirmed again when each
 * adapter lands (Stripe #2956, Khalti #2714, eSewa #2716).
 */
export const PROVIDER_CAPABILITIES: Readonly<
  Record<PaymentProviderId, Readonly<ProviderCapabilities>>> =
  Object.fromEntries(Object.entries(paymentsCatalog.providers).map(
    ([id, provider]) => [id, provider.abilities])) as
    Record<PaymentProviderId, ProviderCapabilities>;

export interface ProviderCheckout {
  id: string;
  amount: number;
  /** ISO 4217 code, upper case. */
  currency: string;
  receipt: string;
  status: "created" | "attempted" | "paid";
  /** The provider's page for this checkout when its id alone does not give
   * it (Stripe's hosted Checkout); absent for every other provider. */
  pageUrl?: string | null;
}

export interface ProviderPayment {
  id: string;
  /** The checkout this payment belongs to, when the provider links them. */
  orderId: string | null;
  amount: number;
  currency: string;
  status: "created" | "authorized" | "captured" | "refunded" | "failed";
  captured: boolean;
  amountRefunded: number;
  /** The provider's fee including tax, and the tax within it; null until
   * known or when the provider does not report fees. */
  fee?: number | null;
  tax?: number | null;
}

export interface ProviderRefund {
  id: string;
  paymentId: string;
  amount: number;
  currency: string;
  status: "pending" | "processed" | "failed";
}

/** A provider call failed. `disposition` says whether money may have moved:
 * only `outcomeUnknown` requires recovery by receipt or lookup. */
export class PaymentProviderError extends OutsideServiceError {
  constructor(
    message: string,
    readonly disposition: "requestNotSent" | "rejected" | "outcomeUnknown",
    readonly httpStatus: number | null = null,
  ) {
    super(message, "The payment service", disposition === "rejected");
    this.name = "PaymentProviderError";
  }
}

/**
 * The checkout half of a provider: start, recover, observe, capture and
 * refund. `credential` is the opaque handle the routing runtime resolved for
 * the payment's saved merchant (an OAuth token, a platform key id, an
 * organizer's API key reference); adapters never read policy themselves.
 */
export interface CheckoutProvider {
  readonly capabilities: Readonly<ProviderCapabilities>;
  createCheckout(credential: string, input: {
    amount: number; currency: string; receipt: string;
  }): Promise<ProviderCheckout>;
  /** Read-only recovery after creation had an uncertain outcome. */
  findCheckoutByReceipt(credential: string, receipt: string):
    Promise<ProviderCheckout | null>;
  fetchCheckout(credential: string, checkoutId: string):
    Promise<ProviderCheckout>;
  listCheckoutPayments(credential: string, checkoutId: string):
    Promise<ProviderPayment[]>;
  fetchPayment(credential: string, paymentId: string):
    Promise<ProviderPayment>;
  /** Only called when the provider's capabilities say `capture: manual`. */
  capturePayment(credential: string, paymentId: string, amount: number,
    currency: string): Promise<ProviderPayment>;
  /** `checkoutId` is the checkout the payment belongs to; providers that
   * track refunds on the checkout (Khalti) read it there. */
  refundPayment(credential: string, input: {
    paymentId: string; checkoutId: string; amount: number;
    idempotencyKey: string;
  }): Promise<ProviderRefund>;
  fetchRefund(credential: string, refundId: string): Promise<ProviderRefund>;
  /** Checks what the guest's client returned. A true result only says which
   * payment to look up; it never marks anything paid by itself. */
  verifyReturn(input: {
    serverOrderId: string; paymentId: string; signature: string;
  }): boolean;
}

/** An ISO 4217 alphabetic code as providers and contracts carry it. */
export function isCurrencyCode(value: unknown): value is string {
  return typeof value === "string" && /^[A-Z]{3}$/u.test(value);
}

/** The provider's view of the organizer's share of a marketplace payment. */
export interface HeldSettlement {
  transferId: string;
  orderId: string;
  onHold: boolean;
  settlementStatus: "on_hold" | "pending" | "settled";
}

/**
 * A provider that splits a payment at capture and holds the organizer's
 * share until the platform releases it (Razorpay Route today; Stripe
 * destination charges later). Settlement asks for this ability, never for a
 * provider by name.
 */
export interface HeldSettlementProvider extends CheckoutProvider {
  inspectSettlement(handle: string, input: {
    orderId: string; paymentId: string; receipt: string;
  }): Promise<HeldSettlement>;
  releaseSettlement(handle: string, input: {
    orderId: string; paymentId: string; receipt: string; transferId: string;
  }): Promise<HeldSettlement>;
}

/** What a provider sent to a webhook endpoint, and what should have signed
 * it. `accountId` is the merchant account the endpoint serves. */
export interface ProviderWebhookInput {
  rawBody: Buffer;
  signature: string | undefined;
  secret: string;
  accountId: string;
}

/** What a verified webhook names. It only says which payment to look up;
 * the payment's own lookup decides what happened. */
export interface ProviderWebhookEvent {
  event: string;
  /** False for an event that needs no work here. */
  supported: boolean;
  orderId: string | null;
  paymentId: string | null;
}

/** A provider that reports payments to a webhook. `parseWebhook` checks the
 * signature over the exact bytes and the merchant account, and throws
 * `InvalidPaymentWebhook` for anything else. */
export interface WebhookProvider extends CheckoutProvider {
  parseWebhook(input: ProviderWebhookInput): ProviderWebhookEvent;
}

/** Whether a checkout provider can hold and release a marketplace split. */
export function holdsSettlement(provider: CheckoutProvider):
  provider is HeldSettlementProvider {
  const candidate = provider as Partial<HeldSettlementProvider>;
  return typeof candidate.inspectSettlement === "function" &&
    typeof candidate.releaseSettlement === "function";
}
