import assert from "node:assert/strict";
import test from "node:test";
import {HttpsError} from "firebase-functions/v2/https";
import {Store} from "../../forms/organizerFormAdmission/admissionTestFixture";
import type {EventDocument} from "../../../platform/generated/firestoreAdminTypes";
import {deriveEventSeatPolicy} from "../eventSeatPolicy";
import {newEventSeatLedger} from "../eventSeatLedgers";
import {eventListingTermsPatch, listingTermsCurrency,
  preparePrivateListingTerms, privateListingInviteCode} from "./listingTerms";
import type {PrivateAdmissionTerms} from "./listingTerms";

const terms = {capacityLimit: 20, priceInPaise: 50000, currency: "INR",
  cancellationPolicyId: "standard" as const};
/** Terms in the currency they name, as an India event settles them. */
const patchTerms = (event: EventDocument, next: PrivateAdmissionTerms) =>
  eventListingTermsPatch(event, next, next.currency);
function setup() {
  const store = new Store();
  const before = {organizerId: "org1", status: "active",
    bookedCount: 0, checkedInCount: 0, waitlistedCount: 0} as EventDocument;
  const after = {...before, ...patchTerms(before, terms)};
  store.put("eventSeatLedgers/event1", {...newEventSeatLedger("event1",
    before)});
  const run = () => store.db().runTransaction(async (tx) => {
    const result = await preparePrivateListingTerms({db: store.db(), tx,
      eventId: "event1", before, after});
    if (result?.ledger) {
      tx.set(store.db().collection("eventSeatLedgers")
        .doc("event1"), result.ledger);
    }
    return result;
  });
  return {store, before, after, run};
}
const unavailable = (e: unknown) => e instanceof HttpsError &&
  e.code === "failed-precondition";

test("the first terms update the event's ledger atomically", async () => {
  const h = setup();
  const writes = h.store.writes.length;
  h.store.failNextCommit = true;
  await assert.rejects(h.run(), /Interrupted commit/);
  assert.equal(h.store.writes.length, writes);
  await h.run();
  const ledger = h.store.get("eventSeatLedgers/event1")!;
  assert.equal(ledger.policyHash, deriveEventSeatPolicy(h.after).policyHash);
  assert.equal(ledger.capacity, 20);
  assert.equal(ledger.occupied, 0);
  assert.equal(ledger.revision, 2);
});

test("an event without a ready ledger takes no terms", async () => {
  for (const ledger of [undefined, {state: "revoked"}]) {
    const h = setup();
    if (ledger) {
      Object.assign(h.store.get("eventSeatLedgers/event1")!, ledger);
    } else {
      h.store.rows.delete("eventSeatLedgers/event1");
    }
    const writes = h.store.writes.length;
    await assert.rejects(h.run(), unavailable);
    assert.equal(h.store.writes.length, writes);
  }
});

test("reserved and held places keep their price and admission terms",
  async () => {
    for (const reserved of [{occupied: 1}, {checkoutHeld: 1}]) {
      const h = setup();
      await h.run();
      Object.assign(h.before, h.after);
      Object.assign(h.after, patchTerms(h.before,
        {...terms, priceInPaise: 90000}));
      Object.assign(h.store.get("eventSeatLedgers/event1")!, reserved);
      const writes = h.store.writes.length;
      await assert.rejects(h.run(), unavailable);
      assert.equal(h.store.writes.length, writes);
    }
  });

test("capacity alone moves while places are reserved, never below them",
  async () => {
    for (const reserved of [{occupied: 3}, {checkoutHeld: 3}]) {
      const h = setup();
      await h.run();
      Object.assign(h.before, h.after);
      Object.assign(h.store.get("eventSeatLedgers/event1")!, reserved);
      Object.assign(h.after, patchTerms(h.before,
        {...terms, capacityLimit: 2}));
      await assert.rejects(h.run(), unavailable);
      Object.assign(h.after, patchTerms(h.before,
        {...terms, capacityLimit: 30}));
      await h.run();
      const ledger = h.store.get("eventSeatLedgers/event1")!;
      assert.equal(ledger.capacity, 30);
      assert.equal(ledger.policyHash,
        deriveEventSeatPolicy(h.after).policyHash);
    }
  });

test("an event's first terms are set with imported guests already seated",
  async () => {
    const h = setup();
    const born = newEventSeatLedger("event1", h.before);
    assert.equal(born.capacity, null);
    h.store.put("eventSeatLedgers/event1", {...born, occupied: 2});
    Object.assign(h.after, patchTerms(h.before,
      {...terms, capacityLimit: 1}));
    await assert.rejects(h.run(), unavailable);
    Object.assign(h.after, patchTerms(h.before, terms));
    await h.run();
    const ledger = h.store.get("eventSeatLedgers/event1")!;
    assert.equal(ledger.capacity, 20);
    assert.equal(ledger.occupied, 2);
    assert.equal(ledger.policyHash, deriveEventSeatPolicy(h.after).policyHash);
  });

test("empty ledger changes capacity; no-op preserves revision", async () => {
  const h = setup();
  await h.run();
  Object.assign(h.before, h.after);
  assert.equal(await h.run(), null);
  Object.assign(h.after, patchTerms(h.before,
    {...terms, capacityLimit: 30}));
  await h.run();
  assert.equal(h.store.get("eventSeatLedgers/event1")!.capacity, 30);
  assert.equal(h.store.get("eventSeatLedgers/event1")!.revision, 3);
});

test("term edits preserve restrictions and validate refunds", () => {
  const h = setup();
  h.after.eventPolicy!.admission.membershipRequired = true;
  h.after.eventPolicy!.admission.manualApprovalRequired = true;
  const next = patchTerms(h.after, {...terms, capacityLimit: 30});
  assert.equal(next.eventPolicy!.admission.membershipRequired, true);
  assert.equal(next.eventPolicy!.admission.manualApprovalRequired, true);
  assert.throws(() => patchTerms(h.before,
    {...terms, priceInPaise: 0}), (e) => e instanceof HttpsError &&
    e.code === "invalid-argument");
});

const invalid = (e: unknown) => e instanceof HttpsError &&
  e.code === "invalid-argument";

test("a full policy and constraints replace the terms' own, as update does",
  () => {
    const h = setup();
    const base = h.after.eventPolicy!;
    const policy = {...base, admission: {...base.admission,
      format: "fixedCohortCaps" as const, inviteRequired: true,
      cohortCapacityLimits: {menInterestedInWomen: 8,
        womenInterestedInMen: 9}}};
    const next = patchTerms(h.before, {...terms,
      eventPolicy: policy as never,
      constraints: {minAge: 24, maxAge: 40, maxMen: 8, maxWomen: 9}});
    assert.equal(next.eventPolicy!.admission.format, "fixedCohortCaps");
    assert.equal(next.eventPolicy!.admission.inviteRequired, true);
    assert.deepEqual(next.eventPolicy!.admission.cohortCapacityLimits,
      {menInterestedInWomen: 8, womenInterestedInMen: 9});
    assert.deepEqual(next.constraints,
      {minAge: 24, maxAge: 40, maxMen: 8, maxWomen: 9});
    const fillPricing = {stepInPaise: 5000, maxIncreaseInPaise: 10000,
      placesPerStep: 5};
    assert.deepEqual(patchTerms(h.before, {...terms, eventPolicy: {...base,
      pricing: {...base.pricing, fillPricing}} as never})
      .eventPolicy!.pricing.fillPricing, fillPricing);
    // A policy that disagrees with the terms beside it, or ages out of
    // order, is refused.
    for (const bad of [
      {...policy, admission: {...policy.admission, capacityLimit: 21}},
      {...policy, pricing: {...policy.pricing, basePriceInPaise: 1}},
      {...policy, cancellation: {policyId: "strict" as const}},
      {...policy, pricing: {...policy.pricing, fillPricing: {...fillPricing,
        maxIncreaseInPaise: 1}}},
    ]) {
      assert.throws(() => patchTerms(h.before,
        {...terms, eventPolicy: bad as never}), invalid);
    }
    assert.throws(() => patchTerms(h.before,
      {...terms, constraints: {minAge: 40, maxAge: 30}}), invalid);
  });

test("an invite-only listing keeps a 4 to 64 character code", () => {
  const h = setup();
  const open = h.after.eventPolicy!;
  const invite = {...open, admission: {...open.admission,
    inviteRequired: true}};
  assert.equal(privateListingInviteCode({eventPolicy: open, terms,
    savedCode: "SAVED1"}), null);
  assert.equal(privateListingInviteCode({eventPolicy: invite,
    terms: {...terms, privateAccess: {inviteCode: " SEAFACE "}},
    savedCode: "SAVED1"}), "SEAFACE");
  assert.equal(privateListingInviteCode({eventPolicy: invite, terms,
    savedCode: "SAVED1"}), "SAVED1");
  assert.throws(() => privateListingInviteCode({eventPolicy: invite, terms,
    savedCode: undefined}), invalid);
  assert.throws(() => privateListingInviteCode({eventPolicy: invite,
    terms: {...terms, privateAccess: {inviteCode: "abc"}},
    savedCode: undefined}), invalid);
});

/** Settles the currency of `terms` on a stored event, as details.ts does. */
function settle(store: Store, event: Partial<EventDocument>,
  clientCurrency = "INR") {
  return store.db().runTransaction((tx) => listingTermsCurrency({
    db: store.db(), tx, eventId: "event1", event: event as EventDocument,
    terms: {...terms, currency: clientCurrency}}));
}

test("a new Nepal event's terms are stored in NPR, not the client's INR",
  async () => {
    const store = new Store();
    const event = {organizerId: "org1", status: "active",
      eventMarketId: "np-p3-kathmandu", bookedCount: 0, checkedInCount: 0,
      waitlistedCount: 0} as unknown as EventDocument;
    const currency = await settle(store, event);
    assert.equal(currency, "NPR");
    assert.equal(eventListingTermsPatch(event, terms, currency).currency,
      "NPR");
  });

test("an India event's terms keep INR", async () => {
  assert.equal(await settle(new Store(), {eventMarketId: "in-mh-mumbai",
    currency: "INR"}), "INR");
});

test("a Nepal event with money records keeps its INR on a terms edit",
  async () => {
    const nepal = {eventMarketId: "np-p3-kathmandu", currency: "INR",
      bookedCount: 0, checkedInCount: 0};
    // A booked guest on the counters, or any guest payment (refunded ones
    // included), is a money record.
    assert.equal(await settle(new Store(), {...nepal, bookedCount: 1}),
      "INR");
    assert.equal(await settle(new Store(), {...nepal, bookedCount: 1}, "NPR"),
      "INR");
    const paid = new Store();
    paid.put("guestPayments/payment1", {eventId: "event1",
      status: "refunded"});
    assert.equal(await settle(paid, nepal), "INR");
    // Another event's payment is not this event's money record.
    const other = new Store();
    other.put("guestPayments/payment1", {eventId: "event2"});
    assert.equal(await settle(other, nepal), "NPR");
  });
