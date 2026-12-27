import * as logger from "firebase-functions/logger";
import {GUEST_PAYMENTS, type GuestPaymentPurpose} from "../../payments/guestPayments";
import type {PaymentRoutingSnapshot} from "../../payments/paymentRouting";
import {routedProvider} from "../../payments/checkout/nextAction";
import {isStripeRoute} from "../../payments/stripe/stripeCollection";
import {publicPaymentExecutionFor} from
  "../../bookings/publicRegistration/runtime";
import {offerPaymentExecutionFor} from "../offerPayments/offerPaymentRuntime";
import {routedFormPaymentProcessor} from
  "../formPayments/formPaymentRoutingRuntime";

/**
 * Stripe Checkout events on the guest payment ledgers (#2956). A session
 * names its payment by the payment's receipt, in `client_reference_id` and
 * `metadata[receipt]`. The event body is never trusted: it only says which
 * ledger document to reconcile. The payment's own execution then looks the
 * session up through the payment's saved routing, so the outcome always
 * comes from Stripe, never from the event.
 */
export const STRIPE_LEDGER_EVENTS: readonly string[] = [
  "checkout.session.completed",
  "checkout.session.async_payment_succeeded",
  "checkout.session.async_payment_failed",
  "checkout.session.expired",
];

/** The receipt each ledger gives Stripe. Public event and offer payments
 * use their own id; a form payment's receipt is derived from its id, so it
 * is found by query. */
const RECEIPTS: ReadonlyArray<{
  pattern: RegExp; purpose: GuestPaymentPurpose; byId: boolean;
}> = [
  {pattern: /^pp_[a-f0-9]{32}$/u, purpose: "publicEvent", byId: true},
  {pattern: /^ep_[a-f0-9]{32}$/u, purpose: "offer", byId: true},
  {pattern: /^cfp_[a-f0-9]{32}$/u, purpose: "form", byId: false},
];

/** What a reconcile leaves behind, as far as the webhook needs to know. */
interface ReconciledLedger {
  status: string;
  providerOrderId: string | null;
}

type Reconcile = (db: FirebaseFirestore.Firestore, paymentId: string) =>
  Promise<ReconciledLedger>;

export interface StripeLedgerWebhookDeps {
  reconcile: Record<GuestPaymentPurpose, Reconcile>;
}

export const defaultStripeLedgerWebhookDeps: StripeLedgerWebhookDeps = {
  reconcile: {
    publicEvent: async (db, paymentId) =>
      (await publicPaymentExecutionFor({db, paymentId})).reconcile(),
    offer: async (db, paymentId) =>
      (await offerPaymentExecutionFor({db, paymentId})).reconcile(),
    form: (db, paymentId) =>
      routedFormPaymentProcessor(db).reconcile(paymentId),
  },
};

/**
 * The session id and ledger receipt a Checkout Session event names, or null
 * when the session is not a ledger payment's (a legacy booking session).
 * @param {unknown} object The event's data object.
 * @return {object | null} The session id, receipt and receipt rule.
 */
export function stripeLedgerReference(object: unknown): {
  sessionId: string; receipt: string; purpose: GuestPaymentPurpose;
  byId: boolean;
} | null {
  if (!record(object)) return null;
  const sessionId = object.id;
  const metadata = record(object.metadata) ? object.metadata : {};
  const receipt = typeof object.client_reference_id === "string" &&
    object.client_reference_id.length > 0 ?
    object.client_reference_id : metadata.receipt;
  if (typeof sessionId !== "string" || typeof receipt !== "string") {
    return null;
  }
  const rule = RECEIPTS.find(({pattern}) => pattern.test(receipt));
  return rule ? {sessionId, receipt, purpose: rule.purpose,
    byId: rule.byId} : null;
}

/**
 * Reconciles the ledger payment a Checkout Session event names.
 * @param {object} input The verified event's type, id and data object.
 * @param {StripeLedgerWebhookDeps} deps Each ledger's reconcile.
 * @return {Promise<boolean>} Whether the event was a ledger payment's and is
 *   handled. An event that names a missing or mismatched payment is handled
 *   without acting, so Stripe stops retrying it.
 */
export async function handleStripeLedgerEvent(input: {
  db: FirebaseFirestore.Firestore;
  eventId: string;
  eventType: string;
  object: unknown;
}, deps: StripeLedgerWebhookDeps = defaultStripeLedgerWebhookDeps):
  Promise<boolean> {
  if (!STRIPE_LEDGER_EVENTS.includes(input.eventType)) return false;
  const reference = stripeLedgerReference(input.object);
  if (!reference) return false;
  const {db} = input;
  const {sessionId, receipt, purpose} = reference;
  const ids = {eventId: input.eventId, eventType: input.eventType, sessionId,
    receipt};
  const found = await findLedgerPayment(db, reference);
  if (found === "ambiguous") {
    throw new Error("More than one ledger payment matches a Stripe receipt.");
  }
  if (!found) {
    logger.warn("Stripe webhook names no ledger payment", ids);
    return true;
  }
  const {paymentId, data} = found;
  const mismatch = ledgerMismatch(data, {purpose, receipt, sessionId});
  if (mismatch) {
    logger.warn("Stripe webhook does not match its ledger payment",
      {...ids, paymentId, mismatch});
    return true;
  }
  const updated = await deps.reconcile[purpose](db, paymentId);
  if (!updated.providerOrderId ||
      ["creatingOrder", "orderUnknown"].includes(updated.status)) {
    // Checkout creation may still own its lease. A non-2xx answer makes
    // Stripe send the event again instead of losing it.
    throw new Error("Stripe ledger payment recovery is pending.");
  }
  return true;
}

async function findLedgerPayment(db: FirebaseFirestore.Firestore,
  reference: {receipt: string; purpose: GuestPaymentPurpose; byId: boolean}):
  Promise<{paymentId: string; data: Record<string, unknown>} | null |
    "ambiguous"> {
  const payments = db.collection(GUEST_PAYMENTS);
  if (reference.byId) {
    const snap = await payments.doc(reference.receipt).get();
    const data = snap.data();
    return snap.exists && record(data) ?
      {paymentId: reference.receipt, data} : null;
  }
  const matches = await payments.where("purpose", "==", reference.purpose)
    .where("receipt", "==", reference.receipt).limit(2).get();
  if (matches.docs.length > 1) return "ambiguous";
  const doc = matches.docs[0];
  const data = doc?.data();
  return doc && record(data) ? {paymentId: doc.id, data} : null;
}

/**
 * Why a ledger payment cannot be the one a Stripe session names, or null.
 * @param {Record<string, unknown>} data The ledger document.
 * @param {object} expected What the session names.
 * @return {string | null} The failed check, an id-free code.
 */
function ledgerMismatch(data: Record<string, unknown>, expected: {
  purpose: GuestPaymentPurpose; receipt: string; sessionId: string;
}): string | null {
  if (data.purpose !== expected.purpose) return "purpose";
  if (data.receipt !== expected.receipt) return "receipt";
  const routing = data.routing;
  if (!record(routing) || !record(routing.selection) ||
      typeof routing.selection.route !== "string" ||
      !isStripeRoute(routing.selection.route) ||
      routedProvider(routing as unknown as PaymentRoutingSnapshot) !==
        "stripe") {
    return "provider";
  }
  const orderId = data.providerOrderId;
  if (orderId !== null && orderId !== undefined &&
      orderId !== expected.sessionId) return "session";
  return null;
}

function record(value: unknown): value is Record<string, unknown> {
  return !!value && typeof value === "object" && !Array.isArray(value);
}
