import {isCatchCheckoutCurrency} from "../../../platform/payments/paymentRoutes";
import {
  EventPaymentTerms, EventPreferenceError, OfferPaymentSnapshot,
  PaymentTermsSnapshot,
} from "./types";
import {
  canonicalJson, eventPaymentTermsHash, validateEventPaymentTerms,
} from "./resolve";
import {BRAND} from "../../../platform/generated/brand";

/** Freezes event-local terms for one explicit offer, never for admission. */
export function snapshotOfferPaymentTerms(input: {
  terms: EventPaymentTerms;
  nowMillis: number;
  eventStartsAtMillis: number;
  /** Server integration opt-in, never a caller-supplied preference. */
  allowCatchCheckout?: boolean;
  /**
   * The currency the offer asks for, from eventPaymentCurrency: the event's
   * own when the terms name another. Defaults to the terms' currency. The
   * snapshot still pins the terms' revision and hash, so stored terms and
   * offers issued against them are unchanged.
   */
  currency?: string | null;
}): PaymentTermsSnapshot {
  const {terms, nowMillis, eventStartsAtMillis} = input;
  const currency = input.currency === undefined ? terms.currency :
    input.currency;
  if (!Number.isSafeInteger(nowMillis) ||
      !Number.isSafeInteger(eventStartsAtMillis) ||
      nowMillis >= eventStartsAtMillis) {
    throw new EventPreferenceError("incomplete",
      "The event has started or has no valid start time.");
  }
  const validity = terms.offerValidityMinutes;
  if (!Number.isSafeInteger(validity) || validity === null ||
      validity < 5 || validity > 10080) {
    throw new EventPreferenceError("incomplete",
      "Choose offer validity before recording an offer.");
  }
  const expiresAtMillis = Math.min(
    nowMillis + validity * 60_000, eventStartsAtMillis
  );
  if (!Number.isSafeInteger(expiresAtMillis) ||
      expiresAtMillis <= nowMillis) {
    throw new EventPreferenceError("incomplete",
      "Offer expiry must precede the event.");
  }
  if (terms.expectedAmountMinor !== null &&
      terms.expectedAmountMinor > 0 && !terms.preferredCollection) {
    throw new EventPreferenceError("incomplete",
      "Choose how the expected amount will be collected.");
  }
  let paymentLinkUrl: string | null = null;
  switch (terms.preferredCollection) {
  case "reusablePage":
    if (!terms.paymentLink.enabled || terms.paymentLink.url === null) {
      throw new EventPreferenceError("incomplete",
        "Turn on a payment link for this event.");
    }
    paymentLinkUrl = terms.paymentLink.url;
    break;
  case "manualInstructions":
    if (!terms.paymentInstructions) {
      throw new EventPreferenceError("incomplete",
        "Enter payment instructions for this event.");
    }
    break;
  case "personalRequest":
    throw new EventPreferenceError("incomplete",
      "Create a recipient-bound request for this person first.");
  case "catchCheckout":
    if (!input.allowCatchCheckout || !isCatchCheckoutCurrency(currency) ||
        !Number.isSafeInteger(terms.expectedAmountMinor) ||
        terms.expectedAmountMinor === null || terms.expectedAmountMinor < 100) {
      throw new EventPreferenceError("incomplete",
        `${BRAND.name} checkout needs a supported amount and verified ` +
        "integration.");
    }
    break;
  }
  return {
    eventPaymentRevision: terms.revision,
    eventPaymentHash: eventPaymentTermsHash(terms),
    paymentLinkUrl,
    paymentInstructions: terms.paymentInstructions,
    expectedAmountMinor: terms.expectedAmountMinor,
    currency,
    messageTemplate: terms.offerMessageTemplate,
    expiresAtMillis,
  };
}

export interface PaymentChangePreview {
  changedFields: string[];
  candidateRevision: number;
  priorOfferCount: number;
  existingOffersKeepOriginalTerms: true;
  requiresOfferReview: boolean;
}

/**
 * Preview only. Persisting terms and reissuing offers are separate actions.
 * @feature payment-change-preview
 */
export function previewEventPaymentChange(input: {
  current: EventPaymentTerms;
  candidate: EventPaymentTerms;
  expectedRevision: number;
  existingOffers: readonly (OfferPaymentSnapshot | PaymentTermsSnapshot)[];
}): PaymentChangePreview {
  const {current, candidate, expectedRevision, existingOffers} = input;
  validateEventPaymentTerms(current);
  validateEventPaymentTerms(candidate);
  if (current.revision !== expectedRevision ||
      candidate.revision !== current.revision + 1) {
    throw new EventPreferenceError("stale",
      "Event payment settings changed. Reload before saving.");
  }
  const fields = [
    "preferredCollection", "paymentLink", "paymentInstructions",
    "expectedAmountMinor", "currency", "offerValidityMinutes",
    "offerMessageTemplate",
  ] as const;
  const changedFields = fields.filter((field) =>
    canonicalJson(current[field]) !== canonicalJson(candidate[field]));
  return {
    changedFields,
    candidateRevision: candidate.revision,
    priorOfferCount: existingOffers.length,
    existingOffersKeepOriginalTerms: true,
    requiresOfferReview: changedFields.length > 0 &&
      existingOffers.length > 0,
  };
}
