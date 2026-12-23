import {type CheckoutProvider, PaymentProviderError, PROVIDER_CAPABILITIES,
  type ProviderCheckout, type ProviderPayment, type ProviderRefund} from
  "../providerPort";
import {KhaltiClient, type KhaltiLookup,
  type KhaltiMode} from "./khaltiClient";

/** Khalti charges Nepali rupees only. */
const KHALTI_CURRENCY = "NPR";

/**
 * The page a Khalti checkout sends the guest to and back from. A provider is
 * built for one payment, so its checkout page is known up front; recovery,
 * reconciliation and refunds need none.
 */
export interface KhaltiCheckoutPage {
  /** Where Khalti returns the guest: the Catch page they paid from, which
   * asks the server for the payment's status. */
  returnUrl: string;
  /** The website Khalti names as the merchant's. */
  websiteUrl: string;
  /** What the guest is paying for, shown on Khalti's page. */
  title: string;
}

/**
 * Khalti's ePayment API on the provider port (#2714). The credential is the
 * organizer's secret key, resolved from the key vault for the payment's
 * saved connection.
 *
 * Khalti's vocabulary maps onto the port like this:
 * - checkout: a pidx. Khalti binds it to nothing else Catch can query, so the
 *   checkout carries this payment's receipt, which the pidx was created for.
 * - payment: the completed transaction behind a pidx, identified by its
 *   transaction id.
 * - refund: the pidx's own refunded state. Khalti refunds a transaction in
 *   full and keeps no separate refund identity, so the refund id is the pidx.
 *
 * Khalti sends no webhook and signs no return: every outcome comes from a
 * lookup, and a guest's return only asks the processor to reconcile.
 */
export class KhaltiCheckoutProvider implements CheckoutProvider {
  readonly capabilities = PROVIDER_CAPABILITIES.khalti;
  private readonly client: Pick<KhaltiClient, "initiate" | "lookup" |
    "refundInFull">;

  constructor(private readonly options: {
    mode: KhaltiMode;
    receipt: string;
    /** Null for runtimes that only recover existing payments. */
    page: KhaltiCheckoutPage | null;
    client?: Pick<KhaltiClient, "initiate" | "lookup" | "refundInFull">;
  }) {
    this.client = options.client ?? new KhaltiClient(options.mode);
  }

  async createCheckout(secretKey: string, input: {
    amount: number; currency: string; receipt: string;
  }): Promise<ProviderCheckout> {
    const {page} = this.options;
    if (!page || input.currency !== KHALTI_CURRENCY ||
        input.receipt !== this.options.receipt) {
      throw new PaymentProviderError("Khalti checkout input is invalid.",
        "requestNotSent");
    }
    const checkout = await this.client.initiate(secretKey, {
      amountPaisa: input.amount, purchaseOrderId: input.receipt,
      purchaseOrderName: page.title.slice(0, 100),
      returnUrl: page.returnUrl, websiteUrl: page.websiteUrl});
    return {id: checkout.pidx, amount: input.amount,
      currency: KHALTI_CURRENCY, receipt: input.receipt, status: "created"};
  }

  /** Khalti cannot find a payment by Catch's order reference. A checkout
   * whose creation outcome is unknown was never shown to a guest, so it
   * can only expire at Khalti; the payment expires here too. */
  async findCheckoutByReceipt(): Promise<ProviderCheckout | null> {
    return null;
  }

  async fetchCheckout(secretKey: string, pidx: string):
    Promise<ProviderCheckout> {
    const lookup = await this.client.lookup(secretKey, pidx);
    return {id: pidx, amount: lookup.totalAmountPaisa,
      currency: KHALTI_CURRENCY, receipt: this.options.receipt,
      status: paid(lookup) ? "paid" :
        lookup.status === "initiated" ? "created" : "attempted"};
  }

  async listCheckoutPayments(secretKey: string, pidx: string):
    Promise<ProviderPayment[]> {
    const payment = observed(await this.client.lookup(secretKey, pidx));
    return payment ? [payment] : [];
  }

  /** Khalti looks payments up by pidx only; the processor reconciles a
   * checkout's payments instead. */
  async fetchPayment(): Promise<ProviderPayment> {
    throw new PaymentProviderError("Khalti payments are looked up by pidx.",
      "requestNotSent");
  }

  /** Khalti captures automatically, so the processor never calls this. */
  async capturePayment(): Promise<ProviderPayment> {
    throw new PaymentProviderError("Khalti captures automatically.",
      "requestNotSent");
  }

  /**
   * Refunds the payment in full, at most once: a payment Khalti already
   * shows as refunded (an earlier attempt whose answer was lost) is not
   * refunded again.
   */
  async refundPayment(secretKey: string, input: {
    paymentId: string; checkoutId: string; amount: number;
    idempotencyKey: string;
  }): Promise<ProviderRefund> {
    const before = await this.client.lookup(secretKey, input.checkoutId);
    if (before.transactionId !== input.paymentId ||
        before.totalAmountPaisa !== input.amount) {
      throw new PaymentProviderError("Khalti refund input is invalid.",
        "requestNotSent");
    }
    if (!before.refunded) {
      if (before.status !== "completed") {
        throw new PaymentProviderError("Khalti payment is not refundable.",
          "rejected");
      }
      await this.client.refundInFull(secretKey, input.paymentId);
    }
    return this.fetchRefund(secretKey, input.checkoutId);
  }

  async fetchRefund(secretKey: string, pidx: string): Promise<ProviderRefund> {
    const lookup = await this.client.lookup(secretKey, pidx);
    if (!lookup.transactionId) {
      throw new PaymentProviderError("Khalti refund is unknown.",
        "outcomeUnknown");
    }
    return {id: pidx, paymentId: lookup.transactionId,
      amount: lookup.totalAmountPaisa, currency: KHALTI_CURRENCY,
      status: lookup.refunded ? "processed" : "pending"};
  }

  /** Khalti signs nothing it returns, so no return proves anything. */
  verifyReturn(): boolean {
    return false;
  }
}

function paid(lookup: KhaltiLookup): boolean {
  return lookup.status === "completed" || lookup.refunded ||
    lookup.status === "refunded" || lookup.status === "partiallyRefunded";
}

/**
 * What a lookup says about the guest's payment. Pending and initiated
 * checkouts have no payment yet; an expired or cancelled one is a final
 * failure the guest cannot retry on the same pidx.
 */
function observed(lookup: KhaltiLookup): ProviderPayment | null {
  if (lookup.status === "initiated" || lookup.status === "pending") {
    return null;
  }
  if (lookup.status === "expired" || lookup.status === "canceled") {
    return {id: lookup.pidx, orderId: lookup.pidx,
      amount: lookup.totalAmountPaisa, currency: KHALTI_CURRENCY,
      status: "failed", captured: false, amountRefunded: 0};
  }
  if (!lookup.transactionId) {
    throw new PaymentProviderError("Khalti payment has no transaction.",
      "outcomeUnknown");
  }
  const refunded = lookup.refunded || lookup.status === "refunded";
  if (lookup.status === "partiallyRefunded" && !refunded) {
    // Catch never refunds part of a Khalti payment; one that was, in
    // Khalti's dashboard, is an anomaly the processor sends to review.
    return {id: lookup.transactionId, orderId: lookup.pidx,
      amount: lookup.totalAmountPaisa, currency: KHALTI_CURRENCY,
      status: "captured", captured: true, amountRefunded: 1,
      fee: lookup.feePaisa, tax: null};
  }
  return {id: lookup.transactionId, orderId: lookup.pidx,
    amount: lookup.totalAmountPaisa, currency: KHALTI_CURRENCY,
    status: refunded ? "refunded" : "captured", captured: true,
    amountRefunded: refunded ? lookup.totalAmountPaisa : 0,
    fee: lookup.feePaisa, tax: null};
}

/**
 * The page a hosted checkout sends the guest to and back from, whichever
 * provider runs it. The return URL names the payment, so the page asks the
 * server for its status; the hold's end bounds the provider's own page.
 */
export interface HostedCheckoutPage extends KhaltiCheckoutPage {
  /** When the payment's hold ends. */
  expiresAtMillis: number;
}
