import {HttpsError} from "firebase-functions/v2/https";
import {marketForIdOrAlias} from "../../../platform/locations/marketConfig";
import {isOrganizerPaymentLink} from "../../../platform/payments/paymentLink";
import {
  isTransferPayee, TransferRail, transferRailsForCountry,
} from "../../../platform/payments/paymentsCatalog";
import {paymentsCatalog} from "../../../platform/generated/paymentsCatalog";
import type {OrganizerDocument} from
  "../../../platform/generated/firestoreAdminTypes";

/**
 * The host-attested ways an organizer collects money
 * (contracts/shared/collection_methods.schema.json). The payments catalog
 * says what the organizer's country allows; these say what the organizer
 * turned on; each event picks from them.
 */
export interface OrganizerCollectionMethods {
  paymentLink: {enabled: boolean; url: string | null};
  localTransfer: {enabled: boolean; rail: string | null;
    payee: string | null};
  cash: {enabled: boolean};
}

/** Every method off with no details: new organizers and older documents. */
export function defaultCollectionMethods(): OrganizerCollectionMethods {
  return {
    paymentLink: {enabled: false, url: null},
    localTransfer: {enabled: false, rail: null, payee: null},
    cash: {enabled: false},
  };
}

type Data = Record<string, unknown>;

function isRecord(value: unknown): value is Data {
  return !!value && typeof value === "object" && !Array.isArray(value);
}

function hasExactly(value: unknown, keys: string[]): value is Data {
  return isRecord(value) && Object.keys(value).length === keys.length &&
    keys.every((key) => Object.hasOwn(value, key));
}

const nullableText = (value: unknown, max: number) => value === null ||
  (typeof value === "string" && value.length > 0 && value.length <= max);

/**
 * The stored or requested methods when their shape is right, else null.
 * Only shape: what the catalog and the organizer's country allow is
 * checked on write by {@link validateCollectionMethods}.
 */
export function parseCollectionMethods(value: unknown):
  OrganizerCollectionMethods | null {
  if (!hasExactly(value, ["paymentLink", "localTransfer", "cash"])) {
    return null;
  }
  const {paymentLink, localTransfer, cash} = value;
  if (!hasExactly(paymentLink, ["enabled", "url"]) ||
      typeof paymentLink.enabled !== "boolean" ||
      !nullableText(paymentLink.url, 2048) ||
      !hasExactly(localTransfer, ["enabled", "rail", "payee"]) ||
      typeof localTransfer.enabled !== "boolean" ||
      !nullableText(localTransfer.rail, 40) ||
      !nullableText(localTransfer.payee, 256) ||
      !hasExactly(cash, ["enabled"]) || typeof cash.enabled !== "boolean") {
    return null;
  }
  return {
    paymentLink: {enabled: paymentLink.enabled,
      url: paymentLink.url as string | null},
    localTransfer: {enabled: localTransfer.enabled,
      rail: localTransfer.rail as string | null,
      payee: localTransfer.payee as string | null},
    cash: {enabled: cash.enabled},
  };
}

/** The organizer's country, from its market; null without a known one. */
export function organizerCountry(organizer: OrganizerDocument):
  string | null {
  const market = organizer.locationMarketId;
  return marketForIdOrAlias(typeof market === "string" ? market : null)
    ?.countryIsoCode ?? null;
}

function refuse(message: string): never {
  throw new HttpsError("invalid-argument", message);
}

/**
 * Methods an organizer may save: a payment link that passes the one
 * payment-link rule, a transfer rail the catalog offers in the organizer's
 * country with a payee that fits it, and cash. Rails and their payee
 * labels come from the catalog, never from code.
 */
export function validateCollectionMethods(value: unknown,
  countryIsoCode: string | null): OrganizerCollectionMethods {
  const methods = parseCollectionMethods(value);
  if (methods === null) refuse("Invalid collection methods.");
  const {paymentLink, localTransfer} = methods;
  if (paymentLink.url !== null && !isOrganizerPaymentLink(paymentLink.url)) {
    refuse("Use a canonical public HTTPS payment link.");
  }
  if (paymentLink.enabled && paymentLink.url === null) {
    refuse("Add a payment link before turning it on.");
  }
  if (localTransfer.rail === null) {
    if (localTransfer.enabled) {
      refuse("Choose a transfer method before turning it on.");
    }
    if (localTransfer.payee !== null) {
      refuse("Choose a transfer method before adding where to pay.");
    }
    return methods;
  }
  const rails = countryIsoCode === null ? [] :
    transferRailsForCountry(countryIsoCode);
  if (!(rails as string[]).includes(localTransfer.rail)) {
    refuse("That transfer method is not available in your country.");
  }
  const rail = localTransfer.rail as TransferRail;
  const entry = paymentsCatalog.transferRails[rail];
  const payeeRule = entry.payee as {label: string} | null;
  if (payeeRule === null) {
    if (localTransfer.payee !== null) {
      refuse(`${entry.label} takes no payee.`);
    }
    return methods;
  }
  if (localTransfer.payee !== null &&
      !isTransferPayee(rail, localTransfer.payee)) {
    refuse(`Enter a valid ${payeeRule.label}.`);
  }
  if (localTransfer.enabled && localTransfer.payee === null) {
    refuse(`Add your ${payeeRule.label} before turning it on.`);
  }
  return methods;
}
