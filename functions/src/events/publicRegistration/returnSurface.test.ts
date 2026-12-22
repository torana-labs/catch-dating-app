import assert from "node:assert/strict";
import test from "node:test";
import type {CallableRequest} from "firebase-functions/v2/https";
import {managePublicEventCheckoutHandler as handle} from "./callables";
import {processorFixture} from "./processorTestFixture";
import {uid, phone, eventId} from "./testFixture";
import {publicPaymentReturnUrl} from "./returnSurface";
import {
  PUBLIC_PAYMENT_COLLECTION,
  parsePublicPayment,
} from "../../domain/payments/publicEventPayments";
import {BRAND} from "../../shared/generated/brand";

// Only a checkout the guest app prepared returns to /app/booking, the one
// address that opens the app (#2955). The website and older app builds keep
// /booking.

const request = (data: unknown) =>
  ({data, auth: {uid, token: {phone_number: phone}}}) as
    CallableRequest<unknown>;

async function prepared(extra: Record<string, unknown> = {}) {
  const h = await processorFixture();
  const quoted = await handle(request({action: "quote", eventId}), h.deps);
  const prepare = {action: "prepare", eventId,
    requestId: "public_checkout_1", displayName: "Ada Guest",
    reviewedQuote: quoted.quote, inviteToken: null, ...extra};
  const first = await handle(request(prepare), h.deps);
  const paymentId = first.payment!.paymentId;
  const stored = () => parsePublicPayment(
    h.store.get(`${PUBLIC_PAYMENT_COLLECTION}/${paymentId}`), paymentId);
  return {...h, prepare, paymentId, stored};
}

const paymentId = `pp_${"a".repeat(32)}`;

test("the return address names the app only for the app's checkout", () => {
  const origin = BRAND.web.origin;
  assert.equal(publicPaymentReturnUrl({eventId: "event-1"}, paymentId),
    `${origin}/booking/event-1?payment=${paymentId}`);
  assert.equal(
    publicPaymentReturnUrl({eventId: "event-1", returnSurface: "app"},
      paymentId),
    `${origin}/app/booking/event-1?payment=${paymentId}`);
  assert.equal(
    publicPaymentReturnUrl({eventId: "a b", returnSurface: "app"}, paymentId),
    `${origin}/app/booking/a%20b?payment=${paymentId}`);
});

test("a website checkout keeps the website's booking address", async () => {
  const h = await prepared();
  assert.equal(h.stored().returnSurface, undefined);
  assert.equal(publicPaymentReturnUrl(h.stored(), h.paymentId),
    `${BRAND.web.origin}/booking/${eventId}?payment=${h.paymentId}`);
});

test("an app checkout is tagged, and a recovered order keeps the tag",
  async () => {
    const h = await prepared({returnSurface: "app"});
    assert.equal(h.stored().returnSurface, "app");
    // The runtime rebuilds the hosted page from the stored payment, so
    // recovery and a retried prepare return to the app's address too.
    assert.equal(publicPaymentReturnUrl(h.stored(), h.paymentId),
      `${BRAND.web.origin}/app/booking/${eventId}?payment=${h.paymentId}`);
    const replay = await handle(request(h.prepare), h.deps);
    assert.equal(replay.payment?.paymentId, h.paymentId);
    assert.equal(h.stored().returnSurface, "app");
    assert.equal(h.calls.orders, 1);
  });

test("a request id reused with another surface is refused", async () => {
  const h = await prepared({returnSurface: "app"});
  const website: Record<string, unknown> = {...h.prepare};
  delete website.returnSurface;
  await assert.rejects(handle(request(website), h.deps),
    /Checkout request was reused/u);
  assert.equal(h.stored().returnSurface, "app");
});

test("only the app surface is accepted", async () => {
  const h = await processorFixture();
  const quoted = await handle(request({action: "quote", eventId}), h.deps);
  for (const returnSurface of ["web", "", null]) {
    await assert.rejects(handle(request({action: "prepare", eventId,
      requestId: "public_checkout_2", displayName: "Ada Guest",
      reviewedQuote: quoted.quote, inviteToken: null, returnSurface}),
    h.deps));
  }
  assert.equal(h.calls.orders, 0);
});
