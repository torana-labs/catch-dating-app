import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {deriveEventSeatPolicy} from "../../events/eventSeatPolicy";
import {hostMembershipId} from "../../payments/hostMemberships/ids";
import {plan as membershipPlan, planId as membershipPlanId} from
  "../../payments/hostMemberships/testFixture";
import {PUBLIC_PAYMENT_COLLECTION} from "../../payments/publicEventPayments";
import {managePublicEventCheckoutHandler as handle} from "./callables";
import {processorFixture} from "./processorTestFixture";
import {eventId, now, org, phone, uid} from "./testFixture";

/*
 * Early-bird pricing at the website's and the app's shared paid checkout:
 * ₹100, going up by ₹20 for every 2 places taken, to ₹150 at most.
 */
const request = (data: unknown) => ({data,
  auth: {uid, token: {phone_number: phone}}}) as CallableRequest<unknown>;

async function earlyBird(occupied: number) {
  const h = await processorFixture();
  const policy = h.event.eventPolicy as {
    admission: {capacityLimit: number}; pricing: Record<string, unknown>};
  policy.admission.capacityLimit = 20;
  h.event.capacityLimit = 20;
  policy.pricing.fillPricing =
    {stepInPaise: 2000, maxIncreaseInPaise: 5000, placesPerStep: 2};
  const ledger = () => h.store.get(`eventSeatLedgers/${eventId}`)!;
  Object.assign(ledger(), {capacity: 20, occupied,
    policyHash: deriveEventSeatPolicy(h.event).policyHash});
  const quote = async (placeCount = 1) => (await handle(request({
    action: "quote", eventId, placeCount}), h.deps)).quote!;
  const prepare = (reviewedQuote: unknown, guestNames: string[] = []) =>
    handle(request({action: "prepare", eventId,
      requestId: "early_bird_request_1", displayName: "Ada Guest",
      reviewedQuote, inviteToken: null,
      ...(guestNames.length > 0 ? {guestNames} : {})}), h.deps);
  return {...h, ledger, quote, prepare};
}

test("the price follows the places taken, up to its maximum", async () => {
  const h = await earlyBird(0);
  for (const [taken, price] of [[0, 10000], [1, 10000], [2, 12000],
    [3, 12000], [4, 14000], [6, 15000], [19, 15000]]) {
    h.ledger().occupied = taken;
    assert.equal((await h.quote()).amountPaise, price, `${taken} taken`);
  }
  // A cancellation gives its place back, and the price with it.
  h.ledger().occupied = 1;
  assert.equal((await h.quote()).amountPaise, 10000);
});

test("places held in checkout or by an offer count as taken", async () => {
  const h = await earlyBird(1);
  h.ledger().checkoutHeld = 1;
  assert.equal((await h.quote()).amountPaise, 12000);
  h.ledger().checkoutHeld = 0;
  const offer = (guest: string) => {
    const expiresAt = Timestamp.fromMillis(now + 60_000);
    h.store.put(`eventBookings/${eventId}_${guest}`, {eventId, uid: guest,
      organizerId: org, status: "waitlisted", waitlistOfferStatus: "accepted",
      waitlistOfferExpiresAt: expiresAt,
      waitlistOfferId: `${eventId}_${guest}`});
    h.store.put(`eventWaitlistOffers/${eventId}_${guest}`, {eventId,
      uid: guest, organizerId: org, status: "accepted", source: "host",
      expiresAt, offeredAt: Timestamp.fromMillis(now - 100)});
    h.store.put(`eventBookingPrivateFacts/${eventId}_${guest}`, {eventId,
      uid: guest, cohortAtOffer: "womenInterestedInMen"});
  };
  // The guest's own offer is the place they are paying for, not one before it.
  offer(uid);
  assert.equal((await h.quote()).amountPaise, 10000);
  offer("other-guest");
  assert.equal((await h.quote()).amountPaise, 12000);
});

test("a booking for several places pays one price for each", async () => {
  const h = await earlyBird(1);
  const quote = await h.quote(4);
  assert.equal(quote.unitAmountPaise, 10000);
  assert.equal(quote.amountPaise, 40000);
  const prepared = await h.prepare(quote, ["Arjun", "Meera", "Kabir"]);
  assert.equal(prepared.payment?.amountPaise, 40000);
  // Their four places raise the next guest's price, not their own.
  assert.equal(h.ledger().checkoutHeld, 4);
});

test("a price that rose while a guest was reading is shown again, not " +
  "charged", async () => {
  const h = await earlyBird(1);
  const seen = await h.quote();
  assert.equal(seen.amountPaise, 10000);
  h.ledger().occupied = 2;
  await assert.rejects(h.prepare(seen), (error: HttpsError) => {
    assert.equal(error.code, "failed-precondition");
    assert.match(error.message, /Event terms changed/u);
    assert.deepEqual(error.details, {reason: "quoteChanged"});
    return true;
  });
  // Nothing was started: no place held, no payment record, no order.
  assert.equal(h.ledger().checkoutHeld ?? 0, 0);
  assert.equal([...h.store.rows.keys()].filter((path) =>
    path.startsWith(`${PUBLIC_PAYMENT_COLLECTION}/`)).length, 0);
  assert.equal(h.calls.orders, 0);
  const again = await h.quote();
  assert.equal(again.amountPaise, 12000);
  assert.equal((await h.prepare(again)).payment?.amountPaise, 12000);
});

test("a price that rises after checkout starts does not change the order",
  async () => {
    const h = await earlyBird(1);
    const prepared = await h.prepare(await h.quote());
    h.ledger().occupied = 8;
    const status = await handle(request({action: "status",
      paymentId: prepared.payment!.paymentId, callback: null}), h.deps);
    assert.equal(status.payment?.amountPaise, 10000);
  });

test("a member's discount comes off the current price", async () => {
  const h = await earlyBird(4);
  h.store.put(`hostMembershipPlans/${membershipPlanId}`,
    membershipPlan({organizerId: org,
      benefits: [{type: "eventDiscount", percentOff: 50}]}) as unknown as
      Record<string, unknown>);
  h.store.put(`hostMemberships/${hostMembershipId(org, uid)}`, {
    schemaVersion: 1, organizerId: org, uid, planId: membershipPlanId,
    planName: "Sunday Runners", interval: "monthly", status: "active",
    statusReason: null, priceInPaise: 49900, currency: "INR",
    currentPeriodStartMillis: 1, currentPeriodEndMillis: 1_000_000_000_000,
    trialEndsAtMillis: null, cancelAtPeriodEnd: false, pause: null,
    pastDueSinceMillis: null, memberSinceMillis: 1,
    tenure: {accumulatedMillis: 0, stretchStartedAtMillis: 0},
    provider: "razorpay", billing: "subscription",
    providerSubscriptionId: "sub_TestSub1",
    providerPlanId: "plan_TestPlan1", providerEventAtMillis: 1,
    lastCheckoutId: "hmc_AbCdEfGhIjKlMnOpQrSt", revision: 1,
    createdAtMillis: 1, updatedAtMillis: 1});
  const quote = await h.quote();
  assert.equal(quote.listAmountPaise, 14000);
  assert.equal(quote.amountPaise, 7000);
});
