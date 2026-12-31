import {brandWebUrl} from "../../../platform/generated/brand";

/**
 * Where a provider's hosted page returns a guest who started the checkout
 * in the guest app. Only `/app/booking/...` opens the app (the website's
 * apple-app-site-association and the app's Android link filter match it
 * alone), and the website redirects it to `/booking/...` for a guest
 * without the app. A website checkout carries no surface.
 */
export type PublicPaymentReturnSurface = "app";

/** The hosted page's return address for one public event payment. */
export function publicPaymentReturnUrl(payment: {
  eventId: string;
  returnSurface?: PublicPaymentReturnSurface;
}, paymentId: string): string {
  const prefix = payment.returnSurface === "app" ? "/app" : "";
  return brandWebUrl(`${prefix}/booking/${encodeURIComponent(
    payment.eventId)}?payment=${encodeURIComponent(paymentId)}`);
}
