import assert from "node:assert/strict";
import test from "node:test";
import {CallableRequest} from "firebase-functions/v2/https";
import {AudienceTestStore} from "../../audience/organizerAudienceTestStore";
import {contractValidator} from "../../../platform/testing/contractTestValidators";
import type {OrganizerDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {appManagerEventSetupDefaults} from "./appDefaultsView";
import {DefaultsCallableDependencies,
  updateOrganizerEventSetupDefaultsHandler} from "./callables";
import {defaultCollectionMethods} from "./collectionMethods";
import {eventSetupDefaultsDependencies} from "./dependencies";
import {projectManagerEventSetupDefaults} from "./service";

type Data = Record<string, unknown>;

/**
 * The only preference keys a published Host app accepts:
 * ManagerEventSetupPreferences.fromSparseJson in
 * packages/catch_events/lib/domain/manager_event_setup_preferences.dart
 * throws on any other key. Keep this list equal to that file's `keys`.
 */
const hostAppPreferenceKeys = new Set([
  "timezone", "usualDurationMinutes", "preferredVenueId",
  "offerValidityMinutes", "collectionPreference", "currency",
  "offerMessageTemplate", "paymentInstructions", "reusablePaymentPage",
  "bookingMode", "startingPriceMinor", "places", "waitlistEnabled",
  "refundPolicy", "askedAtBooking", "autoMessages",
]);

/** Every key of the defaults projection the Host app requires, exactly:
 * ManagerEventSetupDefaults.fromResponse in
 * packages/catch_events/lib/data/manager_event_setup_defaults_repository.dart.
 */
const hostAppDefaultsKeys = [
  "basicsReviewedHash", "city", "organizerDefaultsRevision", "organizerId",
  "preferences", "preferencesHash", "preferencesRevision",
  "reviewedDefaultsHash", "timezone",
];

const validateResponse = contractValidator(
  "UpdateOrganizerEventSetupDefaultsCallableResponse");

const methods = {
  paymentLink: {enabled: true, url: "https://pay.example.com/sunrise-club"},
  localTransfer: {enabled: false, rail: null, payee: null},
  cash: {enabled: true},
};

function organizer(patch: Data = {}): Data {
  return {hostUserId: "host-1", hostUserIds: [], hostProfiles: [],
    ownerUserId: "host-1", status: "active", archived: false,
    locationCityId: "in-mh-mumbai", locationMarketId: "in-mh-mumbai",
    hostDefaults: {}, ...patch};
}

/** A board-complete stored defaults document, collection methods on. */
const savedDefaults = {organizerId: "org", revision: 3, eventSetup: {
  timezone: "Asia/Kolkata", usualDurationMinutes: 90,
  preferredVenueId: "venue-1", offerValidityMinutes: 60,
  collectionPreference: "reusablePage", currency: "INR",
  offerMessageTemplate: "See you there", paymentInstructions: "Pay ahead",
  reusablePaymentPage: {url: "https://pay.example.com/sunrise-club",
    reusableForEvents: true},
  bookingMode: "askFirst", startingPriceMinor: 50000, places: 20,
  waitlistEnabled: true, refundPolicy: "standard",
  askedAtBooking: ["question-1"],
  autoMessages: {thankYou: true, arrival: false},
  collectionMethods: methods,
}};

function project(raw: Data | undefined) {
  const db = new AudienceTestStore().asFirestore();
  return projectManagerEventSetupDefaults("org",
    organizer() as unknown as OrganizerDocument, raw,
    eventSetupDefaultsDependencies(db));
}

test("the app copy drops collectionMethods and keeps the hashes", () => {
  for (const raw of [undefined, savedDefaults]) {
    const projected = project(raw);
    assert.ok(projected.preferences.collectionMethods);
    const app = appManagerEventSetupDefaults(projected);
    assert.equal(Object.hasOwn(app.preferences, "collectionMethods"), false);
    assert.deepEqual(Object.keys(app).sort(), hostAppDefaultsKeys);
    for (const key of Object.keys(app.preferences)) {
      assert.ok(hostAppPreferenceKeys.has(key), key);
    }
    assert.equal(app.preferencesHash, projected.preferencesHash);
    assert.equal(app.reviewedDefaultsHash, projected.reviewedDefaultsHash);
    assert.equal(app.basicsReviewedHash, projected.basicsReviewedHash);
    const {collectionMethods: dropped, ...rest} = projected.preferences;
    const link = dropped?.paymentLink;
    assert.deepEqual(app, {...projected, preferences: link?.enabled ?
      {...rest, reusablePaymentPage: {url: link.url, reusableForEvents: true}} :
      rest});
    // The internal projection is untouched.
    assert.ok(projected.preferences.collectionMethods);
  }
});

test("the board-complete projection still reaches every Host app key", () => {
  // The stored page folds into the payment link (#3182); while the link is
  // on, published Host apps get it back as their reusablePaymentPage.
  const app = appManagerEventSetupDefaults(project(savedDefaults));
  assert.deepEqual(new Set(Object.keys(app.preferences)),
    hostAppPreferenceKeys);
  assert.deepEqual(app.preferences.reusablePaymentPage,
    {url: "https://pay.example.com/sunrise-club", reusableForEvents: true});
});

test("a link that is off sends no payment page to the Host app", () => {
  const off = {...savedDefaults, eventSetup: {...savedDefaults.eventSetup,
    reusablePaymentPage: undefined,
    collectionMethods: {...methods,
      paymentLink: {enabled: false, url: null}}}};
  delete (off.eventSetup as Data).reusablePaymentPage;
  const app = appManagerEventSetupDefaults(project(off));
  assert.equal(Object.hasOwn(app.preferences, "reusablePaymentPage"), false);
});

test("an older Host build's save keeps or clears the link",
  async () => {
    const store = new AudienceTestStore({"organizers/org": organizer(),
      "organizerEventSetupDefaults/org": savedDefaults});
    const db = store.asFirestore();
    const deps = {firestore: () => db,
      checkRateLimit: async () => undefined} as unknown as
    DefaultsCallableDependencies;
    const save = async (requestId: string, changes: Data) => {
      const loaded = appManagerEventSetupDefaults(project(
      store.docs["organizerEventSetupDefaults/org"] as Data));
      return await updateOrganizerEventSetupDefaultsHandler({
        auth: {uid: "host-1", token: {}},
        data: {organizerId: "org", requestId,
          expectedRevision: loaded.preferencesRevision,
          reviewedDefaultsHash: loaded.reviewedDefaultsHash, changes},
      } as unknown as CallableRequest<unknown>, deps) as unknown as Data;
    };
    const link = () => ((store.docs["organizerEventSetupDefaults/org"] as Data)
      .eventSetup as Data).collectionMethods as Data;
    // Older Host builds send only the fields the organizer changed
    // (ManagerEventSetupDefaultsUpdateRequest.forChange), so editing the
    // duration with the page shown as loaded leaves the link as it was.
    const kept = await save("request-0001",
      {usualDurationMinutes: {mode: "set", value: 120}});
    assert.ok(validateResponse(kept), JSON.stringify(validateResponse.errors));
    assert.deepEqual(link().paymentLink,
      {enabled: true, url: "https://pay.example.com/sunrise-club"});
    assert.deepEqual(((kept.current as Data).preferences as Data)
      .reusablePaymentPage,
    {url: "https://pay.example.com/sunrise-club", reusableForEvents: true});
    // Clearing the page they see turns the link off.
    const cleared = await save("request-0002",
      {reusablePaymentPage: {mode: "clear"}});
    assert.ok(validateResponse(cleared),
      JSON.stringify(validateResponse.errors));
    assert.equal((link().paymentLink as Data).enabled, false);
    assert.equal(Object.hasOwn((cleared.current as Data).preferences as Data,
      "reusablePaymentPage"), false);
  });

test("the defaults update response carries no collectionMethods", async () => {
  const store = new AudienceTestStore({"organizers/org": organizer(),
    "organizerEventSetupDefaults/org": savedDefaults});
  const db = store.asFirestore();
  const before = project(savedDefaults);
  const request = (changes: Data) => ({
    auth: {uid: "host-1", token: {}},
    data: {organizerId: "org", requestId: "request-0001",
      expectedRevision: 3, reviewedDefaultsHash: before.reviewedDefaultsHash,
      changes},
  }) as unknown as CallableRequest<unknown>;
  const deps = {firestore: () => db,
    checkRateLimit: async () => undefined} as unknown as
    DefaultsCallableDependencies;
  const result = await updateOrganizerEventSetupDefaultsHandler(
    request({collectionMethods: {mode: "set",
      value: defaultCollectionMethods()}}), deps) as unknown as Data;
  assert.ok(validateResponse(result), JSON.stringify(validateResponse.errors));
  const current = result.current as Data;
  const preferences = current.preferences as Data;
  assert.equal(Object.hasOwn(preferences, "collectionMethods"), false);
  for (const key of Object.keys(preferences)) {
    assert.ok(hostAppPreferenceKeys.has(key), key);
  }
  // The stored document keeps them, and the hashes match the unstripped
  // projection of what was saved.
  const stored = store.docs["organizerEventSetupDefaults/org"] as Data;
  assert.deepEqual((stored.eventSetup as Data).collectionMethods,
    defaultCollectionMethods());
  const after = project(stored);
  assert.equal(current.preferencesHash, after.preferencesHash);
  assert.equal(current.reviewedDefaultsHash, after.reviewedDefaultsHash);
  // A replay returns the same stripped shape.
  const replay = await updateOrganizerEventSetupDefaultsHandler(
    request({collectionMethods: {mode: "set",
      value: defaultCollectionMethods()}}), deps) as unknown as Data;
  assert.equal(replay.replayed, true);
  assert.equal(Object.hasOwn((replay.current as Data).preferences as Data,
    "collectionMethods"), false);
});

test("the response contract refuses collectionMethods in preferences", () => {
  const projected = project(savedDefaults);
  assert.equal(validateResponse({appliedRevision: 3, current: projected,
    replayed: false}), false);
  assert.ok(validateResponse({appliedRevision: 3,
    current: appManagerEventSetupDefaults(projected), replayed: false}),
  JSON.stringify(validateResponse.errors));
});
