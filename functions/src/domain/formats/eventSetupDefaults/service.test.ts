import {Timestamp} from "firebase-admin/firestore";
import assert from "node:assert/strict";
import {test} from "node:test";
import {eventSetupDefaultsDependencies} from "./dependencies";
import {
  EventSetupDefaultsDependencies, updateManagerEventSetupDefaults,
} from "./service";
import {reviewedDefaults} from "./testDefaults";
import {defaultCollectionMethods} from "./collectionMethods";

import {paymentsCatalog} from "../../../platform/generated/paymentsCatalog";
import {copyRecord, seededRecord, seededRecords} from
  "../../../platform/testing/storedRecord";

type Row = Record<string, unknown>;

function harness() {
  const rows = seededRecords(new Map<string, Row>([["organizers/org1", {
    hostUserId: "host1", ownerUserId: "host1", hostUserIds: [],
    hostProfiles: [], status: "active", archived: false,
    locationCityId: "in-city1", locationMarketId: "in-market1",
    hostDefaults: {revision: 2},
      }], ["organizerEventOffers/historical", {status: "offered"}]]));
  let writes = 0;
  const db = {
    collection(name: string) {
      return {doc(id: string) {
        return {path: `${name}/${id}`};
      }};
    },
    async runTransaction<T>(callback: (tx: unknown) => Promise<T>) {
      const pending = new Map<string, Row>();
      const tx = {
        async get(ref: {path: string}) {
          const data = pending.get(ref.path) ?? rows.get(ref.path);
          return {exists: data !== undefined, data: () => data};
        },
        set(ref: {path: string}, data: Row) {
          pending.set(ref.path, data);
        },
        create(ref: {path: string}, data: Row) {
          if (rows.has(ref.path) || pending.has(ref.path)) {
            throw new Error("already exists");
          }
          pending.set(ref.path, data);
        },
      };
      const result = await callback(tx);
      for (const [path, data] of pending) {
        rows.set(path, data);
        writes++;
      }
      return result;
    },
  };
  const deps: EventSetupDefaultsDependencies = {
    db: db as unknown as FirebaseFirestore.Firestore,
    serverTimestamp: () => Timestamp.fromMillis(0) as unknown as
      FirebaseFirestore.FieldValue,
    nowMillis: () => Date.UTC(2026, 10, 19),
    validateAndHashPreferences: eventSetupDefaultsDependencies(
      db as unknown as FirebaseFirestore.Firestore
    ).validateAndHashPreferences,
  };
  return {rows, deps, get writes() {
    return writes;
  }};
}

const read = (deps: EventSetupDefaultsDependencies) =>
  reviewedDefaults(deps.db, deps);
const update = async (deps: EventSetupDefaultsDependencies,
  overrides: Record<string, unknown> = {}) => {
  const current = await read(deps);
  return updateManagerEventSetupDefaults({actorUid: "host1", deps,
    command: {organizerId: "org1", requestId: "request_001",
      expectedRevision: 0,
      reviewedDefaultsHash: current.reviewedDefaultsHash,
      changes: {offerValidityMinutes: {mode: "set", value: 30}},
      ...overrides}});
};

test("manager reads coherent public and private defaults", async () => {
  const h = harness();
  const before = await read(h.deps);
  assert.equal(before.city?.cityId, "in-city1");
  assert.equal(before.timezone, null);
  assert.equal(before.organizerDefaultsRevision, 2);
  assert.equal(before.preferencesRevision, 0);
  assert.deepEqual(before.preferences,
    {collectionMethods: defaultCollectionMethods()});
  const result = await update(h.deps);
  assert.equal(result.appliedRevision, 1);
  assert.equal(result.current.preferences.offerValidityMinutes, 30);
  assert.notEqual(result.current.reviewedDefaultsHash,
    before.reviewedDefaultsHash);
  assert.equal(h.rows.get("organizers/org1")?.hostDefaults !== undefined,
    true);
  assert.equal(h.rows.get("organizers/org1")?.eventSetup, undefined);
  assert.deepEqual(h.rows.get("organizerEventOffers/historical"),
    {status: "offered"});
  assert.equal(h.writes, 2);
  const receipts = [...h.rows].filter(([path]) => path.startsWith(
    "commandReceipts/updateOrganizerEventSetupDefaults_"));
  assert.equal(receipts.length, 1);
  const receipt = receipts[0][1];
  assert.deepEqual(receipt.result, {appliedRevision: 1});
  assert.equal(receipt.command, "updateOrganizerEventSetupDefaults");
  assert.equal("actorUid" in receipt, false);
});

test("CAS, replay and mismatched reuse preserve later choices", async () => {
  const h = harness();
  const initial = await read(h.deps);
  const first = await update(h.deps, {
    reviewedDefaultsHash: initial.reviewedDefaultsHash,
  });
  assert.equal(first.replayed, false);
  await assert.rejects(update(h.deps, {requestId: "request_002"}),
    {code: "aborted"});
  const later = await update(h.deps, {requestId: "request_003",
    expectedRevision: 1,
    changes: {currency: {mode: "set", value: "INR"}}});
  assert.equal(later.appliedRevision, 2);
  const replay = await update(h.deps, {
    reviewedDefaultsHash: initial.reviewedDefaultsHash,
  });
  assert.equal(replay.replayed, true);
  assert.equal(replay.appliedRevision, 1);
  assert.equal(replay.current.preferencesRevision, 2);
  assert.equal(replay.current.preferences.currency, "INR");
  assert.equal(h.writes, 4);
  await assert.rejects(update(h.deps, {changes: {
    offerValidityMinutes: {mode: "clear"},
  }}), {code: "already-exists"});
  assert.equal(h.writes, 4);
});

test("revoked or deleted manager cannot replay", async () => {
  const h = harness();
  await update(h.deps);
  h.rows.set("organizers/org1", seededRecord("organizers/org1", {...h.rows.get("organizers/org1")!,
    hostUserId: "other", ownerUserId: "other"}));
  await assert.rejects(update(h.deps), {code: "permission-denied"});
  h.rows.set("organizers/org1", seededRecord("organizers/org1", {...h.rows.get("organizers/org1")!,
    hostUserId: "host1", ownerUserId: "host1"}));
  h.rows.set("deletedUsers/host1", seededRecord("deletedUsers/host1", {uid: "host1"}));
  await assert.rejects(update(h.deps), {code: "permission-denied"});
  assert.equal(h.writes, 2);
});

test("clear, validation and changed public defaults are fenced", async () => {
  const h = harness();
  await update(h.deps);
  const cleared = await update(h.deps, {requestId: "request_004",
    expectedRevision: 1,
    changes: {offerValidityMinutes: {mode: "clear"}}});
  assert.deepEqual(cleared.current.preferences,
    {collectionMethods: defaultCollectionMethods()});
  const writes = h.writes;
  await assert.rejects(update(h.deps, {requestId: "request_005",
    expectedRevision: 2,
    changes: {usualDurationMinutes: {mode: "set", value: 1}}}),
  {code: "invalid-argument"});
  await assert.rejects(update(h.deps, {requestId: "request_006",
    expectedRevision: 2,
    changes: {unknown: {mode: "set", value: true}}}),
  {code: "invalid-argument"});
  assert.equal(h.writes, writes);
  const prior = await read(h.deps);
  h.rows.set("organizers/org1", seededRecord("organizers/org1", {...h.rows.get("organizers/org1")!,
    locationCityId: "city2"}));
  const after = await read(h.deps);
  assert.notEqual(after.basicsReviewedHash, prior.basicsReviewedHash);
  assert.notEqual(after.reviewedDefaultsHash, prior.reviewedDefaultsHash);
  await assert.rejects(update(h.deps, {requestId: "request_007",
    expectedRevision: 2,
    reviewedDefaultsHash: prior.reviewedDefaultsHash,
    changes: {currency: {mode: "set", value: "INR"}}}),
  {code: "aborted"});
  assert.equal(h.writes, writes);
});

test("malformed private source fails closed", async () => {
  const h = harness();
  h.rows.set("organizerEventSetupDefaults/org1", seededRecord("organizerEventSetupDefaults/org1", {
    organizerId: "another", revision: 8, eventSetup: {},
  }));
  await assert.rejects(read(h.deps), {code: "failed-precondition"});
  await assert.rejects(update(h.deps), {code: "failed-precondition"});
  assert.equal(h.writes, 0);
});


test("an older Host build's payment page maps onto the payment link",
  async () => {
    const h = harness();
    for (const page of [
      {url: "https://payments.example/offer", reusableForEvents: false},
      {url: "http://payments.example/offer", reusableForEvents: true},
      {url: "https://secret@payments.example/offer", reusableForEvents: true},
    ]) {
      await assert.rejects(update(h.deps, {changes: {
        reusablePaymentPage: {mode: "set", value: page},
      }}), {code: "invalid-argument"});
    }
    assert.equal(h.writes, 0);
    const saved = await update(h.deps, {changes: {
      reusablePaymentPage: {mode: "set", value: {
        url: "https://payments.example/offer", reusableForEvents: true,
      }},
    }});
    const on = {...defaultCollectionMethods(), paymentLink:
      {enabled: true, url: "https://payments.example/offer"}};
    assert.deepEqual(saved.current.preferences.collectionMethods, on);
    assert.equal("reusablePaymentPage" in saved.current.preferences, false);
    const stored = h.rows.get("organizerEventSetupDefaults/org1") as
      {eventSetup: Record<string, unknown>};
    assert.deepEqual(stored.eventSetup.collectionMethods, on);
    assert.equal("reusablePaymentPage" in stored.eventSetup, false);
    assert.equal(h.rows.get("organizers/org1")?.reusablePaymentPage, undefined);
    const cleared = await updateManagerEventSetupDefaults({actorUid: "host1",
      deps: h.deps, command: {organizerId: "org1", requestId: "request_002",
        expectedRevision: 1,
        reviewedDefaultsHash: saved.current.reviewedDefaultsHash,
        changes: {reusablePaymentPage: {mode: "clear"}}}});
    assert.deepEqual(cleared.current.preferences.collectionMethods,
      defaultCollectionMethods());
    await assert.rejects(updateManagerEventSetupDefaults({actorUid: "host1",
      deps: h.deps, command: {organizerId: "org1", requestId: "request_003",
        expectedRevision: 2,
        reviewedDefaultsHash: cleared.current.reviewedDefaultsHash,
        changes: {reusablePaymentPage: {mode: "clear"},
          collectionMethods: {mode: "set",
            value: defaultCollectionMethods()}}}}),
    {code: "invalid-argument"});
  });

test("a stored reusable page folds into the payment link", async () => {
  const h = harness();
  const page = {url: "https://payments.example/offer",
    reusableForEvents: true};
  const link = {enabled: true, url: page.url};
  // The shape of contracts/fixtures/valid/organizer_setup_preferences_sparse.
  h.rows.set("organizerEventSetupDefaults/org1", seededRecord("organizerEventSetupDefaults/org1", {organizerId: "org1",
    revision: 3, eventSetup: {currency: "INR", reusablePaymentPage: page,
      collectionMethods: defaultCollectionMethods()}}));
  const current = await read(h.deps);
  assert.deepEqual(current.preferences, {currency: "INR",
    collectionMethods: {...defaultCollectionMethods(), paymentLink: link}});
  // The next save stores only the folded link.
  await update(h.deps, {expectedRevision: 3});
  const stored = h.rows.get("organizerEventSetupDefaults/org1") as
    {eventSetup: Record<string, unknown>};
  assert.equal("reusablePaymentPage" in stored.eventSetup, false);
  assert.deepEqual(stored.eventSetup.collectionMethods,
    {...defaultCollectionMethods(), paymentLink: link});
  assert.equal(stored.eventSetup.offerValidityMinutes, 30);
});

test("a folded page keeps the defaults hash the page gave", async () => {
  const h = harness();
  const url = "https://payments.example/offer";
  h.rows.set("organizerEventSetupDefaults/org1", seededRecord("organizerEventSetupDefaults/org1", {organizerId: "org1",
    revision: 3, eventSetup: {currency: "INR",
      reusablePaymentPage: {url, reusableForEvents: true}}}));
  const folded = await read(h.deps);
  h.rows.set("organizerEventSetupDefaults/org1", seededRecord("organizerEventSetupDefaults/org1", {organizerId: "org1",
    revision: 3, eventSetup: {currency: "INR", collectionMethods: {
      ...defaultCollectionMethods(), paymentLink: {enabled: true, url}}}}));
  const linked = await read(h.deps);
  assert.equal(folded.preferencesHash, linked.preferencesHash);
  assert.equal(folded.reviewedDefaultsHash, linked.reviewedDefaultsHash);
});

test("a link already on wins over a stored page", async () => {
  const h = harness();
  const own = {enabled: true, url: "https://pay.riverside.example/club"};
  h.rows.set("organizerEventSetupDefaults/org1", seededRecord("organizerEventSetupDefaults/org1", {organizerId: "org1",
    revision: 3, eventSetup: {reusablePaymentPage: {
      url: "https://payments.example/offer", reusableForEvents: true},
    collectionMethods: {...defaultCollectionMethods(), paymentLink: own}}}));
  assert.deepEqual((await read(h.deps)).preferences.collectionMethods
    ?.paymentLink, own);
  // An off link, even one with a url, takes the page.
  h.rows.set("organizerEventSetupDefaults/org1", seededRecord("organizerEventSetupDefaults/org1", {organizerId: "org1",
    revision: 3, eventSetup: {reusablePaymentPage: {
      url: "https://payments.example/offer", reusableForEvents: true},
    collectionMethods: {...defaultCollectionMethods(),
      paymentLink: {enabled: false, url: own.url}}}}));
  assert.deepEqual((await read(h.deps)).preferences.collectionMethods
    ?.paymentLink, {enabled: true, url: "https://payments.example/offer"});
});

test("a stored page that was never valid is dropped and blocks nothing",
  async () => {
    for (const page of [
      {url: "https://payments.example/offer", reusableForEvents: false},
      {reusableForEvents: true},
      {url: "http://127.0.0.1/offer", reusableForEvents: true},
    ]) {
      const h = harness();
      h.rows.set("organizerEventSetupDefaults/org1", seededRecord("organizerEventSetupDefaults/org1", {organizerId: "org1",
        revision: 3, eventSetup: {currency: "INR",
          reusablePaymentPage: page}}));
      assert.deepEqual((await read(h.deps)).preferences, {currency: "INR",
        collectionMethods: defaultCollectionMethods()});
      await update(h.deps, {expectedRevision: 3});
      const stored = h.rows.get("organizerEventSetupDefaults/org1") as
        {eventSetup: Record<string, unknown>};
      assert.equal("reusablePaymentPage" in stored.eventSetup, false);
    }
  });

test("private timezone sets and clears with no public fallback",
  async () => {
    const h = harness();
    const publicBefore = copyRecord(h.rows.get("organizers/org1"));
    const initial = await read(h.deps);
    await assert.rejects(update(h.deps, {changes: {
      timezone: {mode: "set", value: "Not/A_Timezone"},
    }}), {code: "invalid-argument"});
    assert.equal(h.writes, 0);
    const saved = await update(h.deps, {changes: {
      timezone: {mode: "set", value: "Asia/Dubai"},
    }});
    assert.equal(saved.current.timezone, "Asia/Dubai");
    assert.equal(saved.current.organizerDefaultsRevision, 1);
    assert.notEqual(saved.current.basicsReviewedHash,
      initial.basicsReviewedHash);
    const cleared = await update(h.deps, {requestId: "request-clear-tz",
      expectedRevision: 1, changes: {timezone: {mode: "clear"}}});
    assert.equal(cleared.current.timezone, null);
    assert.equal(cleared.current.preferences.timezone, undefined);
    assert.equal((await read(h.deps)).timezone, null);
    assert.deepEqual(h.rows.get("organizers/org1"), publicBefore);
  });

test("the board defaults save, clear and validate", async () => {
  const h = harness();
  const before = await read(h.deps);
  const result = await update(h.deps, {changes: {
    startingPriceMinor: {mode: "set", value: 49900},
    places: {mode: "set", value: 32},
    waitlistEnabled: {mode: "set", value: true},
    bookingMode: {mode: "set", value: "askFirst"},
    refundPolicy: {mode: "set", value: "flexible"},
    askedAtBooking: {mode: "set", value: ["food", "heard"]},
    autoMessages: {mode: "set", value: {thankYou: true, arrival: false}},
  }});
  assert.deepEqual(result.current.preferences, {
    startingPriceMinor: 49900, places: 32, waitlistEnabled: true,
    bookingMode: "askFirst", refundPolicy: "flexible",
    askedAtBooking: ["food", "heard"],
    autoMessages: {thankYou: true, arrival: false},
    collectionMethods: defaultCollectionMethods()});
  assert.notEqual(result.current.preferencesHash, before.preferencesHash);
  const cleared = await updateManagerEventSetupDefaults({actorUid: "host1",
    deps: h.deps, command: {organizerId: "org1", requestId: "request_002",
      expectedRevision: 1,
      reviewedDefaultsHash: result.current.reviewedDefaultsHash,
      changes: {places: {mode: "clear"}}}});
  assert.equal(cleared.current.preferences.places, undefined);
  await assert.rejects(updateManagerEventSetupDefaults({actorUid: "host1",
    deps: h.deps, command: {organizerId: "org1", requestId: "request_003",
      expectedRevision: 2,
      reviewedDefaultsHash: cleared.current.reviewedDefaultsHash,
      changes: {places: {mode: "set", value: 0}}}}), /Invalid Places/);
});

const methods = (overrides: {
  paymentLink?: {enabled: boolean; url: string | null};
  localTransfer?: {enabled: boolean; rail: string | null;
    payee: string | null};
  cash?: {enabled: boolean};
} = {}) => ({...defaultCollectionMethods(), ...overrides});

function marketHarness(marketId: string) {
  const h = harness();
  h.rows.set("organizers/org1", seededRecord("organizers/org1", {...h.rows.get("organizers/org1")!,
    locationMarketId: marketId}));
  return h;
}

const setMethods = (deps: EventSetupDefaultsDependencies, value: unknown) =>
  update(deps, {changes: {collectionMethods: {mode: "set", value}}});

test("the first save stores every collection method off", async () => {
  const h = harness();
  await update(h.deps);
  const stored = h.rows.get("organizerEventSetupDefaults/org1") as
    {eventSetup: Record<string, unknown>};
  assert.deepEqual(stored.eventSetup.collectionMethods,
    defaultCollectionMethods());
});

test("an older document without collection methods reads as all off",
  async () => {
    const h = harness();
    h.rows.set("organizerEventSetupDefaults/org1", seededRecord("organizerEventSetupDefaults/org1", {organizerId: "org1",
      revision: 3, eventSetup: {currency: "INR"}}));
    const current = await read(h.deps);
    assert.deepEqual(current.preferences.collectionMethods,
      defaultCollectionMethods());
    h.rows.set("organizerEventSetupDefaults/org1", seededRecord("organizerEventSetupDefaults/org1", {organizerId: "org1",
      revision: 3, eventSetup: {collectionMethods: {cash: {enabled: true}}}}));
    await assert.rejects(read(h.deps), {code: "failed-precondition"});
  });

test("an India organizer saves a transfer payee, a link and cash",
  async () => {
    const h = marketHarness("in-mh-mumbai");
    const value = methods({
      paymentLink: {enabled: true, url: "https://pay.riverside.example/club"},
      localTransfer: {enabled: true, rail: "upi",
        payee: "riverside@okbank"},
      cash: {enabled: true},
    });
    const saved = await setMethods(h.deps, value);
    assert.deepEqual(saved.current.preferences.collectionMethods, value);
    const stored = h.rows.get("organizerEventSetupDefaults/org1") as
      {eventSetup: Record<string, unknown>};
    assert.deepEqual(stored.eventSetup.collectionMethods, value);
  });

test("omitted collection methods stay as stored", async () => {
  const h = marketHarness("in-mh-mumbai");
  const value = methods({cash: {enabled: true}});
  await setMethods(h.deps, value);
  const later = await update(h.deps, {requestId: "request_002",
    expectedRevision: 1,
    changes: {currency: {mode: "set", value: "INR"}}});
  assert.deepEqual(later.current.preferences.collectionMethods, value);
  await assert.rejects(update(h.deps, {requestId: "request_003",
    expectedRevision: 2, changes: {collectionMethods: {mode: "clear"}}}),
  {code: "invalid-argument"});
});

test("collection methods the catalog or country does not allow are refused",
  async () => {
    const h = marketHarness("in-mh-mumbai");
    const refused = [
      // A rail of another country.
      [methods({localTransfer: {enabled: true, rail: "payId",
        payee: "payments@riverside.example"}}), /not available in your/],
      [methods({localTransfer: {enabled: true, rail: "nepalQr",
        payee: null}}), /not available in your/],
      [methods({localTransfer: {enabled: true, rail: "notARail",
        payee: null}}), /not available in your/],
      // A payee that does not fit the rail.
      [methods({localTransfer: {enabled: false, rail: "upi",
        payee: "not a payee id"}}), /Enter a valid UPI ID/],
      [methods({localTransfer: {enabled: true, rail: "upi",
        payee: null}}), /Add your UPI ID/],
      // On without a rail, or a payee without one.
      [methods({localTransfer: {enabled: true, rail: null,
        payee: null}}), /Choose a transfer method/],
      [methods({localTransfer: {enabled: false, rail: null,
        payee: "riverside@okbank"}}), /Choose a transfer method/],
      // A link turned on without a url, or one the link rule refuses.
      [methods({paymentLink: {enabled: true, url: null}}),
        /Add a payment link/],
      [methods({paymentLink: {enabled: false,
        url: "http://pay.riverside.example/club"}}), /canonical public/],
      // Cash takes nothing but enabled.
      [methods({cash: {enabled: true, note: "front desk"} as
        {enabled: boolean}}), /Invalid collection methods/],
    ] as const;
    for (const [value, message] of refused) {
      await assert.rejects(setMethods(h.deps, value),
        (error: {code?: string; message?: string}) => {
          assert.equal(error.code, "invalid-argument");
          assert.match(error.message ?? "", message);
          return true;
        });
    }
    assert.equal(h.writes, 0);
  });

test("a rail with its own QR takes the text inside it", async () => {
  const h = marketHarness("np-p3-kathmandu");
  const refused = [["riverside-qr", /Enter a valid Payment QR/],
    [null, /Add your Payment QR/]] as const;
  for (const [payee, message] of refused) {
    await assert.rejects(setMethods(h.deps, methods({localTransfer: {
      enabled: true, rail: "nepalQr", payee}})), message);
  }
  const value = methods({localTransfer: {enabled: true, rail: "nepalQr",
    payee: paymentsCatalog.transferRails.nepalQr.payee.example}});
  const saved = await setMethods(h.deps, value);
  assert.deepEqual(saved.current.preferences.collectionMethods, value);
});
