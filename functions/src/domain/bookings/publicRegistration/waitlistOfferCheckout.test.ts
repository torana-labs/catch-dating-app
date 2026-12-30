import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {managePublicEventCheckoutHandler as handle} from "./callables";
import {processorFixture} from "./processorTestFixture";
import {reservePublicPayment} from "./reservation";
import {uid, phone, eventId, now, org} from "./testFixture";
import {deriveEventSeatPolicy} from "../../events/eventSeatPolicy";
import {rosterWithReservedWaitlistOffersInTransaction} from "../../events/eventPolicy";
import {
  PUBLIC_PAYMENT_COLLECTION,
  parsePublicPayment,
} from "../../payments/publicEventPayments";
import {seededRecord} from
  "../../../platform/testing/storedRecord";

const cohort = "womenInterestedInMen";
const offerExpiresAt = now + 60 * 60 * 1000;
/** A second guest on the same event, with no offer of their own. */
const walkIn = {uid: "walkInGuest", phone: "+919000000002"};
/** Another waitlisted guest whose live offer holds the last seat. */
const rival = "rivalGuest";

const request = (data: unknown) =>
  ({
    data,
    auth: {uid, token: {phone_number: phone}},
  }) as CallableRequest<unknown>;

type OfferState = "accepted" | "active" | "expired" | "declined";

/** Puts a waitlisted booking, its offer and the offer's private cohort. */
function putOffer(
  h: Pick<Awaited<ReturnType<typeof processorFixture>>, "store">,
  guest: string,
  state: OfferState,
) {
  const expiresAt = Timestamp.fromMillis(state === "expired" ? now :
    offerExpiresAt);
  const offerStatus = state === "expired" ? "accepted" : state;
  h.store.put(`eventBookings/${eventId}_${guest}`, seededRecord(`eventBookings/${eventId}_${guest}`, {
    eventId, uid: guest, organizerId: org, status: "waitlisted",
    waitlistOfferStatus: offerStatus,
    waitlistOfferExpiresAt: expiresAt,
    waitlistOfferId: `${eventId}_${guest}`,
  }));
  h.store.put(`eventWaitlistOffers/${eventId}_${guest}`, seededRecord(`eventWaitlistOffers/${eventId}_${guest}`, {
    eventId, uid: guest, organizerId: org, status: offerStatus,
    source: "host", expiresAt, offeredAt: Timestamp.fromMillis(now - 100),
  }));
  h.store.put(`eventBookingPrivateFacts/${eventId}_${guest}`, seededRecord(`eventBookingPrivateFacts/${eventId}_${guest}`, {
    eventId, uid: guest, cohortAtOffer: cohort,
  }));
}

/**
 * A two-place event with one place booked. The other place is held by a
 * waitlist offer, so the event reads as full to anyone that offer is not for.
 * @param {OfferState | null} state The calling guest's offer, if any.
 */
async function waitlistFixture(state: OfferState | null) {
  const h = await processorFixture();
  h.store.get(`eventSeatLedgers/${eventId}`)!.occupied = 1;
  Object.assign(h.store.get(`events/${eventId}`)!, {
    bookedCount: 1,
    waitlistedCount: 1,
    waitlistedCohortCounts: {[cohort]: 1},
    cohortCounts: {[cohort]: 1},
  });
  h.store.put(`users/${uid}`, seededRecord(`users/${uid}`, {uid, name: "Ada Guest", gender: "woman",
    interestedInGenders: ["man"]}));
  if (state) putOffer(h, uid, state);
  else putOffer(h, rival, "active");
  const quote = () => handle(request({action: "quote", eventId}), h.deps);
  const prepare = async (requestId = "waitlist_checkout_1") => handle(
    request({
      action: "prepare",
      eventId,
      requestId,
      displayName: "Ada Guest",
      reviewedQuote: (await quote()).quote,
      inviteToken: null,
    }),
    h.deps,
  );
  const reserveWalkIn = async () => reservePublicPayment({
    db: h.store.db(),
    eventId,
    uid: walkIn.uid,
    phoneE164: walkIn.phone,
    requestId: "walk_in_request",
    displayName: "Bea Walker",
    reviewedQuote: (await quote()).quote!,
    routing: h.routing,
    inviteLinkId: null,
    nowMillis: () => now + 20,
    loadCurrentAuthUser: async () => ({uid: walkIn.uid,
      phoneNumber: walkIn.phone}),
  });
  /** Places the seat authority and every live offer account for. */
  const reservedPlaces = () => h.store.runTransaction(async (tx) => {
    const ledger = h.store.get(`eventSeatLedgers/${eventId}`)!;
    return (await rosterWithReservedWaitlistOffersInTransaction(tx,
      h.store.db(), eventId, {bookedCountsByCohort: {},
        waitlistedCountsByCohort: {},
        totalBooked: (ledger.occupied as number) +
          ((ledger.checkoutHeld as number | undefined) ?? 0)},
      {nowMillis: now + 20})).totalBooked;
  });
  return {...h, quote, prepare, reserveWalkIn, reservedPlaces};
}

/** The event's own admission rules, to change one of. */
const admission = (event: Record<string, unknown>) =>
  (event.eventPolicy as {admission: object}).admission;

/** Pays the prepared checkout and returns the capture's result. */
async function pay(h: Awaited<ReturnType<typeof waitlistFixture>>,
  paymentId: string) {
  h.observe({captured: false, status: "authorized"});
  return handle(request({
    action: "status",
    paymentId,
    callback: {paymentId: "pay_one", signature: "b".repeat(64)},
  }), h.deps);
}

test("an accepted offer pays for its own seat on a full event", async () => {
  const h = await waitlistFixture("accepted");
  assert.equal(await h.reservedPlaces(), 2);
  const quoted = await h.quote();
  assert.equal(quoted.quote?.amountPaise, 10000);
  const prepared = await h.prepare();
  assert.equal(prepared.payment?.status, "checkoutReady");
  assert.equal(h.store.get(`eventSeatLedgers/${eventId}`)?.checkoutHeld, 1);
  const admitted = await pay(h, prepared.payment!.paymentId);
  assert.equal(admitted.payment?.status, "admitted");
  assert.equal(admitted.admission?.status, "registered");
  const ledger = h.store.get(`eventSeatLedgers/${eventId}`)!;
  assert.equal(ledger.occupied, 2);
  assert.equal(ledger.checkoutHeld, 0);
});

test("admission settles the offer the way the app's paid booking does",
  async () => {
    const h = await waitlistFixture("accepted");
    const prepared = await h.prepare();
    await pay(h, prepared.payment!.paymentId);
    const booking = h.store.get(`eventBookings/${eventId}_${uid}`)!;
    assert.equal(booking.status, "signedUp");
    assert.equal(booking.paymentId, prepared.payment!.paymentId);
    // The booking is no longer waitlisted, so the offer reserves nothing.
    assert.equal(booking.waitlistOfferStatus, "accepted");
    assert.equal(
      h.store.get(`eventWaitlistOffers/${eventId}_${uid}`)?.status,
      "accepted",
    );
    assert.equal(await h.reservedPlaces(), 2);
    const event = h.store.get(`events/${eventId}`)!;
    assert.equal(event.bookedCount, 2);
    // The waitlist count is a server increment; the cohort map is exact.
    assert.deepEqual(
      h.store.get(`eventCohortCounts/${eventId}`)?.waitlistedCohortCounts,
      {[cohort]: 0},
    );
    // A paid replay finds the admission rather than a second seat.
    const replay = await h.prepare("waitlist_checkout_2");
    assert.equal(replay.admission?.status, "registered");
    assert.equal(h.store.get(`eventSeatLedgers/${eventId}`)?.occupied, 2);
  });

test("no other guest can take the offered seat", async () => {
  const h = await waitlistFixture("accepted");
  await assert.rejects(h.reserveWalkIn(), /This event is now full/u);
  const prepared = await h.prepare();
  // While the offer's own checkout holds the seat, it is still taken.
  assert.ok(await h.reservedPlaces() >= 2);
  await assert.rejects(h.reserveWalkIn(), /This event is now full/u);
  await pay(h, prepared.payment!.paymentId);
  await assert.rejects(h.reserveWalkIn(), /This event is now full/u);
  const ledger = h.store.get(`eventSeatLedgers/${eventId}`)!;
  assert.equal(ledger.occupied, 2);
  assert.ok((ledger.occupied as number) <= (ledger.capacity as number));
  assert.equal(
    [...h.store.rows.keys()].filter((key) =>
      key.startsWith(`${PUBLIC_PAYMENT_COLLECTION}/`)).length,
    1,
  );
});

test("a guest without an offer is still refused on the full event",
  async () => {
    const h = await waitlistFixture(null);
    await assert.rejects(h.prepare(), /This event is now full/u);
    assert.equal(
      h.store.get(`eventSeatLedgers/${eventId}`)?.checkoutHeld ?? 0, 0);
    assert.equal(h.calls.orders, 0);
  });

test("an offer not yet accepted does not admit through checkout",
  async () => {
    const h = await waitlistFixture("active");
    await assert.rejects(h.prepare(), /This event is now full/u);
    assert.equal(h.calls.orders, 0);
  });

for (const state of ["expired", "declined"] as const) {
  test(`an offer that was ${state} gives no access`, async () => {
    const h = await waitlistFixture(state);
    // Another guest's live offer now holds the last place.
    putOffer(h, rival, "active");
    await assert.rejects(h.prepare(), /This event is now full/u);
    // Nor does it skip the organizer's followers-first window.
    h.store.get(`events/${eventId}`)!.followersFirstUntilMs = 50_000_000;
    await assert.rejects(h.quote(), (error: {details?: unknown}) => {
      assert.equal((error.details as {reason?: string})?.reason,
        "followersFirst");
      return true;
    });
    assert.equal(h.calls.orders, 0);
    assert.equal(h.store.get(`eventBookings/${eventId}_${uid}`)?.status,
      "waitlisted");
  });
}

test("an accepted offer skips the followers-first window", async () => {
  const h = await waitlistFixture("accepted");
  h.store.get(`events/${eventId}`)!.followersFirstUntilMs = 50_000_000;
  const prepared = await h.prepare();
  assert.equal(prepared.payment?.status, "checkoutReady");
});

test("an accepted offer stands in for review, not for membership",
  async () => {
    for (const state of ["accepted", null] as const) {
      const h = await waitlistFixture(state);
      const event = h.store.get(`events/${eventId}`)!;
      Object.assign(event, {eventPolicy: {
        ...(event.eventPolicy as object),
        admission: {...admission(event), format: "manualApproval",
          manualApprovalRequired: true, approvedMembersSkipReview: true},
      }});
      const policy = deriveEventSeatPolicy(event);
      Object.assign(h.store.get(`eventSeatLedgers/${eventId}`)!, {
        policyVersion: policy.policyVersion,
        policyHash: policy.policyHash,
      });
      if (state === null) {
        await assert.rejects(h.quote(), /reviews its guests/u);
        continue;
      }
      const prepared = await h.prepare();
      assert.equal(prepared.payment?.status, "checkoutReady");
      // The guest is shown the provider checkout, not a dead end.
      assert.ok(prepared.payment?.checkout);
      const admitted = await pay(h, prepared.payment!.paymentId);
      assert.equal(admitted.payment?.status, "admitted");
      const payment = parsePublicPayment(h.store.get(
        `${PUBLIC_PAYMENT_COLLECTION}/${prepared.payment!.paymentId}`),
      prepared.payment!.paymentId);
      assert.equal(payment.status, "admitted");
      // Members-only stays a membership gate an offer cannot open.
      const membersOnly = await waitlistFixture("accepted");
      const gated = membersOnly.store.get(`events/${eventId}`)!;
      Object.assign(gated, {eventPolicy: {
        ...(gated.eventPolicy as object),
        admission: {...admission(gated), format: "membersOnly",
          membershipRequired: true},
      }});
      await assert.rejects(membersOnly.quote());
    }
  });
