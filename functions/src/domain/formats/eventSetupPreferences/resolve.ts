import {isOrganizerPaymentLink} from "../../../platform/payments/paymentLink";
import {createHash} from "crypto";
import * as logger from "firebase-functions/logger";
import {currencyFor, currencyMinorUnitExponent} from
  "../../../platform/locations/marketConfig";
import {EVENT_MAX_DURATION_MINUTES} from "../../../platform/businessRules";
import {
  EventPaymentLink, EventPaymentTerms, EventPreferenceError,
  EventPreferenceIntents, LegacyReusablePaymentPage, OrganizerEventDefaults,
  PaymentLink, PreferenceIntent, ResolvedEventPreferences, ResolvedPreference,
} from "./types";

const venueId = /^[A-Za-z0-9][A-Za-z0-9_-]{0,119}$/;
const currencyCode = /^[A-Z]{3}$/;
const admission = new Set([
  "openCapacity", "inviteOnly", "balancedSingles", "fixedCohortCaps",
]);
const bookingModes = new Set(["anyone", "followersFirst", "askFirst"]);
const collection = new Set([
  "manualInstructions", "reusablePage", "personalRequest", "catchCheckout",
]);

/** Hashes only recognized defaults; no private credentials enter a snapshot. */
export function organizerEventDefaultsHash(
  defaults: OrganizerEventDefaults
): string {
  validateOrganizerDefaults(defaults);
  return digest({
    revision: defaults.revision,
    timezone: defaults.timezone ?? null,
    admissionPreset: defaults.eventPolicy?.admissionPreset ?? null,
    eventSetup: {
      usualDurationMinutes:
        defaults.eventSetup?.usualDurationMinutes ?? null,
      preferredVenueId: defaults.eventSetup?.preferredVenueId ?? null,
      offerValidityMinutes:
        defaults.eventSetup?.offerValidityMinutes ?? null,
      collectionPreference:
        defaults.eventSetup?.collectionPreference ?? null,
      currency: defaults.eventSetup?.currency ?? null,
      offerMessageTemplate:
        defaults.eventSetup?.offerMessageTemplate ?? null,
      paymentInstructions:
        defaults.eventSetup?.paymentInstructions ?? null,
      // The organizer's payment link replaced the reusable page. It is
      // hashed in the page's old slot and shape, so an organizer whose
      // stored page folded into the link, or who has no link on, keeps
      // the hash the reusable page gave it.
      reusablePaymentPage: legacyPageOf(organizerPaymentLink(defaults)),
      // Added later: an unset key is left out, so existing hashes hold.
      bookingMode: defaults.eventSetup?.bookingMode,
      startingPriceMinor: defaults.eventSetup?.startingPriceMinor,
      places: defaults.eventSetup?.places,
      waitlistEnabled: defaults.eventSetup?.waitlistEnabled,
      refundPolicy: defaults.eventSetup?.refundPolicy,
      askedAtBooking: defaults.eventSetup?.askedAtBooking,
      autoMessages: defaults.eventSetup?.autoMessages,
    },
  });
}

/** The event fields its own currency is read from. */
export interface EventCurrencyFields {
  currency?: string | null;
  eventMarketId?: string | null;
  discoveryMarketId?: string | null;
}

/** Structured warning sink; tests pass their own. */
export type PaymentCurrencyWarning = (message: string,
  fields: Record<string, string | null>) => void;

const warnWithLogger: PaymentCurrencyWarning = (message, fields) =>
  logger.warn(message, fields);

/**
 * The event's own settled currency: its stored currency, else its market's
 * (its own market, then its discovery market), else the home currency.
 */
export function eventOwnCurrency(event: EventCurrencyFields): string {
  return currencyFor({currency: event.currency,
    marketId: event.eventMarketId ?? event.discoveryMarketId});
}

/**
 * The currency an event's payment terms or a new offer use. Organizer
 * defaults name a currency the organizer typed, so it can differ from the
 * event's. A guest pays in the event's currency: a code with the same
 * decimal places keeps the amount's meaning and becomes the event's, with a
 * warning. Other decimal places would change what a paid amount means, so
 * it is refused. No currency stays none; a zero amount means the same in
 * any currency.
 * @param {object} params The event id, its settled currency, the terms'
 *   currency and amount.
 * @return {string | null} The currency to use.
 */
export function eventPaymentCurrency(params: {
  eventId: string;
  eventCurrency: string;
  termsCurrency: string | null;
  expectedAmountMinor: number | null;
  minorUnitExponent?: (code: string) => number | null;
  warn?: PaymentCurrencyWarning;
}): string | null {
  const {eventCurrency, termsCurrency} = params;
  if (termsCurrency === null || termsCurrency === eventCurrency) {
    return termsCurrency;
  }
  const exponent = params.minorUnitExponent ?? currencyMinorUnitExponent;
  if (params.expectedAmountMinor !== null && params.expectedAmountMinor > 0 &&
      exponent(termsCurrency) !== exponent(eventCurrency)) {
    throw new EventPreferenceError("incomplete",
      "Set this event's price in the currency of its city.");
  }
  (params.warn ?? warnWithLogger)(
    "Event payment terms use the event's currency, not the defaults'", {
      eventId: params.eventId, termsCurrency, eventCurrency});
  return eventCurrency;
}

/**
 * Pure three-state resolution; a cleared field never re-inherits. With the
 * event, the currency is the event's own ({@link eventPaymentCurrency}).
 */
export function resolveEventPreferences(input: {
  defaults: OrganizerEventDefaults;
  intents: EventPreferenceIntents;
  reviewedDefaultsHash: string;
  event?: EventCurrencyFields & {eventId: string};
  warn?: PaymentCurrencyWarning;
}): ResolvedEventPreferences {
  const {defaults, intents} = input;
  const defaultsHash = organizerEventDefaultsHash(defaults);
  if (input.reviewedDefaultsHash !== defaultsHash) {
    throw new EventPreferenceError("stale",
      "Organizer defaults changed. Review them before saving.");
  }
  const setup = defaults.eventSetup ?? {};
  if ((intents.expectedAmountMinor as {mode: string})?.mode === "inherit") {
    invalid("Expected amount must be chosen for this event.");
  }
  const resolved: ResolvedEventPreferences = {
    defaultsRevision: defaults.revision,
    defaultsHash,
    usualDurationMinutes: resolve(intents.usualDurationMinutes,
      setup.usualDurationMinutes),
    preferredVenueId: resolve(intents.preferredVenueId,
      setup.preferredVenueId),
    offerValidityMinutes: resolve(intents.offerValidityMinutes,
      setup.offerValidityMinutes),
    admissionPreset: resolve(intents.admissionPreset,
      defaults.eventPolicy?.admissionPreset),
    collectionPreference: resolve(intents.collectionPreference,
      setup.collectionPreference),
    currency: resolve(intents.currency, setup.currency),
    offerMessageTemplate: resolve(intents.offerMessageTemplate,
      setup.offerMessageTemplate),
    paymentInstructions: resolve(intents.paymentInstructions,
      setup.paymentInstructions),
    reusablePaymentPage: legacyPagePreference(resolve(
      paymentLinkIntent(intents), organizerPaymentLink(defaults) ??
        undefined)),
    expectedAmountMinor: resolve(intents.expectedAmountMinor, undefined),
  };
  // Optional intents appear once chosen here or set as an organizer default,
  // so events of organizers who never used them keep the original shape.
  if (intents.bookingMode !== undefined || setup.bookingMode !== undefined) {
    resolved.bookingMode = resolve(intents.bookingMode ?? {mode: "inherit"},
      setup.bookingMode);
  }
  if (intents.waitlistEnabled !== undefined ||
      setup.waitlistEnabled !== undefined) {
    resolved.waitlistEnabled = resolve(intents.waitlistEnabled ??
      {mode: "inherit"}, setup.waitlistEnabled);
  }
  validateResolved(resolved);
  if (input.event) {
    resolved.currency = {...resolved.currency,
      value: eventPaymentCurrency({eventId: input.event.eventId,
        eventCurrency: eventOwnCurrency(input.event),
        termsCurrency: resolved.currency.value,
        expectedAmountMinor: resolved.expectedAmountMinor.value,
        warn: input.warn})};
  }
  return resolved;
}

/** Immutable event-local draft; it cannot activate payment capabilities. */
export function eventPaymentTermsFromPreferences(
  preferences: ResolvedEventPreferences,
  revision: number
): EventPaymentTerms {
  requireInteger(revision, 1, 1_000_000_000, "Event payment revision");
  validateResolved(preferences);
  return {
    revision,
    preferredCollection: preferences.collectionPreference.value,
    paymentLink: paymentLinkOf(preferences.reusablePaymentPage.value),
    paymentInstructions: preferences.paymentInstructions.value,
    expectedAmountMinor: preferences.expectedAmountMinor.value,
    currency: preferences.currency.value,
    offerValidityMinutes: preferences.offerValidityMinutes.value,
    offerMessageTemplate: preferences.offerMessageTemplate.value,
    sourceDefaultsRevision: preferences.defaultsRevision,
    sourceDefaultsHash: preferences.defaultsHash,
    fieldSources: {
      preferredCollection: preferences.collectionPreference.source,
      paymentLink: preferences.reusablePaymentPage.source,
      paymentInstructions: preferences.paymentInstructions.source,
      expectedAmountMinor: preferences.expectedAmountMinor.source,
      currency: preferences.currency.source,
      offerValidityMinutes: preferences.offerValidityMinutes.source,
      offerMessageTemplate: preferences.offerMessageTemplate.source,
    },
  };
}

/**
 * Hashes terms in the shape they had before the payment link replaced the
 * reusable page: paymentLink goes back into the reusablePaymentPage slot
 * (on as the attested page, off as null). Offers keep the hash of the
 * terms they were issued against, so an unchanged event keeps matching
 * them across the switch.
 */
export function eventPaymentTermsHash(terms: EventPaymentTerms): string {
  validateEventPaymentTerms(terms);
  const {paymentLink, fieldSources, ...rest} = terms;
  const {paymentLink: linkSource, ...sources} = fieldSources;
  return digest({...rest,
    reusablePaymentPage: legacyPageOf(paymentLink.enabled ?
      {enabled: true, url: paymentLink.url as string} : null),
    fieldSources: {...sources, reusablePaymentPage: linkSource}});
}

/**
 * Stored terms in the current shape. Terms saved before the payment link
 * replaced the reusable page carry reusablePaymentPage (the attested page
 * or null) and fieldSources.reusablePaymentPage; they read as paymentLink
 * on with the page's url, or off, under the same source. Anything else is
 * returned unchanged for the validators to judge.
 */
export function storedEventPaymentTerms(raw: unknown): unknown {
  if (!isRecord(raw) || Object.hasOwn(raw, "paymentLink") ||
      !Object.hasOwn(raw, "reusablePaymentPage") ||
      !isRecord(raw.fieldSources) ||
      Object.hasOwn(raw.fieldSources, "paymentLink") ||
      !Object.hasOwn(raw.fieldSources, "reusablePaymentPage")) {
    return raw;
  }
  const {reusablePaymentPage: page, fieldSources, ...rest} = raw;
  const {reusablePaymentPage: source, ...sources} = fieldSources;
  let paymentLink: PaymentLink;
  if (page === null) {
    paymentLink = {enabled: false, url: null};
  } else if (isRecord(page) && Object.keys(page).length === 2 &&
      page.reusableForEvents === true && typeof page.url === "string") {
    paymentLink = {enabled: true, url: page.url};
  } else {
    return raw;
  }
  return {...rest, paymentLink,
    fieldSources: {...sources, paymentLink: source}};
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return !!value && typeof value === "object" && !Array.isArray(value);
}

export function validateEventPaymentTerms(terms: EventPaymentTerms): void {
  requireInteger(terms.revision, 1, 1_000_000_000,
    "Event payment revision");
  requireInteger(terms.sourceDefaultsRevision, 0, 1_000_000_000,
    "Source defaults revision");
  validateValues({
    usualDurationMinutes: null,
    preferredVenueId: null,
    offerValidityMinutes: terms.offerValidityMinutes,
    admissionPreset: null,
    collectionPreference: terms.preferredCollection,
    currency: terms.currency,
    offerMessageTemplate: terms.offerMessageTemplate,
    paymentInstructions: terms.paymentInstructions,
    paymentLink: null,
    expectedAmountMinor: terms.expectedAmountMinor,
  });
  const link = terms.paymentLink;
  if (!link || typeof link !== "object" || Array.isArray(link) ||
      Object.keys(link).length !== 2 || typeof link.enabled !== "boolean" ||
      link.enabled !== (link.url !== null)) {
    invalid("An event payment link is on with a url, or off without one.");
  }
  if (link.url !== null) validatePaymentLink(link);
}

/**
 * The event's payment link intent. A command carries paymentLink or the
 * deprecated reusablePaymentPage that older Host builds send, exactly one.
 */
function paymentLinkIntent(intents: EventPreferenceIntents):
  PreferenceIntent<EventPaymentLink> {
  const {paymentLink, reusablePaymentPage: legacy} = intents;
  if (paymentLink !== undefined && legacy !== undefined) {
    invalid("Send the payment link once.");
  }
  if (paymentLink !== undefined) {
    if (paymentLink?.mode === "set" && (!paymentLink.value ||
        typeof paymentLink.value !== "object" ||
        Object.keys(paymentLink.value).length !== 2 ||
        paymentLink.value.enabled !== true ||
        typeof paymentLink.value.url !== "string")) {
      invalid("An event payment link is set on, with a url.");
    }
    return paymentLink;
  }
  if (legacy === undefined) invalid("Choose the event's payment link.");
  // Deprecated: older Host builds send the attested page; it maps onto an
  // event payment link. Remove after the Host build that writes
  // collectionMethods ships.
  if (legacy?.mode !== "set") return legacy;
  if (!legacy.value || legacy.value.reusableForEvents !== true ||
      typeof legacy.value.url !== "string") {
    invalid("Payment page must be explicitly reusable for events.");
  }
  return {mode: "set", value: {enabled: true, url: legacy.value.url}};
}

/** The organizer's payment link when it is on, else null. */
function organizerPaymentLink(defaults: OrganizerEventDefaults):
  EventPaymentLink | null {
  const link = defaults.eventSetup?.collectionMethods?.paymentLink;
  return link?.enabled === true && typeof link.url === "string" ?
    {enabled: true, url: link.url} : null;
}

/** The attested page shape the payment link had before it. */
function legacyPageOf(link: EventPaymentLink | null):
  LegacyReusablePaymentPage | null {
  return link === null ? null : {url: link.url, reusableForEvents: true};
}

/** Deprecated mirror older Host builds read; see ResolvedEventPreferences. */
function legacyPagePreference(link: ResolvedPreference<EventPaymentLink>):
  ResolvedPreference<LegacyReusablePaymentPage> {
  return {source: link.source, value: legacyPageOf(link.value)};
}

/** The event's payment link from the resolved mirror: on, or off. */
function paymentLinkOf(page: LegacyReusablePaymentPage | null): PaymentLink {
  return page === null ? {enabled: false, url: null} :
    {enabled: true, url: page.url};
}

function resolve<T>(intent: PreferenceIntent<T>, inherited: T | undefined):
  ResolvedPreference<T> {
  if (!intent || typeof intent !== "object") invalid("Missing intent.");
  switch (intent.mode) {
  case "inherit":
    return {value: inherited ?? null, source: "organizer"};
  case "set":
    if (intent.value === undefined || intent.value === null) {
      invalid("Set requires a value.");
    }
    return {value: intent.value, source: "event"};
  case "clear":
    return {value: null, source: "cleared"};
  default:
    return invalid("Unknown intent.");
  }
}

function validateOrganizerDefaults(defaults: OrganizerEventDefaults): void {
  requireInteger(defaults.revision, 0, 1_000_000_000,
    "Organizer defaults revision");
  if (defaults.timezone !== undefined) {
    try {
      new Intl.DateTimeFormat("en", {timeZone: defaults.timezone});
    } catch {
      invalid("Invalid organizer timezone.");
    }
  }
  const setup = defaults.eventSetup;
  validateBookingMode(setup?.bookingMode ?? null);
  validateBoardDefaults(setup);
  validateValues({
    usualDurationMinutes: setup?.usualDurationMinutes ?? null,
    preferredVenueId: setup?.preferredVenueId ?? null,
    offerValidityMinutes: setup?.offerValidityMinutes ?? null,
    admissionPreset: defaults.eventPolicy?.admissionPreset ?? null,
    collectionPreference: setup?.collectionPreference ?? null,
    currency: setup?.currency ?? null,
    offerMessageTemplate: setup?.offerMessageTemplate ?? null,
    paymentInstructions: setup?.paymentInstructions ?? null,
    paymentLink: organizerPaymentLink(defaults),
    expectedAmountMinor: null,
  });
}

function validateResolved(value: ResolvedEventPreferences): void {
  validateBookingMode(value.bookingMode?.value ?? null);
  const waitlist = value.waitlistEnabled?.value ?? null;
  if (waitlist !== null && typeof waitlist !== "boolean") {
    invalid("Invalid waitlist choice.");
  }
  validateValues({
    usualDurationMinutes: value.usualDurationMinutes.value,
    preferredVenueId: value.preferredVenueId.value,
    offerValidityMinutes: value.offerValidityMinutes.value,
    admissionPreset: value.admissionPreset.value,
    collectionPreference: value.collectionPreference.value,
    currency: value.currency.value,
    offerMessageTemplate: value.offerMessageTemplate.value,
    paymentInstructions: value.paymentInstructions.value,
    paymentLink: value.reusablePaymentPage.value === null ? null :
      validatedLegacyPage(value.reusablePaymentPage.value),
    expectedAmountMinor: value.expectedAmountMinor.value,
  });
}

function validatedLegacyPage(page: LegacyReusablePaymentPage): PaymentLink {
  if (!page || typeof page !== "object" || Object.keys(page).length !== 2 ||
      page.reusableForEvents !== true) {
    invalid("Invalid event payment link.");
  }
  return paymentLinkOf(page);
}

function validateValues(value: {
  usualDurationMinutes: number | null;
  preferredVenueId: string | null;
  offerValidityMinutes: number | null;
  admissionPreset: string | null;
  collectionPreference: string | null;
  currency: string | null;
  offerMessageTemplate: string | null;
  paymentInstructions: string | null;
  paymentLink: PaymentLink | null;
  expectedAmountMinor: number | null;
}): void {
  if (value.usualDurationMinutes !== null) {
    requireInteger(value.usualDurationMinutes, 15,
      EVENT_MAX_DURATION_MINUTES,
      "Usual duration");
  }
  if (value.preferredVenueId !== null &&
      !venueId.test(value.preferredVenueId)) invalid("Invalid venue ID.");
  if (value.offerValidityMinutes !== null) {
    requireInteger(value.offerValidityMinutes, 5, 10080,
      "Offer validity");
  }
  if (value.admissionPreset !== null &&
      !admission.has(value.admissionPreset)) {
    invalid("Invalid admission preset.");
  }
  if (value.collectionPreference !== null &&
      !collection.has(value.collectionPreference)) {
    invalid("Invalid collection preference.");
  }
  if (value.currency !== null &&
      !currencyCode.test(value.currency)) invalid("Invalid currency.");
  if (value.expectedAmountMinor !== null) {
    requireInteger(value.expectedAmountMinor, 0, 100_000_000,
      "Expected amount");
    if (value.currency === null) invalid("An amount requires currency.");
  }
  if (value.offerMessageTemplate !== null) {
    boundedText(value.offerMessageTemplate, 1, 1000, "Offer message");
  }
  if (value.paymentInstructions !== null) {
    boundedText(value.paymentInstructions, 1, 1000,
      "Payment instructions");
  }
  if (value.paymentLink !== null) validatePaymentLink(value.paymentLink);
}

const refundPolicies = new Set(["flexible", "standard", "strict"]);

/** The defaults the event boards added; each is optional. */
function validateBoardDefaults(setup: OrganizerEventDefaults["eventSetup"]):
  void {
  if (setup?.startingPriceMinor !== undefined) {
    requireInteger(setup.startingPriceMinor, 0, 100_000_000,
      "Starting price");
  }
  if (setup?.places !== undefined) {
    requireInteger(setup.places, 1, 1000, "Places");
  }
  if (setup?.waitlistEnabled !== undefined &&
      typeof setup.waitlistEnabled !== "boolean") invalid("Invalid waitlist.");
  if (setup?.refundPolicy !== undefined &&
      !refundPolicies.has(setup.refundPolicy)) invalid("Invalid refunds.");
  const questions = setup?.askedAtBooking;
  if (questions !== undefined && (!Array.isArray(questions) ||
      questions.length > 20 || new Set(questions).size !== questions.length ||
      questions.some((id) => typeof id !== "string" || !venueId.test(id)))) {
    invalid("Invalid booking questions.");
  }
  const messages = setup?.autoMessages;
  if (messages !== undefined && (typeof messages !== "object" ||
      messages === null || Object.keys(messages).length !== 2 ||
      typeof messages.thankYou !== "boolean" ||
      typeof messages.arrival !== "boolean")) {
    invalid("Invalid automatic messages.");
  }
}

function validateBookingMode(value: string | null): void {
  if (value !== null && !bookingModes.has(value)) {
    invalid("Invalid booking mode.");
  }
}

function validatePaymentLink(link: PaymentLink): void {
  if (typeof link.url !== "string" || !isOrganizerPaymentLink(link.url)) {
    invalid("Use a canonical public HTTPS payment link.");
  }
}

function boundedText(value: string, min: number, max: number,
  label: string): void {
  if (typeof value !== "string" || value.trim().length < min ||
      value.length > max) invalid(`Invalid ${label}.`);
}

function requireInteger(value: number, min: number, max: number,
  label: string): void {
  if (!Number.isSafeInteger(value) || value < min || value > max) {
    invalid(`Invalid ${label}.`);
  }
}

function digest(value: unknown): string {
  return createHash("sha256").update(canonicalJson(value)).digest("hex");
}

export function canonicalJson(value: unknown): string {
  if (Array.isArray(value)) {
    return `[${value.map(canonicalJson).join(",")}]`;
  }
  if (value && typeof value === "object") {
    const object = value as Record<string, unknown>;
    return `{${Object.keys(object).sort()
      .filter((key) => object[key] !== undefined)
      .map((key) => `${JSON.stringify(key)}:${canonicalJson(object[key])}`)
      .join(",")}}`;
  }
  return JSON.stringify(value);
}

function invalid(message: string): never {
  throw new EventPreferenceError("invalid", message);
}
