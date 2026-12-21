import {PaymentProviderError} from "../providerPort";

/** The Stripe API version every checkout call pins. */
export const STRIPE_API_VERSION = "2026-02-25.clover";
const STRIPE_API = "https://api.stripe.com";

export type StripeFields = Array<[string, string]>;
export type StripeObject = Record<string, unknown>;

/**
 * Stripe's REST API for one platform secret key. Writes carry an
 * Idempotency-Key, so a POST whose answer was lost can be sent again and
 * returns the first result rather than acting twice. A call for a connected
 * account (direct charges) names it in the Stripe-Account header.
 */
export class StripeCheckoutClient {
  constructor(private readonly secretKey: string,
    private readonly fetchImpl: typeof fetch = fetch) {}

  /**
   * Reads one Stripe object or list.
   * @param {string} path API path, with its query.
   * @param {string | null} account Connected account, or null for the
   *   platform.
   * @return {Promise<StripeObject>} The response body.
   */
  get(path: string, account: string | null): Promise<StripeObject> {
    return this.send("GET", path, account, null, null);
  }

  /**
   * Writes once under an idempotency key.
   * @param {string} path API path.
   * @param {StripeFields} fields Form fields, in order.
   * @param {string} idempotencyKey The write's frozen key.
   * @param {string | null} account Connected account, or null.
   * @return {Promise<StripeObject>} The response body.
   */
  post(path: string, fields: StripeFields, idempotencyKey: string,
    account: string | null): Promise<StripeObject> {
    return this.send("POST", path, account, fields, idempotencyKey);
  }

  private async send(method: "GET" | "POST", path: string,
    account: string | null, fields: StripeFields | null,
    idempotencyKey: string | null): Promise<StripeObject> {
    const headers: Record<string, string> = {
      "Authorization": `Bearer ${this.secretKey}`,
      "Stripe-Version": STRIPE_API_VERSION,
    };
    if (account) headers["Stripe-Account"] = account;
    if (idempotencyKey) headers["Idempotency-Key"] = idempotencyKey;
    if (fields) headers["Content-Type"] = "application/x-www-form-urlencoded";
    let response: Response;
    try {
      response = await this.fetchImpl(`${STRIPE_API}${path}`, {method, headers,
        body: fields ? new URLSearchParams(fields).toString() : undefined});
    } catch {
      // The request may have reached Stripe: only a lookup can tell.
      throw new PaymentProviderError("Stripe could not be reached.",
        "outcomeUnknown");
    }
    const text = await response.text();
    let body: unknown = null;
    try {
      body = text ? JSON.parse(text) : null;
    } catch {
      body = null;
    }
    if (response.ok && body && typeof body === "object") {
      return body as StripeObject;
    }
    // A 4xx is Stripe refusing the request. A 5xx, a 429, a 409 (an
    // idempotent request still in flight) or a body that is not JSON leaves
    // the outcome open.
    const status = response.status;
    const refused = response.ok ? false :
      status >= 400 && status < 500 && status !== 429 && status !== 409;
    throw new PaymentProviderError(stripeErrorMessage(body),
      refused ? "rejected" : "outcomeUnknown", status);
  }
}

function stripeErrorMessage(body: unknown): string {
  const error = body && typeof body === "object" ?
    (body as {error?: {message?: unknown}}).error : undefined;
  return typeof error?.message === "string" ?
    `Stripe: ${error.message.slice(0, 200)}` : "Stripe request failed.";
}
