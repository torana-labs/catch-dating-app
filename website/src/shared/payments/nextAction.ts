import type {PublicOrganizerFormPayment} from "../../firebase";
import {openRazorpayCheckout, type Checkout, type CheckoutCallback} from "./razorpayCheckout";

/** What the guest's browser does next to pay, whatever the provider: the wire shape. */
export type PaymentNextAction =
  NonNullable<PublicOrganizerFormPayment["nextAction"]>;

/**
 * A provider's own checkout SDK, opened over the page with the payment's
 * checkout block. The provider is a catalog provider id; the legacy
 * `razorpayCheckout` reads as this with provider razorpay.
 */
export interface SdkCheckoutAction {type: "sdkCheckout"; provider: string}

/** A provider's own page the guest leaves for (Khalti, eSewa, Stripe Checkout). */
export type HostedPaymentPageAction =
  Exclude<PaymentNextAction, {type: "razorpayCheckout" | "sdkCheckout"}>;

/** The payment's next step, with both SDK spellings read as one provider-keyed action. */
export type PaymentNextStep = SdkCheckoutAction | HostedPaymentPageAction;

type SdkCheckoutOpener = (checkout: Checkout, organizerName: string,
  signal: AbortSignal) => Promise<CheckoutCallback | null>;

/**
 * Each SDK provider's checkout, keyed by catalog provider id. Razorpay is the
 * only one today; another adds its opener here, and the website then
 * follows sdkCheckout steps that name it.
 */
const sdkCheckouts: Readonly<Record<string, SdkCheckoutOpener>> = {
  razorpay: (checkout, organizerName, signal) =>
    openRazorpayCheckout(checkout, organizerName, signal),
};

/** Whether this website can open the provider's SDK checkout. */
export const opensSdkCheckout = (provider: unknown): provider is string =>
  typeof provider === "string" && Object.hasOwn(sdkCheckouts, provider);

/**
 * Opens the SDK checkout the action names. A provider this website has no
 * checkout for throws, the path any other step it cannot follow takes.
 */
export function openSdkCheckout(action: SdkCheckoutAction, checkout: Checkout,
  organizerName: string, signal: AbortSignal): Promise<CheckoutCallback | null> {
  if (!opensSdkCheckout(action.provider)) {
    return Promise.reject(new Error("Unsupported payment checkout."));
  }
  return sdkCheckouts[action.provider](checkout, organizerName, signal);
}

/** The wire step as the website reads it: `razorpayCheckout` is Razorpay's sdkCheckout. */
export function readNextAction(action: PaymentNextAction): PaymentNextStep {
  return action.type === "razorpayCheckout" ? {type: "sdkCheckout", provider: "razorpay"} : action;
}

// Mirrors payment_next_action.schema.json: only provider hosts, so a
// response can never send a guest anywhere else.
export const providerPage =
  /^https:\/\/(pay\.khalti\.com|test-pay\.khalti\.com|epay\.esewa\.com\.np|rc-epay\.esewa\.com\.np|checkout\.stripe\.com)\//u;
export const fieldName = /^[A-Za-z][A-Za-z0-9_]{0,63}$/u;

const record = (value: unknown): value is Record<string, unknown> =>
  !!value && typeof value === "object" && !Array.isArray(value);
const exactly = (value: Record<string, unknown>, keys: string[]) =>
  Object.keys(value).length === keys.length && keys.every((key) => key in value);
const pageUrl = (value: unknown): value is string =>
  typeof value === "string" && value.length <= 2048 && providerPage.test(value);

/**
 * Whether a payment's nextAction is one the website can follow, and agrees
 * with its checkout block: an SDK checkout needs one, the hosted pages none.
 * An SDK provider this website has no checkout for is a step it cannot follow.
 */
export function validNextAction(value: unknown, hasCheckout: boolean): boolean {
  if (!record(value)) return false;
  switch (value.type) {
    // The legacy spelling of sdkCheckout for Razorpay, which servers emit
    // until every installed app reads sdkCheckout.
    case "razorpayCheckout":
      return exactly(value, ["type"]) && hasCheckout;
    case "sdkCheckout":
      return exactly(value, ["type", "provider"]) && opensSdkCheckout(value.provider) &&
        hasCheckout;
    case "redirect":
      return exactly(value, ["type", "url"]) && pageUrl(value.url) && !hasCheckout;
    case "formPost": {
      const fields = value.fields;
      return exactly(value, ["type", "url", "fields"]) && pageUrl(value.url) &&
        !hasCheckout && record(fields) && Object.keys(fields).length <= 30 &&
        Object.entries(fields).every(([name, field]) => fieldName.test(name) &&
          typeof field === "string" && field.length <= 2048);
    }
    default:
      return false;
  }
}

/** The provider page a payment hands the guest to, or null for an in-page SDK checkout. */
export function hostedPaymentPage(
  payment: {nextAction?: PaymentNextAction | null},
): HostedPaymentPageAction | null {
  const action = payment.nextAction ? readNextAction(payment.nextAction) : null;
  return action && action.type !== "sdkCheckout" ? action : null;
}

/**
 * The SDK checkout a payment opens over the page, or null when it has no
 * checkout block or pays on a provider page. Older servers send no
 * nextAction, which with a checkout block means Razorpay's.
 */
export function sdkCheckoutAction(
  payment: {checkout: unknown; nextAction?: PaymentNextAction | null},
): SdkCheckoutAction | null {
  if (payment.checkout === null || payment.checkout === undefined) return null;
  const action = payment.nextAction ? readNextAction(payment.nextAction) :
    {type: "sdkCheckout" as const, provider: "razorpay"};
  return action.type === "sdkCheckout" ? action : null;
}

/**
 * Leaves for the provider's own page. The provider returns the guest to this
 * page, which asks the server for the payment's status: coming back is never
 * evidence of payment.
 */
export function openHostedPaymentPage(
  action: HostedPaymentPageAction,
  page: Pick<Window, "location" | "document"> = window,
): void {
  if (!pageUrl(action.url)) throw new Error("Unsupported payment page.");
  if (action.type === "redirect") {
    page.location.assign(action.url);
    return;
  }
  const form = page.document.createElement("form");
  form.method = "POST";
  form.action = action.url;
  form.style.display = "none";
  for (const [name, value] of Object.entries(action.fields)) {
    const input = page.document.createElement("input");
    input.type = "hidden";
    input.name = name;
    input.value = value;
    form.append(input);
  }
  page.document.body.append(form);
  form.submit();
}

/** Whether the guest can pay now: an SDK checkout, or a provider page. */
export function canPay<
  T extends {checkout: unknown; nextAction?: PaymentNextAction | null},
>(payment: T | null | undefined): payment is T {
  return !!payment && (payment.checkout !== null || hostedPaymentPage(payment) !== null);
}
