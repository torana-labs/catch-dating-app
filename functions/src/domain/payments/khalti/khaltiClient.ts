import {PaymentProviderError} from "../providerPort";

/**
 * Khalti's ePayment (KPG-2) API, for an organizer's own merchant account.
 * Every call is authorized with the organizer's secret key. Khalti sends no
 * webhook: a payment's outcome is only ever learned by {@link lookup}, and a
 * return URL's query string is never trusted by itself.
 *
 * Amounts are integers in paisa, as Khalti takes them. Errors never carry
 * Khalti's response bodies, which may echo the key or guest details.
 */
export type KhaltiMode = "test" | "live";

const hosts: Readonly<Record<KhaltiMode, string>> = {
  test: "https://dev.khalti.com",
  live: "https://khalti.com",
};
const paymentPageHosts: Readonly<Record<KhaltiMode, string>> = {
  test: "test-pay.khalti.com",
  live: "pay.khalti.com",
};

/**
 * The page a guest opens to pay a checkout. Khalti's initiate answer names
 * it too; Catch rebuilds it from the pidx so a payment saves nothing else.
 * @param {KhaltiMode} mode Sandbox or live.
 * @param {string} pidx The checkout.
 * @return {string} The payment page URL.
 */
export function khaltiPaymentPageUrl(mode: KhaltiMode, pidx: string): string {
  if (!isPidx(pidx)) {
    throw new PaymentProviderError("Khalti pidx is invalid.", "requestNotSent");
  }
  return `https://${paymentPageHosts[mode]}/?pidx=${pidx}`;
}

/** Khalti's smallest charge, in paisa (ten rupees). */
export const KHALTI_MINIMUM_AMOUNT_PAISA = 1000;

export interface KhaltiCheckout {
  pidx: string;
  /** The Khalti page the guest is sent to. */
  paymentUrl: string;
  expiresAtMillis: number;
}

/**
 * completed is the only success. expired and canceled are final failures.
 * initiated and pending may still complete.
 */
export type KhaltiLookupStatus = "completed" | "pending" | "initiated" |
  "expired" | "canceled" | "refunded" | "partiallyRefunded";

export interface KhaltiLookup {
  pidx: string;
  status: KhaltiLookupStatus;
  totalAmountPaisa: number;
  transactionId: string | null;
  feePaisa: number | null;
  refunded: boolean;
}

const lookupStatuses: Readonly<Record<string, KhaltiLookupStatus>> = {
  "Completed": "completed",
  "Pending": "pending",
  "Initiated": "initiated",
  "Expired": "expired",
  "User canceled": "canceled",
  "Refunded": "refunded",
  "Partially Refunded": "partiallyRefunded",
};

export class KhaltiClient {
  constructor(private readonly mode: KhaltiMode,
    private readonly fetchImpl: typeof fetch = fetch) {}

  /** Starts a payment. An abandoned one simply expires at Khalti. */
  async initiate(secretKey: string, input: {
    amountPaisa: number; purchaseOrderId: string; purchaseOrderName: string;
    returnUrl: string; websiteUrl: string;
  }): Promise<KhaltiCheckout> {
    if (!Number.isSafeInteger(input.amountPaisa) ||
        input.amountPaisa < KHALTI_MINIMUM_AMOUNT_PAISA ||
        !/^[A-Za-z0-9_-]{1,100}$/u.test(input.purchaseOrderId) ||
        !input.purchaseOrderName.trim() ||
        input.purchaseOrderName.length > 100 ||
        !input.returnUrl.startsWith("https://") ||
        !input.websiteUrl.startsWith("https://")) {
      throw new PaymentProviderError("Khalti checkout input is invalid.",
        "requestNotSent");
    }
    const {status, body} = await this.call(secretKey,
      "/api/v2/epayment/initiate/", {return_url: input.returnUrl,
        website_url: input.websiteUrl, amount: input.amountPaisa,
        purchase_order_id: input.purchaseOrderId,
        purchase_order_name: input.purchaseOrderName.trim()});
    if (status !== 200) this.failed(status);
    const pidx = body.pidx;
    const paymentUrl = body.payment_url;
    const expiresAtMillis = typeof body.expires_at === "string" ?
      Date.parse(body.expires_at) : NaN;
    if (!isPidx(pidx) || typeof paymentUrl !== "string" ||
        !this.isPaymentPage(paymentUrl) || !Number.isFinite(expiresAtMillis)) {
      throw new PaymentProviderError("Khalti returned an invalid checkout.",
        "outcomeUnknown");
    }
    return {pidx, paymentUrl, expiresAtMillis};
  }

  /** The one source of truth for a payment's outcome. */
  async lookup(secretKey: string, pidx: string): Promise<KhaltiLookup> {
    if (!isPidx(pidx)) {
      throw new PaymentProviderError("Khalti pidx is invalid.",
        "requestNotSent");
    }
    const {status, body} = await this.call(secretKey,
      "/api/v2/epayment/lookup/", {pidx});
    // Expired and canceled payments answer 400 with their status.
    if (status !== 200 && status !== 400) this.failed(status);
    const mapped = typeof body.status === "string" ?
      lookupStatuses[body.status] : undefined;
    if (!mapped || body.pidx !== pidx ||
        status === 400 && mapped !== "expired" && mapped !== "canceled") {
      this.failed(status);
    }
    const total = body.total_amount;
    const fee = body.fee;
    const transactionId = body.transaction_id;
    if (!Number.isSafeInteger(total) || (total as number) < 0) {
      throw new PaymentProviderError("Khalti returned an invalid lookup.",
        "outcomeUnknown");
    }
    return {pidx, status: mapped, totalAmountPaisa: total as number,
      transactionId: typeof transactionId === "string" && transactionId ?
        transactionId : null,
      feePaisa: Number.isSafeInteger(fee) ? fee as number : null,
      refunded: body.refunded === true};
  }

  /**
   * Refunds a completed payment in full. Partial refunds stay off until
   * Khalti confirms the unit its API takes (#2714).
   */
  async refundInFull(secretKey: string, transactionId: string):
    Promise<void> {
    if (!/^[A-Za-z0-9]{1,64}$/u.test(transactionId)) {
      throw new PaymentProviderError("Khalti transaction id is invalid.",
        "requestNotSent");
    }
    const {status} = await this.call(secretKey,
      `/api/merchant-transaction/${transactionId}/refund/`, null);
    if (status !== 200) this.failed(status);
  }

  /**
   * Whether Khalti accepts a secret key. Khalti has no key-check endpoint, so
   * this looks up a payment that cannot exist: a bad key answers 401, a good
   * one answers that the payment was not found. Nothing is created.
   */
  async acceptsKey(secretKey: string): Promise<boolean> {
    const {status} = await this.call(secretKey, "/api/v2/epayment/lookup/",
      {pidx: "catchKeyCheck00000000000"});
    if (status === 401) return false;
    if (status === 400 || status === 404) return true;
    throw new PaymentProviderError("Khalti key check was inconclusive.",
      status >= 500 ? "outcomeUnknown" : "rejected", status);
  }

  private isPaymentPage(value: string): boolean {
    try {
      const url = new URL(value);
      return url.protocol === "https:" && url.port === "" &&
        !url.username && !url.password &&
        url.hostname === paymentPageHosts[this.mode] &&
        url.toString().length <= 2048;
    } catch {
      return false;
    }
  }

  /** A 5xx, or a 200 Catch cannot read, may hide a completed call. */
  private failed(status: number): never {
    throw new PaymentProviderError("Khalti request failed.",
      status >= 500 || status === 200 ? "outcomeUnknown" : "rejected",
      status);
  }

  private async call(secretKey: string, path: string,
    payload: Record<string, unknown> | null):
    Promise<{status: number; body: Record<string, unknown>}> {
    if (typeof secretKey !== "string" || secretKey.length < 8 ||
        secretKey.length > 200 || /\s/u.test(secretKey)) {
      throw new PaymentProviderError("Khalti key is invalid.",
        "requestNotSent");
    }
    let response: Response;
    try {
      response = await this.fetchImpl(`${hosts[this.mode]}${path}`, {
        method: "POST", redirect: "error", signal: AbortSignal.timeout(15_000),
        headers: {"Authorization": `Key ${secretKey}`,
          "Content-Type": "application/json"},
        ...(payload ? {body: JSON.stringify(payload)} : {}),
      });
    } catch {
      throw new PaymentProviderError("Khalti request outcome is unknown.",
        "outcomeUnknown");
    }
    return {status: response.status, body: await boundedJson(response)};
  }
}

function isPidx(value: unknown): value is string {
  return typeof value === "string" && /^[A-Za-z0-9]{8,64}$/u.test(value);
}

/** Reads at most 64 KiB of a JSON object; anything else reads as empty. */
async function boundedJson(response: Response):
  Promise<Record<string, unknown>> {
  const reader = response.body?.getReader();
  if (!reader) return {};
  const chunks: Uint8Array[] = [];
  let size = 0;
  try {
    for (;;) {
      const {done, value} = await reader.read();
      if (done) break;
      size += value.length;
      if (size > 64 * 1024) return {};
      chunks.push(value);
    }
    const parsed: unknown = JSON.parse(Buffer.concat(chunks).toString("utf8"));
    return parsed && typeof parsed === "object" && !Array.isArray(parsed) ?
      parsed as Record<string, unknown> : {};
  } catch {
    return {};
  } finally {
    await reader.cancel().catch(() => undefined);
    reader.releaseLock();
  }
}
