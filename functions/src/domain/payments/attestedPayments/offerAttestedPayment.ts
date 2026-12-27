import {offerCollectionMethod} from
  "../../formats/eventSetupPreferences/offerCollectionMethod";
import {transferRailsForCountry} from "../../../platform/payments/paymentsCatalog";
import type {PendingAttestedPaymentInput} from "./attestedPayment";

/**
 * Pure rules for the attested record an event offer's payment evidence
 * writes (#2986): which offers get one, the transfer rail it names and the
 * pending record's input. The offer service passes the offer as plain
 * fields, so payments never imports the offer context.
 */

/** The offer payment snapshot fields an attested record reads. */
export interface OfferPaymentTermsForAttested {
  collectionMode?: unknown;
  collectionMethod?: unknown;
  expectedAmountMinor: number | null;
  currency: string | null;
  eventPaymentRevision: number;
  eventPaymentHash: string;
}

/** The offer fields an attested record reads. */
export interface OfferForAttested {
  offerId: string;
  generation: number;
  organizerId: string;
  eventId: string;
  contactId: string;
  applicationId: string;
  /** For formResponse the applicationId is the submitted response id. */
  sourceKind?: "application" | "formResponse";
  paymentSnapshot: OfferPaymentTermsForAttested;
}

/**
 * The transfer rail an offer's local transfer names: the organizer's
 * default rail (event setup defaults collectionMethods.localTransfer.rail)
 * when the catalog offers it in their country, else the country's only
 * rail when it has exactly one, else null.
 * @param {string|null} countryIsoCode The organizer's country.
 * @param {string|null} defaultsRail The organizer's default rail.
 * @return {string|null} The rail.
 */
export function offerTransferRail(countryIsoCode: string | null,
  defaultsRail: string | null): string | null {
  if (countryIsoCode === null) return null;
  const rails: string[] = transferRailsForCountry(countryIsoCode);
  if (defaultsRail !== null && rails.includes(defaultsRail)) {
    return defaultsRail;
  }
  return rails.length === 1 ? rails[0] : null;
}

/**
 * How the guest paid an offer, when the organizer attests it: a payment
 * link or a local transfer, for a positive amount in a known currency.
 * Null for provider checkout, an offer without a method, a free offer or
 * one without a currency: those write no attested record.
 * @param {OfferPaymentTermsForAttested} snapshot The offer's payment
 *   snapshot.
 * @return {string|null} The attested method.
 */
export function offerAttestedMethod(snapshot: OfferPaymentTermsForAttested):
  "paymentLink" | "localTransfer" | null {
  const method = offerCollectionMethod(snapshot);
  if (method !== "paymentLink" && method !== "localTransfer") return null;
  if (snapshot.currency === null ||
      snapshot.expectedAmountMinor === null ||
      snapshot.expectedAmountMinor <= 0) {
    return null;
  }
  return method;
}

/**
 * The pending attested record's input for an offer's payment evidence:
 * the method from the snapshot's collection method, the evidence as a
 * transfer or payment-link reference, the amount, currency and terms the
 * guest was offered, and the offer's generation, contact and response.
 * Null when the offer writes no record (see offerAttestedMethod).
 * @param {object} params The offer and the evidence.
 * @param {OfferForAttested} params.offer The offer.
 * @param {string} params.evidenceReference The guest's payment reference.
 * @param {string|null} params.countryIsoCode The organizer's country.
 * @param {string|null} params.rail The transfer rail (offerTransferRail);
 *   named only for a local transfer.
 * @param {string} params.recordedByUid The acting host.
 * @return {PendingAttestedPaymentInput|null} The input, or null.
 */
export function pendingOfferAttestedPayment(params: {
  offer: OfferForAttested; evidenceReference: string;
  countryIsoCode: string | null; rail: string | null;
  recordedByUid: string;
}): PendingAttestedPaymentInput | null {
  const {offer, evidenceReference, countryIsoCode, rail,
    recordedByUid} = params;
  const snapshot = offer.paymentSnapshot;
  const method = offerAttestedMethod(snapshot);
  if (method === null) return null;
  return {offerId: offer.offerId, generation: offer.generation,
    organizerId: offer.organizerId, eventId: offer.eventId,
    contactId: offer.contactId,
    responseId: offer.sourceKind === "formResponse" ?
      offer.applicationId : null,
    countryIsoCode, method,
    rail: method === "localTransfer" ? rail : null,
    reference: {kind: method === "localTransfer" ? "transfer" : "paymentLink",
      value: evidenceReference},
    amountMinor: snapshot.expectedAmountMinor as number,
    currency: snapshot.currency as string,
    termsRevision: snapshot.eventPaymentRevision,
    termsHash: snapshot.eventPaymentHash, recordedByUid, note: null};
}
