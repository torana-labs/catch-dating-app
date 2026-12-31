import {type CheckoutProvider, isCurrencyCode, PaymentProviderError,
  PROVIDER_CAPABILITIES, type ProviderCheckout, type ProviderPayment,
  type ProviderRefund} from "../providerPort";
import {StripeCheckoutClient, type StripeFields, type StripeObject} from
  "./stripeCheckoutClient";

/** Stripe keeps a Checkout Session open for at least 30 minutes. */
export const STRIPE_MIN_SESSION_MILLIS = 30 * 60 * 1000;
/** Margin over Stripe's minimum, so clock skew never makes it refuse. */
export const STRIPE_SESSION_MARGIN_MILLIS = 60 * 1000;
/** A session whose creation answer was lost is searched for this far back:
 * no session lives longer than an hour here. */
const RECOVERY_WINDOW_SECONDS = 2 * 60 * 60;

/**
 * Who is charged and where the money goes. Destination charges run on the
 * platform and transfer the organizer's share to their account; direct
 * charges run on the organizer's own account. Either way Catch's fee is the
 * application fee, so it is taken at source (#2956).
 */
export interface StripeChargeTerms {
  kind: "destination" | "direct";
  /** The organizer's connected account. */
  accountId: string;
  paymentAmountMinor: number;
  applicationFeeMinor: number;
  /** ISO 4217, upper case: the payment's frozen currency. */
  currency: string;
}

/** The page a Stripe checkout sends the guest to and back from. */
export interface StripeCheckoutPage {
  /** Where Stripe returns a guest who paid; `{CHECKOUT_SESSION_ID}` is
   * filled in by Stripe. */
  successUrl: string;
  /** Where Stripe returns a guest who left without paying. */
  cancelUrl: string;
  /** What the guest is paying for, shown on Stripe's page. */
  title: string;
  /** When the payment's hold ends. Stripe's session ends then too, or at
   * Stripe's 30-minute minimum when the hold is shorter. */
  expiresAtMillis: number;
}

/**
 * Stripe Checkout on the provider port (#2956). The credential is the
 * platform key's handle; the secret itself is bound when the provider is
 * built for one payment, with that payment's frozen charge terms.
 *
 * Stripe's vocabulary maps onto the port like this:
 * - checkout: a Checkout Session (`cs_`), created under an Idempotency-Key
 *   derived from the payment's receipt, so a lost answer is never a second
 *   session.
 * - payment: the session's PaymentIntent (`pi_`).
 * - refund: a Refund (`re_`), created under the refund's frozen key.
 *
 * Every outcome comes from a lookup. A webhook or the guest's return only
 * says which session to reconcile; Stripe signs neither return nor anything
 * the client can be trusted with.
 */
export class StripeCheckoutProvider implements CheckoutProvider {
  readonly capabilities = PROVIDER_CAPABILITIES.stripe;
  private readonly client: Pick<StripeCheckoutClient, "get" | "post">;
  private readonly terms: Readonly<StripeChargeTerms>;
  private readonly now: () => number;

  constructor(private readonly options: {
    keyHandle: string;
    secretKey: string;
    mode: "test" | "live";
    receipt: string;
    terms: StripeChargeTerms;
    /** Null for runtimes that only recover existing payments. */
    page: StripeCheckoutPage | null;
    client?: Pick<StripeCheckoutClient, "get" | "post">;
    now?: () => number;
  }) {
    const {mode, secretKey, terms} = options;
    if (!new RegExp(`^(sk|rk)_${mode}_[A-Za-z0-9]+$`, "u").test(secretKey) ||
        !/^acct_[A-Za-z0-9]+$/u.test(terms.accountId) ||
        !["destination", "direct"].includes(terms.kind) ||
        !isCurrencyCode(terms.currency) ||
        !Number.isSafeInteger(terms.paymentAmountMinor) ||
        terms.paymentAmountMinor < PROVIDER_CAPABILITIES.stripe
          .minimumAmountMinor ||
        !Number.isSafeInteger(terms.applicationFeeMinor) ||
        terms.applicationFeeMinor < 0 ||
        terms.applicationFeeMinor >= terms.paymentAmountMinor) {
      throw invalid("Stripe provider setup is invalid.");
    }
    this.terms = Object.freeze({...terms});
    this.client = options.client ?? new StripeCheckoutClient(secretKey);
    this.now = options.now ?? Date.now;
  }

  async createCheckout(handle: string, input: {
    amount: number; currency: string; receipt: string;
  }): Promise<ProviderCheckout> {
    this.assertHandle(handle);
    const {page} = this.options;
    if (!page || input.receipt !== this.options.receipt ||
        input.amount !== this.terms.paymentAmountMinor ||
        input.currency !== this.terms.currency) {
      throw invalid("Stripe checkout input is invalid.");
    }
    const expiresAtMillis = Math.max(page.expiresAtMillis,
      this.now() + STRIPE_MIN_SESSION_MILLIS + STRIPE_SESSION_MARGIN_MILLIS);
    const {terms} = this;
    const fields: StripeFields = [
      ["mode", "payment"],
      ["client_reference_id", input.receipt],
      ["success_url", page.successUrl],
      ["cancel_url", page.cancelUrl],
      ["expires_at", String(Math.floor(expiresAtMillis / 1000))],
      ["line_items[0][quantity]", "1"],
      ["line_items[0][price_data][currency]", input.currency.toLowerCase()],
      ["line_items[0][price_data][unit_amount]", String(input.amount)],
      ["line_items[0][price_data][product_data][name]",
        page.title.slice(0, 120)],
      ["metadata[receipt]", input.receipt],
      ["payment_intent_data[metadata][receipt]", input.receipt],
    ];
    if (terms.applicationFeeMinor > 0) {
      fields.push(["payment_intent_data[application_fee_amount]",
        String(terms.applicationFeeMinor)]);
    }
    if (terms.kind === "destination") {
      fields.push(
        ["payment_intent_data[transfer_data][destination]", terms.accountId],
        ["payment_intent_data[on_behalf_of]", terms.accountId]);
    }
    const session = await this.client.post("/v1/checkout/sessions", fields,
      `checkout_${input.receipt}`, this.account());
    return this.checkout(session);
  }

  /** A session is found by its receipt among the recent ones. Stripe cannot
   * filter sessions by reference, but none outlives the recovery window. */
  async findCheckoutByReceipt(handle: string, receipt: string):
    Promise<ProviderCheckout | null> {
    this.assertHandle(handle);
    if (receipt !== this.options.receipt) {
      throw invalid("Stripe receipt is invalid.");
    }
    const since = Math.floor(this.now() / 1000) - RECOVERY_WINDOW_SECONDS;
    let after: string | null = null;
    for (let page = 0; page < 5; page++) {
      const list = await this.client.get("/v1/checkout/sessions?limit=100" +
        `&created[gte]=${since}` +
        (after ? `&starting_after=${encodeURIComponent(after)}` : ""),
      this.account());
      const sessions = Array.isArray(list.data) ?
        list.data as StripeObject[] : [];
      const found = sessions.find((session) =>
        session.client_reference_id === receipt);
      if (found) return this.checkout(found);
      if (list.has_more !== true || sessions.length === 0) return null;
      after = text(sessions.at(-1)!.id);
    }
    throw new PaymentProviderError("Stripe sessions could not all be read.",
      "outcomeUnknown");
  }

  async fetchCheckout(handle: string, sessionId: string):
    Promise<ProviderCheckout> {
    this.assertHandle(handle);
    return this.checkout(await this.session(sessionId));
  }

  async listCheckoutPayments(handle: string, sessionId: string):
    Promise<ProviderPayment[]> {
    this.assertHandle(handle);
    const session = await this.session(sessionId, true);
    const intent = session.payment_intent;
    if (intent && typeof intent === "object") {
      const payment = this.payment(intent as StripeObject, session.id);
      if (payment) return [payment];
    }
    // A session that ended unpaid can never be paid again.
    return session.status === "expired" ? [{id: text(session.id),
      orderId: text(session.id), amount: this.terms.paymentAmountMinor,
      currency: this.terms.currency, status: "failed", captured: false,
      amountRefunded: 0}] : [];
  }

  async fetchPayment(handle: string, paymentId: string):
    Promise<ProviderPayment> {
    this.assertHandle(handle);
    const intent = await this.intent(paymentId);
    const sessions = await this.client.get("/v1/checkout/sessions?limit=1" +
      `&payment_intent=${encodeURIComponent(paymentId)}`, this.account());
    const session = Array.isArray(sessions.data) ?
      (sessions.data as StripeObject[])[0] : undefined;
    const payment = this.payment(intent, session?.id ?? null);
    if (!payment) {
      throw new PaymentProviderError("Stripe payment is not final yet.",
        "outcomeUnknown");
    }
    return payment;
  }

  /** Stripe captures automatically, so the processor never calls this. */
  async capturePayment(): Promise<ProviderPayment> {
    throw invalid("Stripe captures automatically.");
  }

  /**
   * Refunds the payment in full under the refund's frozen key. A destination
   * charge takes the organizer's transfer back and returns Catch's fee, so
   * a refunded guest costs neither side a commission.
   */
  async refundPayment(handle: string, input: {
    paymentId: string; checkoutId: string; amount: number;
    idempotencyKey: string;
  }): Promise<ProviderRefund> {
    this.assertHandle(handle);
    if (input.amount !== this.terms.paymentAmountMinor ||
        !/^pi_[A-Za-z0-9]+$/u.test(input.paymentId)) {
      throw invalid("Stripe refund input is invalid.");
    }
    const fields: StripeFields = [
      ["payment_intent", input.paymentId],
      ["amount", String(input.amount)],
      ["metadata[receipt]", this.options.receipt],
    ];
    if (this.terms.applicationFeeMinor > 0) {
      fields.push(["refund_application_fee", "true"]);
    }
    if (this.terms.kind === "destination") {
      fields.push(["reverse_transfer", "true"]);
    }
    return this.refund(await this.client.post("/v1/refunds", fields,
      input.idempotencyKey, this.account()));
  }

  async fetchRefund(handle: string, refundId: string):
    Promise<ProviderRefund> {
    this.assertHandle(handle);
    if (!/^(re|pyr)_[A-Za-z0-9]+$/u.test(refundId)) {
      throw invalid("Stripe refund id is invalid.");
    }
    return this.refund(await this.client.get(`/v1/refunds/${refundId}`,
      this.account()));
  }

  /** Stripe signs no return, so no return proves anything. */
  verifyReturn(): boolean {
    return false;
  }

  private assertHandle(handle: string) {
    if (handle !== this.options.keyHandle) {
      throw invalid("Stripe credential does not match this payment.");
    }
  }

  /** Direct charges are made on the organizer's own account. */
  private account(): string | null {
    return this.terms.kind === "direct" ? this.terms.accountId : null;
  }

  private async session(sessionId: string, expand = false):
    Promise<StripeObject> {
    if (!/^cs_[A-Za-z0-9_]+$/u.test(sessionId)) {
      throw invalid("Stripe session id is invalid.");
    }
    return this.client.get(`/v1/checkout/sessions/${sessionId}` +
      (expand ? "?expand[]=payment_intent.latest_charge.balance_transaction" :
        ""), this.account());
  }

  private intent(paymentId: string): Promise<StripeObject> {
    if (!/^pi_[A-Za-z0-9]+$/u.test(paymentId)) {
      throw invalid("Stripe payment id is invalid.");
    }
    return this.client.get(`/v1/payment_intents/${paymentId}` +
      "?expand[]=latest_charge.balance_transaction", this.account());
  }

  /** A session as the port's checkout, proving it is this payment's. */
  private checkout(session: StripeObject): ProviderCheckout {
    const id = text(session.id);
    if (!id.startsWith("cs_") ||
        session.client_reference_id !== this.options.receipt ||
        session.amount_total !== this.terms.paymentAmountMinor ||
        upper(session.currency) !== this.terms.currency) {
      throw unexpected("Stripe session does not match the payment.");
    }
    return {id, amount: this.terms.paymentAmountMinor,
      currency: this.terms.currency, receipt: this.options.receipt,
      status: session.payment_status === "paid" ? "paid" :
        session.status === "open" ? "created" : "attempted",
      pageUrl: typeof session.url === "string" ? session.url : null};
  }

  /**
   * What a PaymentIntent says about the guest's payment, or null while the
   * guest may still pay or Stripe is still processing.
   */
  private payment(intent: StripeObject, sessionId: unknown):
    ProviderPayment | null {
    const id = text(intent.id);
    if (!id.startsWith("pi_") ||
        intent.amount !== this.terms.paymentAmountMinor ||
        upper(intent.currency) !== this.terms.currency) {
      throw unexpected("Stripe payment does not match the payment.");
    }
    const base = {id, orderId: typeof sessionId === "string" ? sessionId : null,
      amount: this.terms.paymentAmountMinor, currency: this.terms.currency};
    if (intent.status === "canceled") {
      return {...base, status: "failed", captured: false, amountRefunded: 0};
    }
    if (intent.status === "requires_capture") {
      return {...base, status: "authorized", captured: false,
        amountRefunded: 0};
    }
    if (intent.status !== "succeeded") return null;
    const charge = intent.latest_charge && typeof intent.latest_charge ===
      "object" ? intent.latest_charge as StripeObject : null;
    const refunded = typeof charge?.amount_refunded === "number" ?
      charge.amount_refunded : 0;
    const balance = charge?.balance_transaction &&
      typeof charge.balance_transaction === "object" ?
      charge.balance_transaction as StripeObject : null;
    // Stripe reports its fee in the settlement currency; one in another
    // currency than the payment's is not comparable, so it is not reported.
    const fee = balance && upper(balance.currency) === this.terms.currency &&
      typeof balance.fee === "number" ? balance.fee : null;
    return {...base, captured: true, amountRefunded: refunded,
      status: refunded >= this.terms.paymentAmountMinor ? "refunded" :
        "captured", fee, tax: null};
  }

  private refund(refund: StripeObject): ProviderRefund {
    const id = text(refund.id);
    const paymentId = typeof refund.payment_intent === "string" ?
      refund.payment_intent : text((refund.payment_intent as
        StripeObject | null)?.id);
    // Most refunds are `re_`; some payment methods' are `pyr_`.
    if (!/^(re|pyr)_/u.test(id) || !paymentId.startsWith("pi_") ||
        refund.amount !== this.terms.paymentAmountMinor ||
        upper(refund.currency) !== this.terms.currency) {
      throw unexpected("Stripe refund does not match the payment.");
    }
    return {id, paymentId, amount: this.terms.paymentAmountMinor,
      currency: this.terms.currency,
      status: refund.status === "succeeded" ? "processed" :
        refund.status === "failed" || refund.status === "canceled" ?
          "failed" : "pending"};
  }
}

function text(value: unknown): string {
  return typeof value === "string" ? value : "";
}

function upper(value: unknown): string {
  return typeof value === "string" ? value.toUpperCase() : "";
}

function invalid(message: string): PaymentProviderError {
  return new PaymentProviderError(message, "requestNotSent");
}

function unexpected(message: string): PaymentProviderError {
  return new PaymentProviderError(message, "outcomeUnknown");
}
