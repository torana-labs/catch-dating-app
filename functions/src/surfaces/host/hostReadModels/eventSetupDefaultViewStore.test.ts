import {seededRecord} from
  "../../../platform/testing/storedRecord";
import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {AudienceTestStore} from "../../../domain/audience/organizerAudienceTestStore";
import {contractValidator} from "../../../platform/testing/contractTestValidators";
import {eventSetupDefaultsDependencies} from
  "../../../domain/formats/eventSetupDefaults/dependencies";
import {projectManagerEventSetupDefaults} from
  "../../../domain/formats/eventSetupDefaults/service";
import {appManagerEventSetupDefaults} from
  "../../../domain/formats/eventSetupDefaults/appDefaultsView";
import {defaultCollectionMethods} from
  "../../../domain/formats/eventSetupDefaults/collectionMethods";
import type {OrganizerDocument} from "../../../platform/generated/firestoreAdminTypes";
import {
  backfillEventSetupDefaultView,
  reconcileEventSetupDefaultView,
} from "./eventSetupDefaultViewStore";

type Data = Record<string, unknown>;

const validateView = contractValidator("HostEventSetupDefaultViewDocument");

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

const methodsOn = {
  paymentLink: {enabled: true, url: "https://pay.example.com/sunrise-club"},
  localTransfer: {enabled: false, rail: null, payee: null},
  cash: {enabled: true},
};

function assertHostAppReadable(written: Data) {
  const preferences = (written.view as Data).preferences as Data;
  assert.equal(Object.hasOwn(preferences, "collectionMethods"), false);
  for (const key of Object.keys(preferences)) {
    assert.ok(hostAppPreferenceKeys.has(key), key);
  }
}
const nowMillis = Date.parse("2026-09-01T10:00:00.000Z");
const clock = (millis = nowMillis) => ({
  now: () => Timestamp.fromMillis(millis),
  defaults: eventSetupDefaultsDependencies,
});

function organizer(patch: Data = {}): Data {
  return {hostUserId: "host-1", hostUserIds: [], hostProfiles: [],
    ownerUserId: "host-1", status: "active", archived: false,
    locationCityId: "in-mh-mumbai", locationMarketId: "in-mh-mumbai",
    hostDefaults: {}, ...patch};
}

function store(docs: Record<string, Data> = {}): AudienceTestStore {
  return new AudienceTestStore({"organizers/org": organizer(), ...docs});
}

const view = (db: AudienceTestStore) =>
  db.docs["hostEventSetupDefaultViews/org"] as Data | undefined;

test("the view holds the callable's projection, hashes included", async () => {
  const defaults = {organizerId: "org", revision: 2,
    eventSetup: {timezone: "Asia/Kolkata", currency: "INR",
      collectionMethods: methodsOn}};
  const db = store({"organizerEventSetupDefaults/org": defaults});
  const outcome = await reconcileEventSetupDefaultView(db.asFirestore(),
    "org", clock());
  assert.deepEqual(outcome, {kind: "complete", revision: 1});
  const written = view(db)!;
  assert.ok(validateView(written), JSON.stringify(validateView.errors));
  const projected = projectManagerEventSetupDefaults("org",
    organizer() as unknown as OrganizerDocument, defaults,
    eventSetupDefaultsDependencies(db.asFirestore()));
  assert.deepEqual(written.view, appManagerEventSetupDefaults(projected));
  assertHostAppReadable(written);
  // The methods sit beside the view, and the hashes are the unstripped
  // projection's.
  assert.deepEqual(written.collectionMethods, methodsOn);
  const writtenView = written.view as Data;
  assert.equal(writtenView.preferencesHash, projected.preferencesHash);
  assert.equal(writtenView.reviewedDefaultsHash,
    projected.reviewedDefaultsHash);
  assert.equal(writtenView.basicsReviewedHash, projected.basicsReviewedHash);
  assert.equal(written.sourceCoverage, "complete");
  assert.equal(written.incompleteSource, null);
});

test("the view refuses collectionMethods inside its preferences", () => {
  const projected = projectManagerEventSetupDefaults("org",
    organizer() as unknown as OrganizerDocument, undefined,
    eventSetupDefaultsDependencies(store().asFirestore()));
  const document = {schemaVersion: 1, organizerId: "org", revision: 1,
    evaluatedAt: Timestamp.fromMillis(nowMillis), sourceCoverage: "complete",
    incompleteSource: null, collectionMethods: defaultCollectionMethods()};
  assert.equal(validateView({...document, view: projected}), false);
  assert.ok(validateView({...document,
    view: appManagerEventSetupDefaults(projected)}),
  JSON.stringify(validateView.errors));
});

test("a view written before collectionMethods moved is rewritten once",
  async () => {
    const defaults = {organizerId: "org", revision: 2,
      eventSetup: {currency: "INR", collectionMethods: methodsOn}};
    const db = store({"organizerEventSetupDefaults/org": defaults});
    const projected = projectManagerEventSetupDefaults("org",
      organizer() as unknown as OrganizerDocument, defaults,
      eventSetupDefaultsDependencies(db.asFirestore()));
    // What the projection wrote before: methods inside view.preferences and
    // nothing beside the view.
    db.docs["hostEventSetupDefaultViews/org"] = {schemaVersion: 1,
      organizerId: "org", revision: 4,
      evaluatedAt: Timestamp.fromMillis(nowMillis - 1),
      sourceCoverage: "complete", incompleteSource: null, view: projected};
    assert.deepEqual(await reconcileEventSetupDefaultView(db.asFirestore(),
      "org", clock()), {kind: "complete", revision: 5});
    const written = view(db)!;
    assert.ok(validateView(written), JSON.stringify(validateView.errors));
    assertHostAppReadable(written);
    assert.deepEqual(written.collectionMethods, methodsOn);
    assert.deepEqual(await reconcileEventSetupDefaultView(db.asFirestore(),
      "org", clock(nowMillis + 1)), {kind: "unchanged", revision: 5});
  });

test("an invalid source keeps an older view stripped, its methods beside it",
  async () => {
    const db = store();
    const projected = projectManagerEventSetupDefaults("org",
      organizer() as unknown as OrganizerDocument, {organizerId: "org",
        revision: 1, eventSetup: {collectionMethods: methodsOn}},
      eventSetupDefaultsDependencies(db.asFirestore()));
    db.docs["hostEventSetupDefaultViews/org"] = {schemaVersion: 1,
      organizerId: "org", revision: 2,
      evaluatedAt: Timestamp.fromMillis(nowMillis - 1),
      sourceCoverage: "complete", incompleteSource: null, view: projected};
    db.docs["organizerEventSetupDefaults/org"] = {organizerId: "other",
      revision: 1, eventSetup: {}};
    const outcome = await reconcileEventSetupDefaultView(db.asFirestore(),
      "org", clock());
    assert.equal(outcome.kind, "invalidSource");
    const written = view(db)!;
    assert.ok(validateView(written), JSON.stringify(validateView.errors));
    assertHostAppReadable(written);
    assert.deepEqual(written.view, appManagerEventSetupDefaults(projected));
    assert.deepEqual(written.collectionMethods, methodsOn);
  });

test("an organizer without saved defaults still has a view", async () => {
  const db = store();
  await reconcileEventSetupDefaultView(db.asFirestore(), "org", clock());
  const projected = view(db)!.view as Data;
  assert.equal(projected.preferencesRevision, 0);
  assertHostAppReadable(view(db)!);
  assert.deepEqual(view(db)!.collectionMethods, defaultCollectionMethods());
  assert.deepEqual(projected.city,
    {cityId: "in-mh-mumbai", marketId: "in-mh-mumbai"});
});

test("an unchanged projection writes nothing; a changed one moves the revision",
  async () => {
    const db = store();
    await reconcileEventSetupDefaultView(db.asFirestore(), "org", clock());
    const first = view(db);
    assert.deepEqual(await reconcileEventSetupDefaultView(db.asFirestore(),
      "org", clock(nowMillis + 1)), {kind: "unchanged", revision: 1});
    assert.deepEqual(view(db), first);
    db.docs["organizers/org"] = seededRecord("organizers/org", organizer({
      locationCityId: "in-dl-delhi", locationMarketId: "in-dl-delhi-ncr"}));
    assert.deepEqual(await reconcileEventSetupDefaultView(db.asFirestore(),
      "org", clock()), {kind: "complete", revision: 2});
    assert.notEqual((view(db)!.view as Data).basicsReviewedHash,
      (first!.view as Data).basicsReviewedHash);
  });

test("invalid defaults are recorded with their source and keep the last view",
  async () => {
    const db = store();
    await reconcileEventSetupDefaultView(db.asFirestore(), "org", clock());
    const previous = view(db)!.view;
    db.docs["organizerEventSetupDefaults/org"] = {organizerId: "other",
      revision: 1, eventSetup: {}};
    const outcome = await reconcileEventSetupDefaultView(db.asFirestore(),
      "org", clock());
    assert.equal(outcome.kind, "invalidSource");
    assert.equal(outcome.kind === "invalidSource" &&
      outcome.source, "organizerEventSetupDefaults");
    const written = view(db)!;
    assert.ok(validateView(written), JSON.stringify(validateView.errors));
    assert.deepEqual(written.view, previous);
    assert.equal(written.sourceCoverage, "invalidSource");
    assert.deepEqual(written.collectionMethods, defaultCollectionMethods());
    db.docs["organizerEventSetupDefaults/org"] = {organizerId: "org",
      revision: 1, eventSetup: {timezone: ""}};
    assert.equal((await reconcileEventSetupDefaultView(db.asFirestore(),
      "org", clock())).kind, "invalidSource");
  });

test("a first evaluation that is already invalid writes a null view",
  async () => {
    const db = store({"organizerEventSetupDefaults/org": {organizerId: "org",
      revision: 0, eventSetup: {}}});
    await reconcileEventSetupDefaultView(db.asFirestore(), "org", clock());
    assert.equal(view(db)!.view, null);
    assert.equal(Object.hasOwn(view(db)!, "collectionMethods"), false);
    assert.ok(validateView(view(db)), JSON.stringify(validateView.errors));
  });

test("an organizer that is gone has no view", async () => {
  const db = store();
  await reconcileEventSetupDefaultView(db.asFirestore(), "org", clock());
  delete db.docs["organizers/org"];
  assert.deepEqual(await reconcileEventSetupDefaultView(db.asFirestore(),
    "org", clock()), {kind: "removed", existed: true});
  assert.equal(view(db), undefined);
});

test("backfill reports and applies for one organizer", async () => {
  const db = store();
  assert.deepEqual(await backfillEventSetupDefaultView(db.asFirestore(), "org",
    false), {viewExists: false, outcome: null});
  const applied = await backfillEventSetupDefaultView(db.asFirestore(), "org",
    true);
  assert.equal(applied.viewExists, true);
  assert.equal(applied.outcome?.kind, "complete");
});
