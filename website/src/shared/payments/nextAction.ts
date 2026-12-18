import type {PublicOrganizerFormPayment} from "../../firebase";

/** What the guest's browser does next to pay, whatever the provider. */
export type PaymentNextAction =
  NonNullable<PublicOrganizerFormPayment["nextAction"]>;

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
 * with its checkout block: Razorpay needs one, the hosted pages none.
 */
export function validNextAction(value: unknown, hasCheckout: boolean): boolean {
  if (!record(value)) return false;
  switch (value.type) {
    case "razorpayCheckout":
      return exactly(value, ["type"]) && hasCheckout;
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

/** The provider page a payment hands the guest to, or null for Razorpay's in-page checkout. */
export function hostedPaymentPage(
  payment: {nextAction?: PaymentNextAction | null},
): Exclude<PaymentNextAction, {type: "razorpayCheckout"}> | null {
  const action = payment.nextAction;
  return action && action.type !== "razorpayCheckout" ? action : null;
}

/**
 * Leaves for the provider's own page. The provider returns the guest to this
 * page, which asks the server for the payment's status: coming back is never
 * evidence of payment.
 */
export function openHostedPaymentPage(
  action: Exclude<PaymentNextAction, {type: "razorpayCheckout"}>,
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

/** Whether the guest can pay now: Razorpay's checkout, or a provider page. */
export function canPay<
  T extends {checkout: unknown; nextAction?: PaymentNextAction | null},
>(payment: T | null | undefined): payment is T {
  return !!payment && (payment.checkout !== null || hostedPaymentPage(payment) !== null);
}
