import {RAZORPAY_MARKET} from "../../../platform/payments/paymentRoutes";
import type {PaymentDocument} from "../../../platform/generated/firestoreAdminTypes";
import {RazorpayPaymentProvider} from
  "../formPayments/razorpayPaymentProvider";
import {PaymentProviderError} from "../providerPort";
import {razorpayKeyId, razorpayKeySecret} from "../razorpay";
import {stripeSecretKey} from "../stripe";
import {assertLegacyRazorpayRefundAuthorization,
  type LegacyRazorpayRefundAuthorization,
  type LegacyRefundAttempt, type LegacyRefundIntent} from "./intent";
import type {LegacyRefundObservation, LegacyRefundProvider} from "./processor";

import {LegacyRefundReviewRequired} from "./errors";
import {
  assertRazorpayOrderOwnership,
  type OwnedRazorpayOrderEvidence,
  razorpayRuntimeProject,
  resolveRazorpayOrderOwnership,
} from "../razorpayOrderOwnership";

interface RazorpayRefundDispatchAuthorization extends
  LegacyRazorpayRefundAuthorization {
  preflightPendingAttempt: Pick<LegacyRefundAttempt,
    "amountMinor" | "idempotencyKey"> | null;
}

/** Native checkout used Catch's platform credentials. Organizer routing changes
 * cannot redirect an existing refund to a different account or provider.
 */
export class NativeCancellationRefundProvider implements LegacyRefundProvider {
  constructor(private readonly config: {
    razorpayCredentials: () => {keyId: string; secret: string};
    stripeSecret: () => string;
    fetchImpl?: typeof fetch;
  } = {razorpayCredentials: () => ({keyId: razorpayKeyId.value(),
    secret: razorpayKeySecret.value()}),
  stripeSecret: () => stripeSecretKey.value()}) {}

  async verifyPayment(payment: PaymentDocument, intent: LegacyRefundIntent):
    Promise<unknown> {
    if (intent.provider === "razorpay") {
      if (intent.currency !== RAZORPAY_MARKET.currency ||
        intent.attempts.some((attempt) =>
          attempt.state === "pending" && attempt.amountMinor < 100)) review();
      const {client, token} = this.razorpay();
      const [authorization, observed] = await Promise.all([
        this.authorizeRazorpayRefund(payment),
        razorpayResult(client.fetchPayment(token, intent.providerPaymentId)),
      ]);
      assertLegacyRazorpayRefundAuthorization(payment, authorization);
      if (intent.razorpayOwnership?.projectId !==
          authorization.runtimeProjectId ||
          intent.razorpayOwnership.schema !== "1") review();
      if (observed.orderId !== intent.orderId ||
          observed.amount !== payment.amount ||
          observed.currency !== intent.currency || !observed.captured ||
          !["captured", "refunded"].includes(observed.status)) review();
      assertRazorpayRefundCumulative(intent, observed.amountRefunded);
      const pending = intent.attempts.filter((attempt) =>
        attempt.state === "pending");
      return {...authorization, preflightPendingAttempt: pending.length === 1 ?
        {amountMinor: pending[0].amountMinor,
          idempotencyKey: pending[0].idempotencyKey} : null};
    }
    if (!intent.stripeAccountId ||
        !/^acct_[A-Za-z0-9]+$/u.test(intent.stripeAccountId)) review();
    const observed = await this.stripe(
      `/v1/payment_intents/${intent.providerPaymentId}`);
    const transfer = record(observed.transfer_data);
    if (observed.object !== "payment_intent" ||
        observed.id !== intent.providerPaymentId ||
        observed.status !== "succeeded" || observed.amount !== payment.amount ||
        observed.amount_received !== payment.amount ||
        observed.currency !== intent.currency.toLowerCase() ||
        transfer.destination !== intent.stripeAccountId ||
        observed.on_behalf_of !== intent.stripeAccountId ||
        (observed.application_fee_amount ?? 0) !==
          (payment.applicationFeeAmount ?? 0)) review();
    return undefined;
  }

  /** Fresh order ownership proof used before any Razorpay refund intent or
   * provider effect. Persisted payment context can constrain but never create
   * this capability.
   */
  async authorizeRazorpayRefund(payment: PaymentDocument):
    Promise<LegacyRazorpayRefundAuthorization> {
    if ((payment.provider ?? "razorpay") !== "razorpay") review();
    const order = await this.razorpayOrder(payment.orderId);
    const runtimeProjectId = razorpayRuntimeProject();
    const ownership = resolveRazorpayOrderOwnership({runtimeProjectId,
      order, frozenContexts: [payment.razorpayOwnership,
        payment.cancellationRefund?.razorpayOwnership]});
    if (ownership.kind !== "owned") review();
    const authorization = {evidence: ownership.evidence, runtimeProjectId};
    assertLegacyRazorpayRefundAuthorization(payment, authorization);
    return authorization;
  }

  async createRefund(intent: LegacyRefundIntent, attempt: LegacyRefundAttempt,
    authorization?: unknown):
    Promise<LegacyRefundObservation> {
    if (intent.provider === "razorpay") {
      const refundAuthorization = requireRazorpayAuthorization(
        authorization, intent.orderId);
      const {client, token} = this.razorpay();
      await this.refreshRazorpayAuthorization(intent, attempt,
        refundAuthorization, client, token);
      const result = await razorpayResult(client.refundPayment(token, {
        paymentId: intent.providerPaymentId, amount: attempt.amountMinor,
        idempotencyKey: attempt.idempotencyKey}));
      return {id: result.id, paymentId: result.paymentId,
        amountMinor: result.amount, currency: result.currency,
        state: result.status};
    }
    const body = new URLSearchParams({payment_intent: intent.providerPaymentId,
      amount: String(attempt.amountMinor), reverse_transfer: "true",
      refund_application_fee: String(intent.refundApplicationFee)});
    return stripeRefund(await this.stripe("/v1/refunds", body,
      attempt.idempotencyKey));
  }

  async fetchRefund(intent: LegacyRefundIntent, attempt: LegacyRefundAttempt,
    authorization?: unknown):
    Promise<LegacyRefundObservation> {
    const id = attempt.providerRefundId;
    if (!id) review();
    if (intent.provider === "razorpay") {
      const refundAuthorization = requireRazorpayAuthorization(
        authorization, intent.orderId);
      const {client, token} = this.razorpay();
      await this.refreshRazorpayAuthorization(intent, attempt,
        refundAuthorization, client, token);
      const result = await razorpayResult(client.fetchRefund(token, id));
      return {id: result.id, paymentId: result.paymentId,
        amountMinor: result.amount, currency: result.currency,
        state: result.status};
    }
    if (!/^re_[A-Za-z0-9]+$/u.test(id)) review();
    return stripeRefund(await this.stripe(`/v1/refunds/${id}`));
  }

  private razorpay(): {client: RazorpayPaymentProvider; token: string} {
    const credentials = this.config.razorpayCredentials();
    if (!credentials.keyId || !credentials.secret) {
      throw new Error("Native refund credentials are unavailable.");
    }
    return {client: new RazorpayPaymentProvider({
      signatureSecret: credentials.secret,
      authorization: () => `Basic ${Buffer.from(
        `${credentials.keyId}:${credentials.secret}`).toString("base64")}`,
    }, this.config.fetchImpl), token: credentials.secret};
  }

  /** Reclassify the mutable provider marker after the local claim and before
   * any refund dispatch or refund observation can affect local state.
   */
  private async refreshRazorpayAuthorization(intent: LegacyRefundIntent,
    attempt: LegacyRefundAttempt,
    authorization: RazorpayRefundDispatchAuthorization,
    client: RazorpayPaymentProvider, token: string):
    Promise<void> {
    const runtimeProjectId = razorpayRuntimeProject();
    const [order, observed] = await Promise.all([
      this.razorpayOrder(intent.orderId),
      razorpayResult(client.fetchPayment(token, intent.providerPaymentId)),
    ]);
    const ownership = resolveRazorpayOrderOwnership({runtimeProjectId,
      order,
      frozenContexts: [intent.razorpayOwnership]});
    if (ownership.kind !== "owned") review();
    assertRazorpayOrderOwnership({evidence: ownership.evidence,
      orderId: intent.orderId, runtimeProjectId});
    if (observed.orderId !== intent.orderId ||
        observed.currency !== intent.currency || !observed.captured ||
        !["captured", "refunded"].includes(observed.status)) review();
    assertRazorpayRefundCumulative(intent, observed.amountRefunded, attempt,
      authorization.preflightPendingAttempt);
  }

  private async razorpayOrder(orderId: string): Promise<{
    id: unknown; notes?: unknown;
  }> {
    if (!/^order_[A-Za-z0-9]+$/u.test(orderId)) review();
    const credentials = this.config.razorpayCredentials();
    if (!credentials.keyId || !credentials.secret) {
      throw new Error("Native refund credentials are unavailable.");
    }
    let response: Response;
    try {
      response = await (this.config.fetchImpl ?? fetch)(
        `https://api.razorpay.com/v1/orders/${orderId}`, {
          method: "GET", redirect: "error", signal: AbortSignal.timeout(15_000),
          headers: {Authorization: `Basic ${Buffer.from(
            `${credentials.keyId}:${credentials.secret}`).toString("base64")}`,
          },
        });
    } catch {
      throw new Error("Native refund provider request failed.");
    }
    if (!response.ok) {
      await response.body?.cancel().catch(() => undefined);
      if (permanentRejection(response.status)) review();
      throw new Error("Native refund provider request failed.");
    }
    const body = await boundedJson(response);
    if (body.entity !== "order" || body.id !== orderId) review();
    return {id: body.id, notes: body.notes};
  }

  /** Bounded transport never puts provider bodies or credentials in logs. */
  private async stripe(path: string, body?: URLSearchParams, key?: string):
    Promise<Record<string, unknown>> {
    const secret = this.config.stripeSecret();
    if (!secret) throw new Error("Native refund credentials are unavailable.");
    const response = await (this.config.fetchImpl ?? fetch)(
      `https://api.stripe.com${path}`, {
        method: body ? "POST" : "GET", redirect: "error",
        signal: AbortSignal.timeout(15_000), body,
        headers: {"Authorization": `Bearer ${secret}`,
          "Stripe-Version": "2026-02-25.clover",
          "Content-Type": "application/x-www-form-urlencoded",
          ...(key ? {"Idempotency-Key": key} : {})},
      });
    if (!response.ok) {
      await response.body?.cancel().catch(() => undefined);
      if (permanentRejection(response.status)) review();
      throw new Error("Native refund provider request failed.");
    }
    const reader = response.body?.getReader();
    if (!reader) throw new Error("Native refund response is unavailable.");
    const chunks: Uint8Array[] = [];
    let size = 0;
    try {
      for (;;) {
        const {done, value} = await reader.read();
        if (done) break;
        size += value.length;
        if (size > 64 * 1024) throw new Error("Refund response exceeds limit.");
        chunks.push(value);
      }
    } finally {
      await reader.cancel().catch(() => undefined);
      reader.releaseLock();
    }
    return record(JSON.parse(Buffer.concat(chunks).toString("utf8")));
  }
}

/** A fresh provider total may equal locally confirmed refunds or include the
 * one persisted unresolved attempt whose exact idempotency key will be reused.
 * Any other delta could be an external/legacy refund and must stop before POST.
 */
function assertRazorpayRefundCumulative(intent: LegacyRefundIntent,
  amountRefunded: number, expectedAttempt?: LegacyRefundAttempt,
  preflightPendingAttempt?: Pick<LegacyRefundAttempt,
    "amountMinor" | "idempotencyKey"> | null): void {
  const pending = intent.attempts.filter((value) =>
    value.state === "pending");
  if (pending.length > 1 || expectedAttempt &&
      !pending.some((value) =>
        value.idempotencyKey === expectedAttempt.idempotencyKey &&
        value.amountMinor === expectedAttempt.amountMinor)) review();
  const allowed = new Set([intent.confirmedAmountMinor]);
  if (pending.length === 1 && (expectedAttempt === undefined ||
      preflightPendingAttempt?.idempotencyKey === pending[0].idempotencyKey &&
      preflightPendingAttempt.amountMinor === pending[0].amountMinor)) {
    allowed.add(intent.confirmedAmountMinor + pending[0].amountMinor);
  }
  if (!allowed.has(amountRefunded)) review();
}

function requireRazorpayAuthorization(value: unknown, orderId: string):
  RazorpayRefundDispatchAuthorization {
  try {
    const authorization = value as RazorpayRefundDispatchAuthorization;
    assertRazorpayOrderOwnership({
      evidence: authorization.evidence as OwnedRazorpayOrderEvidence,
      orderId,
      runtimeProjectId: authorization.runtimeProjectId,
    });
    if (authorization.runtimeProjectId !== razorpayRuntimeProject()) review();
    const pending = authorization.preflightPendingAttempt;
    if (pending !== null && (typeof pending !== "object" ||
        !Number.isSafeInteger(pending.amountMinor) ||
        pending.amountMinor <= 0 ||
        typeof pending.idempotencyKey !== "string" ||
        pending.idempotencyKey.length === 0)) review();
    return authorization;
  } catch {
    review();
  }
}

async function boundedJson(response: Response):
  Promise<Record<string, unknown>> {
  const reader = response.body?.getReader();
  if (!reader) throw new Error("Native refund response is unavailable.");
  const chunks: Uint8Array[] = [];
  let size = 0;
  try {
    for (;;) {
      const {done, value} = await reader.read();
      if (done) break;
      size += value.length;
      if (size > 64 * 1024) throw new Error("Refund response exceeds limit.");
      chunks.push(value);
    }
  } finally {
    await reader.cancel().catch(() => undefined);
    reader.releaseLock();
  }
  return record(JSON.parse(Buffer.concat(chunks).toString("utf8")));
}

function stripeRefund(value: Record<string, unknown>): LegacyRefundObservation {
  if (value.object !== "refund" || typeof value.id !== "string" ||
      !/^re_[A-Za-z0-9]+$/u.test(value.id) ||
      typeof value.payment_intent !== "string" ||
      !/^pi_[A-Za-z0-9]+$/u.test(value.payment_intent) ||
      typeof value.amount !== "number" || !Number.isSafeInteger(value.amount) ||
      value.amount <= 0 || typeof value.currency !== "string" ||
      !/^[a-z]{3}$/u.test(value.currency) ||
      !["pending", "requires_action", "succeeded", "failed", "canceled"]
        .includes(String(value.status))) review();
  // A destination refund must also return the organizer's transferred funds.
  if (value.status === "succeeded" &&
      (typeof value.transfer_reversal !== "string" ||
        !/^trr_[A-Za-z0-9]+$/u.test(value.transfer_reversal))) review();
  return {id: value.id as string, paymentId: value.payment_intent as string,
    amountMinor: value.amount as number,
    currency: (value.currency as string).toUpperCase(),
    state: value.status === "succeeded" ? "processed" :
      value.status === "pending" ? "pending" : "failed"};
}

function record(value: unknown): Record<string, unknown> {
  if (!value || typeof value !== "object" || Array.isArray(value)) review();
  return value as Record<string, unknown>;
}
function review(): never {
  throw new LegacyRefundReviewRequired("Native refund needs reconciliation.");
}


function permanentRejection(status: number): boolean {
  return status >= 400 && status < 500 && ![408, 409, 429].includes(status);
}
async function razorpayResult<T>(request: Promise<T>): Promise<T> {
  try {
    return await request;
  } catch (error) {
    if (error instanceof PaymentProviderError &&
        error.httpStatus !== null && permanentRejection(error.httpStatus)) {
      review();
    }
    throw error;
  }
}
