/**
 * One ledger for every guest checkout: public event registration, paid form
 * submissions and event offers. Each document's `purpose` names the flow that
 * owns it, and each flow keeps its own contract and parser over the shared
 * money core (amount, provider ids, refunds, routing, status). Ids carry a
 * per-flow prefix (pp_, fp_, ep_, ap_, mp_), so flows never share an id.
 * In-app Catch booking payments are purpose `booking` (see
 * bookingPayments.ts), keyed by the provider payment id or an auto id.
 */
export const GUEST_PAYMENTS = "guestPayments";

export type GuestPaymentPurpose = "publicEvent" | "form" | "offer";

export const GUEST_PAYMENT_PURPOSES: readonly GuestPaymentPurpose[] =
  ["publicEvent", "form", "offer"];

/**
 * A payment the organizer collected themselves (payment link, local
 * transfer or cash) and confirms: purpose `attested`, id prefix ap_ (see
 * attestedPayments/attestedPayment.ts). It is deliberately not a
 * GuestPaymentPurpose and not in GUEST_PAYMENT_PURPOSES: bills, sales,
 * receipts, payment issues, growth and analytics read provider checkouts
 * by those purposes, and Catch takes no commission on money it never
 * handled.
 */
export const ATTESTED_GUEST_PAYMENT_PURPOSE = "attested";

export type AttestedGuestPaymentPurpose =
  typeof ATTESTED_GUEST_PAYMENT_PURPOSE;

export const ATTESTED_GUEST_PAYMENT_ID_PREFIX = "ap_";

/**
 * One prepaid host membership period: purpose `membership`, id prefix mp_
 * (see hostMemberships/prepaidPayment.ts). It runs on the shared checkout
 * processor, but it is deliberately not a GuestPaymentPurpose and not in
 * GUEST_PAYMENT_PURPOSES: its hostMembershipCharges document is the only
 * billing source, so bills must not read the payment too, and sales, payment
 * issues, growth, analytics, organizer refunds and the Stripe ledger webhook
 * serve event and form checkouts. Guest receipts read it by name.
 */
export const MEMBERSHIP_GUEST_PAYMENT_PURPOSE = "membership";

export type MembershipGuestPaymentPurpose =
  typeof MEMBERSHIP_GUEST_PAYMENT_PURPOSE;

export const MEMBERSHIP_GUEST_PAYMENT_ID_PREFIX = "mp_";
