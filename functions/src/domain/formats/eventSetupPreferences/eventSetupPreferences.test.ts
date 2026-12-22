import assert from "node:assert/strict";
import test from "node:test";
import {createHash} from "node:crypto";
import {
  canonicalJson, eventOwnCurrency, eventPaymentTermsFromPreferences,
  eventPaymentTermsHash, organizerEventDefaultsHash,
  resolveEventPreferences, storedEventPaymentTerms,
} from "./resolve";
import {
  previewEventPaymentChange, snapshotOfferPaymentTerms,
} from "./payment";
import {
  EventPaymentTerms, EventPreferenceError, EventPreferenceIntents,
  OrganizerEventDefaults,
} from "./types";

const link = {
  enabled: true,
  url: "https://payments.example.com/events/club",
};
const defaults: OrganizerEventDefaults = {
  revision: 7,
  timezone: "Asia/Kolkata",
  eventPolicy: {admissionPreset: "inviteOnly"},
  eventSetup: {
    usualDurationMinutes: 120,
    preferredVenueId: "venue_1",
    offerValidityMinutes: 180,
    collectionPreference: "reusablePage",
    currency: "INR",
    offerMessageTemplate: "Your event offer is ready.",
    paymentInstructions: "Use the payment page and save the reference.",
    collectionMethods: {paymentLink: link},
  },
};

function intents(): EventPreferenceIntents {
  return {
    usualDurationMinutes: {mode: "inherit"},
    preferredVenueId: {mode: "inherit"},
    offerValidityMinutes: {mode: "inherit"},
    admissionPreset: {mode: "inherit"},
    collectionPreference: {mode: "inherit"},
    currency: {mode: "inherit"},
    offerMessageTemplate: {mode: "inherit"},
    paymentInstructions: {mode: "inherit"},
    paymentLink: {mode: "inherit"},
    expectedAmountMinor: {mode: "clear"},
  };
}

function resolved(input: EventPreferenceIntents = intents(),
  source: OrganizerEventDefaults = defaults) {
  return resolveEventPreferences({defaults: source, intents: input,
    reviewedDefaultsHash: organizerEventDefaultsHash(source)});
}

function payment(input: EventPreferenceIntents = intents(),
  revision = 1): EventPaymentTerms {
  return eventPaymentTermsFromPreferences(resolved(input), revision);
}

function isError(error: unknown, code: EventPreferenceError["code"]):
  boolean {
  return error instanceof EventPreferenceError && error.code === code;
}

test("inherit, set and clear retain field provenance and revision", () => {
  const input = intents();
  input.usualDurationMinutes = {mode: "set", value: 90};
  input.preferredVenueId = {mode: "clear"};
  input.expectedAmountMinor = {mode: "set", value: 25000};
  const result = resolved(input);
  assert.deepEqual(result.usualDurationMinutes,
    {value: 90, source: "event"});
  assert.deepEqual(result.preferredVenueId,
    {value: null, source: "cleared"});
  assert.deepEqual(result.offerValidityMinutes,
    {value: 180, source: "organizer"});
  assert.deepEqual(result.admissionPreset,
    {value: "inviteOnly", source: "organizer"});
  assert.deepEqual(result.expectedAmountMinor,
    {value: 25000, source: "event"});
  assert.equal(result.defaultsRevision, 7);
  assert.equal(result.currency.value, "INR");
  assert.equal(Object.hasOwn(result, "endTime"), false);
  assert.equal(Object.hasOwn(result, "selectedVenue"), false);
});

test("one offer field follows the full inherit/set/clear truth table", () => {
  const inherited = resolved();
  assert.deepEqual(inherited.offerValidityMinutes,
    {value: 180, source: "organizer"});
  const set = intents();
  set.offerValidityMinutes = {mode: "set", value: 45};
  assert.deepEqual(resolved(set).offerValidityMinutes,
    {value: 45, source: "event"});
  const cleared = intents();
  cleared.offerValidityMinutes = {mode: "clear"};
  assert.deepEqual(resolved(cleared).offerValidityMinutes,
    {value: null, source: "cleared"});
  assert.throws(() => snapshotOfferPaymentTerms({terms: payment(cleared),
    nowMillis: 1_000_000, eventStartsAtMillis: 9_000_000}),
  (error) => isError(error, "incomplete"));
});

test("defaults change requires review and preserves old snapshot", () => {
  const old = payment();
  const prior = JSON.stringify(old);
  const changed: OrganizerEventDefaults = {...defaults, revision: 8,
    eventSetup: {...defaults.eventSetup, offerValidityMinutes: 60}};
  assert.throws(() => resolveEventPreferences({defaults: changed,
    intents: intents(), reviewedDefaultsHash:
      organizerEventDefaultsHash(defaults)}),
  (error) => isError(error, "stale"));
  assert.equal(JSON.stringify(old), prior);
  assert.equal(old.offerValidityMinutes, 180);
  assert.equal(resolved(intents(), changed).offerValidityMinutes.value, 60);
});

test("a payment link must be public HTTPS, amount requires currency", () => {
  const badLink: OrganizerEventDefaults = {...defaults,
    eventSetup: {...defaults.eventSetup, collectionMethods:
      {paymentLink: {enabled: true, url: "http://127.0.0.1/invoice"}}}};
  assert.throws(() => organizerEventDefaultsHash(badLink),
    (error) => isError(error, "invalid"));
  const ownLink = intents();
  ownLink.paymentLink = {mode: "set",
    value: {enabled: true, url: "http://127.0.0.1/invoice"}};
  assert.throws(() => resolved(ownLink),
    (error) => isError(error, "invalid"));
  const input = intents();
  input.currency = {mode: "clear"};
  input.expectedAmountMinor = {mode: "set", value: 25000};
  assert.throws(() => resolved(input),
    (error) => isError(error, "invalid"));
});

test("offer terms cap expiry and freeze a per-offer revision/hash", () => {
  const input = intents();
  input.expectedAmountMinor = {mode: "set", value: 25000};
  const terms = payment(input);
  const snapshot = snapshotOfferPaymentTerms({terms, nowMillis: 1_000_000,
    eventStartsAtMillis: 1_600_000});
  assert.equal(snapshot.expiresAtMillis, 1_600_000);
  assert.equal(snapshot.eventPaymentRevision, 1);
  assert.equal(snapshot.expectedAmountMinor, 25000);
  assert.equal(snapshot.paymentLinkUrl, link.url);
  assert.match(snapshot.eventPaymentHash, /^[a-f0-9]{64}$/);
  assert.equal(Object.hasOwn(snapshot, "paid"), false);
});

test("a preference never activates one-off request or Catch checkout", () => {
  for (const method of ["personalRequest", "catchCheckout"] as const) {
    const input = intents();
    input.collectionPreference = {mode: "set", value: method};
    const terms = payment(input);
    assert.throws(() => snapshotOfferPaymentTerms({terms,
      nowMillis: 1_000_000, eventStartsAtMillis: 9_000_000}),
    (error) => isError(error, "incomplete"));
  }
});

test("change preview preserves historical offered terms", () => {
  const current = payment();
  const priorOffer = snapshotOfferPaymentTerms({terms: current,
    nowMillis: 1_000_000, eventStartsAtMillis: 9_000_000});
  const frozen = JSON.stringify(priorOffer);
  const nextIntent = intents();
  nextIntent.paymentInstructions = {mode: "set",
    value: "New instructions for future offers."};
  const candidate = payment(nextIntent, 2);
  const preview = previewEventPaymentChange({current, candidate,
    expectedRevision: 1, existingOffers: [priorOffer]});
  assert.deepEqual(preview.changedFields, ["paymentInstructions"]);
  assert.equal(preview.requiresOfferReview, true);
  assert.equal(preview.existingOffersKeepOriginalTerms, true);
  assert.equal(JSON.stringify(priorOffer), frozen);
  assert.notEqual(snapshotOfferPaymentTerms({terms: candidate,
    nowMillis: 1_000_000, eventStartsAtMillis: 9_000_000})
    .eventPaymentHash, priorOffer.eventPaymentHash);
  assert.throws(() => previewEventPaymentChange({current, candidate,
    expectedRevision: 0, existingOffers: [priorOffer]}),
  (error) => isError(error, "stale"));
  const reordered = {
    ...current,
    paymentLink: {url: link.url, enabled: true},
  };
  assert.equal(eventPaymentTermsHash(reordered),
    eventPaymentTermsHash(current));
});


test("resolved payment snapshots do not retain mutable defaults references",
  () => {
    const source: OrganizerEventDefaults = {...defaults,
      eventSetup: {...defaults.eventSetup,
        collectionMethods: {paymentLink: {...link}}}};
    const preferences = resolved(intents(), source);
    const terms = eventPaymentTermsFromPreferences(preferences, 1);
    source.eventSetup!.collectionMethods!.paymentLink.url =
      "https://payments.example.com/changed-default";
    assert.equal(preferences.reusablePaymentPage.value?.url, link.url);
    preferences.reusablePaymentPage.value!.url =
      "https://payments.example.com/changed-editor";
    assert.equal(terms.paymentLink.url, link.url);
    const input = intents();
    input.expectedAmountMinor = {mode: "inherit"} as never;
    assert.throws(() => resolved(input),
      (error) => isError(error, "invalid"));
  });

test("integrated checkout freezes terms without activating a provider", () => {
  const input = intents();
  input.collectionPreference = {mode: "set", value: "catchCheckout"};
  input.expectedAmountMinor = {mode: "set", value: 25000};
  const terms = payment(input);
  const snapshot = snapshotOfferPaymentTerms({terms, nowMillis: 1_000_000,
    eventStartsAtMillis: 9_000_000, allowCatchCheckout: true});
  assert.equal(snapshot.expectedAmountMinor, 25000);
  assert.equal(snapshot.paymentLinkUrl, null);
  assert.equal(Object.hasOwn(snapshot, "provider"), false);
  assert.throws(() => snapshotOfferPaymentTerms({
    terms: {...terms, currency: "EUR"},
    nowMillis: 1_000_000, eventStartsAtMillis: 9_000_000,
    allowCatchCheckout: true}), (error) => isError(error, "incomplete"));
});

test("booking mode is optional, inherits and leaves old hashes alone", () => {
  const without = resolved();
  assert.equal("bookingMode" in without, false);
  const withDefault = {...defaults, eventSetup: {...defaults.eventSetup,
    bookingMode: "askFirst" as const}};
  assert.notEqual(organizerEventDefaultsHash(withDefault),
    organizerEventDefaultsHash(defaults));
  assert.deepEqual(resolved(intents(), withDefault).bookingMode,
    {value: "askFirst", source: "organizer"});
  const inherited = resolved({...intents(), bookingMode: {mode: "inherit"}},
    withDefault);
  assert.deepEqual(inherited.bookingMode,
    {value: "askFirst", source: "organizer"});
  const set = resolved({...intents(), bookingMode: {mode: "set",
    value: "anyone"}}, withDefault);
  assert.deepEqual(set.bookingMode, {value: "anyone", source: "event"});
  assert.throws(() => resolved({...intents(), bookingMode: {mode: "set",
    value: "everyone" as never}}), EventPreferenceError);
});

test("the waitlist choice is optional and inherits the default", () => {
  assert.equal("waitlistEnabled" in resolved(), false);
  const withDefault = {...defaults, eventSetup: {...defaults.eventSetup,
    waitlistEnabled: false}};
  assert.deepEqual(resolved(intents(), withDefault).waitlistEnabled,
    {value: false, source: "organizer"});
  assert.deepEqual(resolved({...intents(), waitlistEnabled: {mode: "set",
    value: true}}, withDefault).waitlistEnabled,
  {value: true, source: "event"});
});

test("the event takes the organizer's payment link only while it is on",
  () => {
    const inherited = payment();
    assert.deepEqual(inherited.paymentLink, link);
    assert.equal(inherited.fieldSources.paymentLink, "organizer");
    const off: OrganizerEventDefaults = {...defaults, eventSetup:
      {...defaults.eventSetup, collectionMethods: {paymentLink:
        {enabled: false, url: link.url}}}};
    const offTerms = eventPaymentTermsFromPreferences(
      resolved(intents(), off), 1);
    assert.deepEqual(offTerms.paymentLink, {enabled: false, url: null});
    assert.throws(() => snapshotOfferPaymentTerms({terms: offTerms,
      nowMillis: 1_000_000, eventStartsAtMillis: 9_000_000}),
    (error) => isError(error, "incomplete"));
    const own = intents();
    const url = "https://payments.example.com/events/riverside";
    own.paymentLink = {mode: "set", value: {enabled: true, url}};
    assert.deepEqual(payment(own).paymentLink, {enabled: true, url});
    assert.equal(payment(own).fieldSources.paymentLink, "event");
    const cleared = intents();
    cleared.paymentLink = {mode: "clear"};
    assert.deepEqual(payment(cleared).paymentLink,
      {enabled: false, url: null});
    assert.equal(payment(cleared).fieldSources.paymentLink, "cleared");
  });

test("an older Host build's reusable page intent maps onto the link", () => {
  const url = "https://payments.example.com/events/lakeside";
  const legacy = {...intents(), paymentLink: undefined,
    reusablePaymentPage: {mode: "set" as const,
      value: {url, reusableForEvents: true as const}}};
  const preferences = resolved(legacy);
  // Older builds read the resolved entry back in the shape they sent.
  assert.deepEqual(preferences.reusablePaymentPage,
    {value: {url, reusableForEvents: true}, source: "event"});
  assert.deepEqual(eventPaymentTermsFromPreferences(preferences, 1)
    .paymentLink, {enabled: true, url});
  assert.deepEqual(resolved({...legacy,
    reusablePaymentPage: {mode: "inherit"}}).reusablePaymentPage,
  {value: {url: link.url, reusableForEvents: true}, source: "organizer"});
  assert.throws(() => resolved({...legacy, reusablePaymentPage: {
    mode: "set", value: {url, reusableForEvents: false as true}}}),
  (error) => isError(error, "invalid"));
  assert.throws(() => resolved({...legacy, paymentLink: {mode: "clear"}}),
    (error) => isError(error, "invalid"));
  assert.throws(() => resolved({...legacy, reusablePaymentPage: undefined}),
    (error) => isError(error, "invalid"));
});

/** The hash the code before the payment link computed: a plain digest. */
const oldDigest = (value: unknown) =>
  createHash("sha256").update(canonicalJson(value)).digest("hex");

test("an organizer's link hashes as the reusable page it replaced", () => {
  const without = {...defaults, eventSetup: {...defaults.eventSetup,
    collectionMethods: undefined}};
  const off = {...defaults, eventSetup: {...defaults.eventSetup,
    collectionMethods: {paymentLink: {enabled: false, url: link.url}}}};
  assert.equal(organizerEventDefaultsHash(off),
    organizerEventDefaultsHash(without));
  // The input the earlier hash took, with the page stored as the default.
  const setup = defaults.eventSetup!;
  const before = (page: unknown) => oldDigest({revision: 7,
    timezone: "Asia/Kolkata", admissionPreset: "inviteOnly", eventSetup: {
      usualDurationMinutes: setup.usualDurationMinutes,
      preferredVenueId: setup.preferredVenueId,
      offerValidityMinutes: setup.offerValidityMinutes,
      collectionPreference: setup.collectionPreference,
      currency: setup.currency,
      offerMessageTemplate: setup.offerMessageTemplate,
      paymentInstructions: setup.paymentInstructions,
      reusablePaymentPage: page}});
  assert.equal(organizerEventDefaultsHash(defaults),
    before({url: link.url, reusableForEvents: true}));
  assert.equal(organizerEventDefaultsHash(off), before(null));
});

test("terms saved before the payment link read, and keep their hash", () => {
  for (const current of [payment(), (() => {
    const cleared = intents();
    cleared.paymentLink = {mode: "clear"};
    return payment(cleared);
  })()]) {
    // The same terms as the code before the payment link stored them.
    const {paymentLink, fieldSources, ...rest} = current;
    const {paymentLink: source, ...sources} = fieldSources;
    const stored = {...rest, reusablePaymentPage: paymentLink.enabled ?
      {url: paymentLink.url, reusableForEvents: true} : null,
    fieldSources: {...sources, reusablePaymentPage: source}};
    const read = storedEventPaymentTerms(stored) as EventPaymentTerms;
    assert.deepEqual(read, current);
    // Offers issued against the stored terms still match them.
    assert.equal(eventPaymentTermsHash(read), oldDigest(stored));
  }
  const current = payment();
  assert.equal(storedEventPaymentTerms(current), current);
  const odd = {...current, reusablePaymentPage: {url: link.url}};
  assert.equal(storedEventPaymentTerms(odd), odd);
});

/** Resolves for an event, capturing the currency warnings. */
function resolvedForEvent(event: Parameters<
  typeof resolveEventPreferences>[0]["event"], amount: number | null = 1500,
input: EventPreferenceIntents = intents()) {
  const seen: Array<[string, Record<string, string | null>]> = [];
  if (amount !== null) input.expectedAmountMinor = {mode: "set", value: amount};
  const preferences = resolveEventPreferences({defaults, intents: input,
    reviewedDefaultsHash: organizerEventDefaultsHash(defaults), event,
    warn: (message, fields) => {
      seen.push([message, fields]);
    }});
  return {preferences, seen};
}

const kathmandu = {eventId: "event1", eventMarketId: "np-p3-kathmandu"};

test("an event's own currency is stored, else its market's", () => {
  assert.equal(eventOwnCurrency({eventMarketId: "np-p3-kathmandu"}), "NPR");
  assert.equal(eventOwnCurrency({discoveryMarketId: "np-p4-pokhara"}), "NPR");
  assert.equal(eventOwnCurrency({currency: "NPR",
    eventMarketId: "in-mh-mumbai"}), "NPR");
  assert.equal(eventOwnCurrency({eventMarketId: "in-mh-mumbai"}), "INR");
});

test("a Nepal event whose defaults say INR gets NPR terms, warned", () => {
  const {preferences, seen} = resolvedForEvent(kathmandu);
  assert.deepEqual(preferences.currency, {value: "NPR", source: "organizer"});
  const terms = eventPaymentTermsFromPreferences(preferences, 1);
  assert.equal(terms.currency, "NPR");
  assert.equal(terms.expectedAmountMinor, 1500);
  assert.deepEqual(seen, [[
    "Event payment terms use the event's currency, not the defaults'",
    {eventId: "event1", termsCurrency: "INR", eventCurrency: "NPR"}]]);
  // Stored terms rebuild unchanged from the stored preferences.
  assert.equal(canonicalJson(eventPaymentTermsFromPreferences(preferences,
    1)), canonicalJson(terms));
});

test("an India event, or no event, keeps the defaults' currency", () => {
  const india = resolvedForEvent({eventId: "event1",
    eventMarketId: "in-mh-mumbai"});
  assert.equal(india.preferences.currency.value, "INR");
  assert.deepEqual(india.seen, []);
  const none = resolvedForEvent(undefined);
  assert.equal(none.preferences.currency.value, "INR");
  assert.deepEqual(none.seen, []);
});

test("a paid amount in a currency with other decimal places is refused",
  () => {
    assert.throws(() => resolvedForEvent({eventId: "event1",
      currency: "JPY"}), (error) => isError(error, "incomplete") &&
      (error as Error).message ===
        "Set this event's price in the currency of its city.");
  });

test("a zero amount is not refused, and no currency stays none", () => {
  const free = resolvedForEvent({eventId: "event1", currency: "JPY"}, 0);
  assert.equal(free.preferences.currency.value, "JPY");
  const input = intents();
  input.currency = {mode: "clear"};
  const cleared = resolvedForEvent(kathmandu, null, input);
  assert.equal(cleared.preferences.currency.value, null);
  assert.equal(cleared.preferences.expectedAmountMinor.value, null);
  assert.deepEqual(cleared.seen, []);
});
