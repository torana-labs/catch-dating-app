import {isIP} from "node:net";

/**
 * The one rule for a link an organizer gives guests to pay them outside
 * Catch checkout: a reusable payment page or a personal payment request,
 * from any provider. It is checked as text only and never fetched.
 *
 * A link is accepted when it is canonical public HTTPS on the default port,
 * names a domain (not an IP address or localhost), and carries no
 * credentials or fragment.
 */
export const PAYMENT_LINK_MAX_LENGTH = 2048;

/**
 * @param {unknown} value A link as the organizer entered it.
 * @return {string | null} The link when it is acceptable, otherwise null.
 */
export function organizerPaymentLink(value: unknown): string | null {
  if (typeof value !== "string" || value.length === 0 ||
      value.length > PAYMENT_LINK_MAX_LENGTH) return null;
  let url: URL;
  try {
    url = new URL(value);
  } catch {
    return null;
  }
  const host = url.hostname;
  if (url.protocol !== "https:" || url.username || url.password ||
      url.hash || url.port !== "" || host.startsWith("[") ||
      isIP(host) !== 0 || host === "localhost" ||
      host.endsWith(".localhost") || !host.includes(".") ||
      url.toString() !== value) return null;
  return value;
}

/**
 * @param {unknown} value A link as the organizer entered it.
 * @return {boolean} Whether {@link organizerPaymentLink} accepts it.
 */
export function isOrganizerPaymentLink(value: unknown): value is string {
  return organizerPaymentLink(value) !== null;
}
