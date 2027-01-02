import assert from "node:assert/strict";
import {createHash} from "node:crypto";
import test, {after, before} from "node:test";
import {deleteApp, initializeApp, type App} from "firebase-admin/app";
import {Timestamp} from "firebase-admin/firestore";
import {HttpsError, type CallableRequest} from
  "firebase-functions/v2/https";
import type {PaymentDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {getEmulatorFirestore} from
  "../../platform/testing/emulatorFirestore";
import {accountDeletionContextSteps} from
  "../../entries/safety/wiring/accountDeletion";
import {deriveEventSeatPolicy} from "../events/eventSeatPolicy";
import {capturedFixture as capturedOfferFixture} from
  "../forms/offerPayments/offerPaymentTestFixture";
import {cancelPaidOfferForCancelledEvent} from
  "../forms/offerPayments/offerPaymentCancellation";
import {processLegacyCancellationRefund} from
  "../payments/legacyRefunds/processor";
import {PROVIDER_CAPABILITIES} from "../payments/providerPort";
import {publicPaymentLedger} from "../payments/publicEventPayments";
import {razorpayOwnershipNotes, resolveRazorpayOrderOwnership} from
  "../payments/razorpayOrderOwnership";
import {guestRequest} from "../safety/accountActionBookings";
import {requestAccountDeletionHandler, type AccountDeletionDeps} from
  "../safety/accountDeletion";
import {cancelBookingsBeforeDeletion, type DeletionBookingDeps,
  UNFINISHED_PAYMENT_MESSAGE} from "./accountDeletionBookings";
import {recordDuplicatePaymentRefund} from "./duplicatePayments";
import {pastDeletionRefunds, startPastDeletionRefund,
  type PastDeletionRefund} from "./pastDeletionRefunds";
import {LegacyRefundReviewRequired} from "../payments/legacyRefunds/errors";
import {cancelEventSignUpHandler} from "./cancelEventSignUp";
import {registerPublicEventHandler} from "./eventAttendees";
import {cancelPaidEventAdmission} from
  "./eventCheckout/eventPaymentCancellation";
import {leaveEventWaitlistHandler} from "./joinEventWaitlist";
import {readPublicPaidAdmission} from
  "./publicRegistration/admissionProof";
import {PublicPaymentProcessor} from "./publicRegistration/paymentProcessor";
import {eventId, now, org, phone, publicCapturedFixture, publicFixture, uid}
  from "./publicRegistration/testFixture";
import {Store} from "./seatAuthority/seatTestFixture";
import {seatVerifiedPhoneProofId} from "./seatIdentityAuthority";

// Deletes an account through the deployed steps on a real Firestore. Only
// Auth, Storage, the payment services and the clock are stood in for. The
// event starts at 100,000,000 and its full refund ends a day earlier.

const emulator = process.env.FIRESTORE_EMULATOR_HOST;
const projectId = "demo-catch-deletion-bookings";
const tooLate = 99_000_000;
let app: App;
let db: FirebaseFirestore.Firestore;

before(() => {
  if (!emulator) return;
  app = initializeApp({projectId}, `deletion-bookings-${Date.now()}`);
  db = getEmulatorFirestore(app);
});
after(async () => {
  if (app) await deleteApp(app);
});

const person = {name: "Ada Guest", gender: "woman",
  interestedInGenders: ["man"], phoneNumber: phone};

async function start(store: Store) {
  await fetch(`http://${emulator}/emulator/v1/projects/${projectId}` +
    "/databases/(default)/documents", {method: "DELETE"});
  store.put(`users/${uid}`, person);
  const batch = db.batch();
  for (const [path, value] of store.rows) {
    // The in-memory store keeps "a.b" updates as one key; they are counts.
    for (const key of Object.keys(value)) {
      if (key.includes(".")) delete value[key];
    }
    batch.set(db.doc(path), value, {merge: true});
  }
  await batch.commit();
}

const read = async (path: string) => (await db.doc(path).get()).data();
const paymentOf = (id: string) => read(`guestPayments/${id}`);

/** One person deleting their account; every call is one tap on Delete. */
function deletion(options: {at?: number;
  deps?: Partial<DeletionBookingDeps>;
  /** Runs between the two passes, as a booking made meanwhile would. */
  meanwhile?: () => Promise<unknown>;
  /** The deletion people had before it cancelled their bookings. */
  asBefore?: boolean} = {}) {
  const at = options.at ?? now + 30;
  const deletedAuthUsers: string[] = [];
  const noLimit = async () => undefined;
  const bookings: DeletionBookingDeps = {
    cancelSignUp: (account, id) => cancelEventSignUpHandler(
      guestRequest(account, id), {
        firestore: () => db, checkRateLimit: noLimit, nowMillis: () => at,
        loadCurrentAuthPhone: async () => null,
        authorizeRazorpayRefund: async (payment) => ownership(payment),
        // The answer never comes: only the saved refund can finish it.
        processRefund: async () => {
          throw new Error("Lost refund response");
        }}),
    leaveWaitlist: (account, id) => leaveEventWaitlistHandler(
      guestRequest(account, id), {firestore: () => db,
        checkRateLimit: noLimit, resolveInviteAttribution: async () => null}),
    cancelPaidAdmission: {
      publicEvent: (input) => cancelPaidEventAdmission({...input,
        ledger: publicPaymentLedger, readAdmission: readPublicPaidAdmission}),
      offer: cancelPaidOfferForCancelledEvent,
    },
    ...options.deps,
  };
  let passes = 0;
  const deps = {
    auth: () => ({deleteUser: async (account: string) => {
      deletedAuthUsers.push(account);
    }}),
    firestore: () => db,
    storageBucket: () => ({file: () => ({delete: noLimit})}),
    serverTimestamp: () => Timestamp.fromMillis(at),
    contextSteps: {...accountDeletionContextSteps,
      endHostMemberships: noLimit,
      cancelUpcomingBookings: async (params: {
        db: FirebaseFirestore.Firestore; uid: string}) => {
        if (options.asBefore) return;
        if (++passes === 2) await options.meanwhile?.();
        await cancelBookingsBeforeDeletion({...params, nowMillis: at},
          bookings);
      }},
  } as unknown as AccountDeletionDeps;
  return {deletedAuthUsers, run: () => {
    passes = 0;
    return requestAccountDeletionHandler(
      {auth: {uid}} as CallableRequest<null>, deps);
  }};
}

function ownership(payment: PaymentDocument) {
  const runtimeProjectId = "catchdates-dev";
  const found = resolveRazorpayOrderOwnership({runtimeProjectId,
    order: {id: payment.orderId,
      notes: razorpayOwnershipNotes(runtimeProjectId)},
    frozenContexts: [payment.razorpayOwnership]});
  if (found.kind !== "owned") throw new Error("Expected owned order.");
  return {evidence: found.evidence, runtimeProjectId};
}

async function assertGone(job: {deletedAuthUsers: string[]}) {
  assert.deepEqual(job.deletedAuthUsers, [uid]);
  assert.equal((await read(`deletedUsers/${uid}`))?.status, "completed");
  assert.equal((await read(`users/${uid}`))?.name, "Deleted user");
}

async function assertUntouched(job: {deletedAuthUsers: string[]}) {
  assert.deepEqual(job.deletedAuthUsers, []);
  assert.equal(await read(`deletedUsers/${uid}`), undefined);
  assert.deepEqual(await read(`users/${uid}`), person);
}

/** A website booking paid to the organizer's own account. */
async function paidOnWebsite() {
  const h = await publicCapturedFixture();
  h.store.put(`users/${uid}`, person);
  Object.assign(h.event, {genderCounts: {woman: 1}});
  assert.equal(await h.finalize(), "admitted");
  return h;
}

/** A place booked in the app; `paid` adds the payment to us. */
async function bookedInApp(options: {paid?: boolean;
  status?: "signedUp" | "waitlisted" | "attended"} = {}) {
  const h = await publicFixture();
  const status = options.status ?? "signedUp";
  const seated = status !== "waitlisted";
  const key = `uid_${uid}`;
  Object.assign(h.event, {bookedCount: seated ? 1 : 0,
    waitlistedCount: seated ? 0 : 1, genderCounts: {woman: 1},
    checkedInCount: status === "attended" ? 1 : 0});
  h.store.put(`eventBookings/${eventId}_${uid}`, {eventId, organizerId: org,
    uid, status, genderAtSignup: "woman",
    paymentId: options.paid ? "pay_native" : null,
    createdAt: Timestamp.fromMillis(1), updatedAt: Timestamp.fromMillis(1)});
  h.store.alias("uid", uid, key);
  h.store.put("eventSeatVerifiedPhones/" +
    seatVerifiedPhoneProofId(eventId, uid), {eventId, organizerId: org, uid,
    phoneE164: null, migrationRevision: 1, state: "current"});
  if (seated) {
    Object.assign(h.store.get(`eventSeatLedgers/${eventId}`)!, {occupied: 1});
    h.store.put("eventSeatReservations/" + createHash("sha256")
      .update(`${eventId}\u001f${key}`).digest("hex"), {eventId,
      canonicalKey: key, identityRevision: 1, active: true, revision: 1,
      reservedAtMillis: 1, releasedAtMillis: null});
  }
  if (options.paid) {
    h.store.put("guestPayments/pay_native", {purpose: "booking", userId: uid,
      eventId, orderId: "order_native", paymentId: "pay_native",
      amount: 10000, currency: "INR", provider: "razorpay",
      razorpayOwnership: {projectId: "catchdates-dev", schema: "1"},
      status: "completed", signUpFailed: false,
      createdAt: Timestamp.fromMillis(1)});
  }
  return h;
}

/** The five-minute payment job, with nobody left to ask about the guest. */
function websiteRefundJob(paymentId: string, routing: ConstructorParameters<
  typeof PublicPaymentProcessor>[0]["routing"]) {
  const refundKeys: string[] = [];
  const paid = {id: "pay_one", orderId: "order_one", amount: 10000,
    currency: "INR", status: "captured" as const, captured: true,
    amountRefunded: 0};
  const unused = async () => {
    throw new Error("A refund never calls this.");
  };
  const processor = new PublicPaymentProcessor({db, paymentId, routing,
    now: () => now + 400_000,
    loadCurrentAuthUser: async () => {
      throw new Error("The account is gone.");
    },
    authority: {assertReady: unused, resolve: async () => ({
      accountId: "acc_platform", mode: "test", authorizationHandle: "key",
      checkoutKey: "key", expiresAtMillis: Number.MAX_SAFE_INTEGER})},
    provider: {capabilities: PROVIDER_CAPABILITIES.razorpay,
      createCheckout: unused, findCheckoutByReceipt: unused,
      fetchPayment: unused, capturePayment: unused, fetchRefund: unused,
      verifyReturn: () => false,
      fetchCheckout: async (_token, id) => ({id, amount: 10000,
        currency: "INR", status: "paid",
        receipt: (await paymentOf(paymentId))!.receipt}),
      listCheckoutPayments: async () => [paid],
      refundPayment: async (_token, input) => {
        refundKeys.push(input.idempotencyKey);
        return {id: "rfnd_one", paymentId: input.paymentId,
          amount: input.amount, currency: "INR", status: "processed"};
      }},
  });
  return {refundKeys, run: () => processor.reconcile()};
}

const emulated = (name: string, run: () => Promise<void>) =>
  test(name, {skip: !emulator}, run);

emulated("a website booking is refunded, also once the person is gone",
  async () => {
    const h = await paidOnWebsite();
    await start(h.store);
    const job = deletion();
    assert.deepEqual(await job.run(), {deleted: true});
    await assertGone(job);
    const saved = await paymentOf(h.paymentId);
    assert.equal(saved?.status, "refundPending");
    assert.equal(saved?.cancellation.reason, "guestCancelled");
    assert.equal(saved?.cancellation.refundAmountPaise, 10000);
    assert.equal((await read(`eventSeatLedgers/${eventId}`))?.occupied, 0);
    assert.equal((await read(`events/${eventId}`))?.bookedCount, 0);
    const row = await read(
      `eventAttendees/${saved?.cancellation.attendeeId}`);
    assert.equal(row?.status, "cancelled");
    assert.equal(row?.linkedUid, null);

    const refund = websiteRefundJob(h.paymentId, h.routing);
    await refund.run();
    await refund.run();
    assert.equal((await paymentOf(h.paymentId))?.status, "refunded");
    assert.equal(refund.refundKeys.length, 1);

    // A second tap after the answer got lost changes nothing.
    assert.deepEqual(await job.run(), {deleted: true});
    assert.equal((await paymentOf(h.paymentId))?.status, "refunded");
  });

emulated("too late under the event's rules means no refund", async () => {
  const h = await paidOnWebsite();
  await start(h.store);
  const job = deletion({at: tooLate});
  await job.run();
  await assertGone(job);
  const saved = await paymentOf(h.paymentId);
  assert.equal(saved?.status, "cancelled");
  assert.equal(saved?.cancellation.refundAmountPaise, 0);
  assert.equal((await read(`eventSeatLedgers/${eventId}`))?.occupied, 0);
});

emulated("a paid offer is refunded", async () => {
  const h = await capturedOfferFixture();
  assert.equal(await h.finalize(), "admitted");
  // This fixture's event starts at 5,000,000, inside the no-refund day.
  Object.assign(h.store.get(`guestPayments/${h.paymentId}`)!
    .cancellationPolicy as object, {refundDeadlineMillis: 4_000_000});
  await start(h.store as unknown as Store);
  const job = deletion();
  await job.run();
  await assertGone(job);
  assert.equal((await paymentOf(h.paymentId))?.status, "refundPending");
});

for (const at of [now + 30, tooLate]) {
  emulated(`a booking paid to us follows the same rules: ${at}`, async () => {
    const h = await bookedInApp({paid: true});
    await start(h.store);
    const job = deletion({at});
    await job.run();
    await assertGone(job);
    const refund = (await paymentOf("pay_native"))?.cancellationRefund;
    assert.equal(refund.targetAmountMinor, at === tooLate ? 0 : 10000);
    assert.equal(refund.state, at === tooLate ? "complete" : "pending");
    assert.equal((await read(`eventSeatLedgers/${eventId}`))?.occupied, 0);
    assert.equal((await read(`eventBookings/${eventId}_${uid}`))?.status,
      "deleted");

    // The five-minute job pays it back from the saved record alone.
    const keys: string[] = [];
    const pay = () => processLegacyCancellationRefund({db,
      paymentId: "pay_native", clock: () => at + 400_000, provider: {
        verifyPayment: async () => undefined,
        createRefund: async (intent, attempt) => {
          keys.push(attempt.idempotencyKey);
          return {id: "rfnd_one", paymentId: intent.providerPaymentId,
            amountMinor: attempt.amountMinor, currency: intent.currency,
            state: "processed"};
        },
        fetchRefund: async () => {
          throw new Error("The refund was already confirmed.");
        }}});
    await pay();
    await pay();
    const settled = await paymentOf("pay_native");
    assert.equal(keys.length, at === tooLate ? 0 : 1);
    assert.equal(settled?.status, at === tooLate ? "completed" : "refunded");
    assert.equal(settled?.userDeleted, true);
  });
}

emulated("free bookings and waitlist places are given up", async () => {
  for (const status of ["signedUp", "waitlisted"] as const) {
    const h = await bookedInApp({status});
    await start(h.store);
    const job = deletion();
    await job.run();
    await assertGone(job);
    const event = await read(`events/${eventId}`);
    assert.equal(event?.bookedCount, 0);
    assert.equal(event?.waitlistedCount, 0);
    assert.equal((await read(`eventSeatLedgers/${eventId}`))?.occupied, 0);
  }
});

emulated("a free website registration is given up", async () => {
  const h = await publicFixture();
  Object.assign(h.event, {publicRegistrationMode: "free", priceInPaise: 0});
  (h.event.eventPolicy as {pricing: object}).pricing = {basePriceInPaise: 0};
  const policy = deriveEventSeatPolicy(h.event);
  Object.assign(h.store.get(`eventSeatLedgers/${eventId}`)!, {
    policyHash: policy.policyHash, policyVersion: policy.policyVersion});
  await start(h.store);
  const registered = await registerPublicEventHandler({
    auth: {uid, token: {phone_number: phone}},
    data: {eventId, displayName: "Ada Guest"}} as unknown as CallableRequest<unknown>, {
    firestore: () => db, checkRateLimit: async () => undefined,
    timestamp: () => Timestamp.fromMillis(now)});
  assert.equal(registered.status, "registered");
  const job = deletion();
  await job.run();
  await assertGone(job);
  assert.equal((await read(`eventAttendees/${registered.attendeeId}`))
    ?.status, "cancelled");
  assert.equal((await read(`eventSeatLedgers/${eventId}`))?.occupied, 0);
});

emulated("an event that started, or where they are checked in, keeps its " +
  "payment", async () => {
  const over = await paidOnWebsite();
  await start(over.store);
  const job = deletion({at: 150_000_000});
  await job.run();
  await assertGone(job);
  assert.equal((await paymentOf(over.paymentId))?.status, "admitted");

  const here = await paidOnWebsite();
  const attendeeId = here.store.get(`guestPayments/${here.paymentId}`)!
    .attendeeId as string;
  here.store.get(`eventAttendees/${attendeeId}`)!.status = "checkedIn";
  here.store.get(`eventBookings/${eventId}_${uid}`)!.status = "attended";
  here.store.get(`events/${eventId}`)!.checkedInCount = 1;
  await start(here.store);
  const arrived = deletion();
  await arrived.run();
  await assertGone(arrived);
  assert.equal((await paymentOf(here.paymentId))?.status, "admitted");
});

emulated("a paid website booking of an event the host canceled no longer " +
  "keeps the account forever", async () => {
  const h = await paidOnWebsite();
  h.store.get(`events/${eventId}`)!.status = "cancelled";
  await start(h.store);
  const job = deletion({at: tooLate});
  await job.run();
  await assertGone(job);
  const saved = await paymentOf(h.paymentId);
  assert.equal(saved?.status, "refundPending");
  assert.equal(saved?.cancellation.reason, "eventCancelled");
  assert.equal(saved?.cancellation.refundAmountPaise, 10000);
});

emulated("an unfinished payment stops the deletion before anything changes",
  async () => {
    const h = await publicFixture();
    await h.reserve();
    await start(h.store);
    const job = deletion();
    await assert.rejects(job.run(), (error) =>
      error instanceof HttpsError && error.code === "failed-precondition" &&
      error.message === UNFINISHED_PAYMENT_MESSAGE);
    await assertUntouched(job);
    assert.equal((await read(`eventSeatLedgers/${eventId}`))?.checkoutHeld,
      1);
  });

emulated("a booking that can't be canceled keeps the account until it can",
  async () => {
    const h = await paidOnWebsite();
    await start(h.store);
    await db.doc(`guestPayments/${h.paymentId}`)
      .update({status: "reviewRequired"});
    const job = deletion();
    await assert.rejects(job.run(), (error) => error instanceof HttpsError &&
      error.code === "failed-precondition" &&
      /^We couldn’t cancel your booking for “Sunday Run”/u
        .test(error.message));
    await assertUntouched(job);
    assert.equal((await read(`eventBookings/${eventId}_${uid}`))?.status,
      "signedUp");

    await db.doc(`guestPayments/${h.paymentId}`).update({status: "admitted"});
    await job.run();
    await assertGone(job);
    assert.equal((await paymentOf(h.paymentId))?.status, "refundPending");
  });

emulated("a booking only staff can cancel reaches them by itself",
  async () => {
    const h = await bookedInApp({paid: true});
    h.store.put("guestPayments/pay_second", {
      ...h.store.get("guestPayments/pay_native")!, paymentId: "pay_second",
      orderId: "order_second"});
    await start(h.store);
    const job = deletion();
    await assert.rejects(job.run(), /couldn’t cancel your booking/u);
    await assertUntouched(job);
    const blocked = now + 30;
    for (const id of ["pay_native", "pay_second"]) {
      assert.equal((await paymentOf(id))?.deletionBlockedAtMillis, blocked);
    }
    // Trying again keeps the day it began.
    await assert.rejects(deletion({at: blocked + 5}).run(), HttpsError);
    assert.equal((await paymentOf("pay_native"))?.deletionBlockedAtMillis,
      blocked);

    // Only the extra payment can be recorded as given back, and only once.
    await assert.rejects(recordDuplicatePaymentRefund(db, "pay_native",
      blocked + 6), /has changed/u);
    assert.equal(await recordDuplicatePaymentRefund(db, "pay_second",
      blocked + 6), "refunded");
    await assert.rejects(recordDuplicatePaymentRefund(db, "pay_second",
      blocked + 7), /has changed/u);
    await assert.rejects(recordDuplicatePaymentRefund(db, "pay_native",
      blocked + 7), /has changed/u);
    assert.equal((await paymentOf("pay_second"))?.cancellationRefund,
      undefined);
    assert.equal((await paymentOf("pay_native"))?.deletionBlockedAtMillis,
      undefined);
    await job.run();
    await assertGone(job);
    assert.equal((await paymentOf("pay_native"))?.cancellationRefund.state,
      "pending");
  });

emulated("a cancellation whose answer is lost is refunded once", async () => {
  const h = await paidOnWebsite();
  await start(h.store);
  const lost = deletion({deps: {cancelPaidAdmission: {
    offer: cancelPaidOfferForCancelledEvent,
    publicEvent: async (input) => {
      await cancelPaidEventAdmission({...input, ledger: publicPaymentLedger,
        readAdmission: readPublicPaidAdmission});
      throw new Error("Lost commit answer");
    }}}});
  await assert.rejects(lost.run(), /couldn’t cancel your booking/u);
  await assertUntouched(lost);
  const first = await paymentOf(h.paymentId);
  const job = deletion();
  await job.run();
  await assertGone(job);
  assert.deepEqual((await paymentOf(h.paymentId))?.cancellation,
    first?.cancellation);
});

emulated("a booking made while the deletion starts is canceled too",
  async () => {
    const booked = await paidOnWebsite();
    await start((await publicFixture()).store);
    const job = deletion({meanwhile: async () => {
      for (const [path, value] of booked.store.rows) {
        await db.doc(path).set(value, {merge: true});
      }
    }});
    await job.run();
    await assertGone(job);
    assert.equal((await paymentOf(booked.paymentId))?.status,
      "refundPending");
  });

// People whose account was deleted before all this keep a paid booking. Staff
// see what is owed and start each refund.

const owed = () => pastDeletionRefunds(db);
const send = (refund: PastDeletionRefund, at = now + 500) =>
  startPastDeletionRefund({db, refund, nowMillis: at}, {
    authorizeRazorpayRefund: async (payment) => ownership(payment),
    cancelPaidAdmission: {
      publicEvent: (input) => cancelPaidEventAdmission({...input,
        ledger: publicPaymentLedger, readAdmission: readPublicPaidAdmission}),
      offer: cancelPaidOfferForCancelledEvent,
    }});
const longAfter = tooLate + 10 * 86_400_000;

emulated("a past deletion is refunded once, by the rules of that day",
  async () => {
    const h = await bookedInApp({paid: true});
    await start(h.store);
    await deletion({asBefore: true}).run();
    const before = await paymentOf("pay_native");
    assert.equal(before?.cancellationRefund, undefined);

    const [refund, ...others] = await owed();
    assert.deepEqual(others, []);
    assert.equal(refund.refundMinor, 10000);
    assert.equal(refund.deletedAtMillis, now + 30);
    assert.equal(refund.unclear, false);
    // Looking moves nothing.
    assert.deepEqual(await paymentOf("pay_native"), before);

    // Two people press at once, long after the event has been.
    const presses = await Promise.allSettled([send(refund, longAfter),
      send(refund, longAfter)]);
    assert.deepEqual(presses.map(({status}) => status).sort(),
      ["fulfilled", "rejected"]);
    const saved = (await paymentOf("pay_native"))?.cancellationRefund;
    assert.equal(saved.state, "pending");
    assert.equal(saved.targetAmountMinor, 10000);
    assert.deepEqual(await owed(), []);
    await assert.rejects(send(refund), /This refund has changed/u);
    assert.deepEqual((await paymentOf("pay_native"))?.cancellationRefund,
      saved);
  });

emulated("a past deletion gives up a paid website booking once", async () => {
  const h = await paidOnWebsite();
  await start(h.store);
  await deletion({asBefore: true}).run();
  const [refund] = await owed();
  assert.equal(refund.source, "publicEvent");
  assert.equal(refund.unclear, false);
  const occupied = (await read(`eventSeatLedgers/${eventId}`))?.occupied;
  await send(refund, longAfter);
  const saved = await paymentOf(h.paymentId);
  assert.equal(saved?.status, "refundPending");
  assert.equal(saved?.cancellation.refundAmountPaise, refund.refundMinor);
  assert.equal((await read(`eventSeatLedgers/${eventId}`))?.occupied,
    occupied - 1);
  await assert.rejects(send(refund), /This refund has changed/u);
  assert.deepEqual(await owed(), []);
  assert.deepEqual(await paymentOf(h.paymentId), saved);

  const job = websiteRefundJob(h.paymentId, saved?.routing);
  await job.run();
  await job.run();
  assert.equal(job.refundKeys.length, 1);
  assert.equal((await paymentOf(h.paymentId))?.status, "refunded");
});

emulated("a past deletion gives up a paid offer once", async () => {
  const h = await capturedOfferFixture();
  assert.equal(await h.finalize(), "admitted");
  Object.assign(h.store.get(`guestPayments/${h.paymentId}`)!
    .cancellationPolicy as object, {refundDeadlineMillis: 4_000_000});
  await start(h.store as unknown as Store);
  await deletion({asBefore: true}).run();
  const [refund] = await owed();
  assert.equal(refund.source, "offer");
  assert.equal(refund.unclear, false);
  await send(refund, longAfter);
  const saved = await paymentOf(h.paymentId);
  assert.equal(saved?.status, "refundPending");
  assert.equal(saved?.cancellation.refundAmountPaise, refund.refundMinor);
  await assert.rejects(send(refund), /This refund has changed/u);
  assert.deepEqual(await owed(), []);
});

emulated("a past deletion owes nothing for these bookings", async () => {
  const cases: [string, () => Promise<{store: Store}>, number?,
    (() => Promise<unknown>)?][] = [
      ["too late under the rules", () => bookedInApp({paid: true}), tooLate],
      ["free", () => bookedInApp()],
      // The refund job for cancelled events finds this one by itself.
      ["the host canceled the event", () => bookedInApp({paid: true}), now + 30,
        () => db.doc(`events/${eventId}`).update({status: "cancelled"})],
      ["the host canceled a website event", paidOnWebsite, now + 30,
        () => db.doc(`events/${eventId}`).update({status: "cancelled"})],
      ["already refunded", () => bookedInApp({paid: true}), now + 30,
        () => db.doc("guestPayments/pay_native").update({status: "refunded"})],
    ];
  for (const [name, booked, at, then] of cases) {
    await start((await booked()).store);
    await deletion({asBefore: true, ...(at ? {at} : {})}).run();
    await then?.();
    assert.deepEqual(await owed(), [], name);
  }
});

emulated("a past deletion by staff counts from its own record", async () => {
  // Staff run the same deletion. Its record alone says when it was.
  await start((await bookedInApp({paid: true})).store);
  await deletion({asBefore: true}).run();
  const {userDeletedAt, ...payment} = (await paymentOf("pay_native"))!;
  assert.ok(userDeletedAt);
  await db.doc("guestPayments/pay_native").set(payment);
  assert.deepEqual((await owed()).map(({deletedAtMillis, refundMinor}) =>
    [deletedAtMillis, refundMinor]), [[now + 30, 10000]]);
  await send((await owed())[0]);
  assert.deepEqual(await owed(), []);
});

emulated("a past booking without readable terms needs a look", async () => {
  await start((await bookedInApp({paid: true})).store);
  await deletion({asBefore: true}).run();
  await db.doc(`events/${eventId}`).update({eventPolicy: null});
  assert.equal((await owed())[0].unclear, true);
  await db.doc(`events/${eventId}`).delete();
  assert.equal((await owed())[0].unclear, true);
});

emulated("a past booking that was paid twice needs a look", async () => {
  const h = await bookedInApp({paid: true});
  h.store.put("guestPayments/pay_second", {
    ...h.store.get("guestPayments/pay_native")!, paymentId: "pay_second",
    orderId: "order_second"});
  await start(h.store);
  await deletion({asBefore: true}).run();
  assert.deepEqual((await owed()).map(({paymentId, unclear}) =>
    [paymentId, unclear]).sort(), [["pay_native", false],
    ["pay_second", true]]);
});

emulated("the new deletion leaves nothing for staff to refund", async () => {
  await start((await bookedInApp({paid: true})).store);
  await deletion().run();
  assert.deepEqual(await owed(), []);
});

emulated("a past deletion whose booking was taken over needs a look",
  async () => {
    const h = await paidOnWebsite();
    await start(h.store);
    await deletion({asBefore: true}).run();
    const row = (await db.collection("eventAttendees").get()).docs[0];
    await row.ref.update({linkedUid: "same-phone-again"});
    const [refund] = await owed();
    assert.equal(refund.unclear, true);
    await assert.rejects(send(refund), /This refund has changed/u);
    assert.equal((await paymentOf(h.paymentId))?.status, "admitted");
  });

emulated("a refund the provider made meanwhile is not made again",
  async () => {
    await start((await bookedInApp({paid: true})).store);
    await deletion({asBefore: true}).run();
    await send((await owed())[0]);
    let created = 0;
    await assert.rejects(processLegacyCancellationRefund({db,
      paymentId: "pay_native", clock: () => now + 400_000, provider: {
        verifyPayment: async () => undefined,
        // The provider counts what was paid back and refuses a second one.
        createRefund: async () => {
          created++;
          throw new LegacyRefundReviewRequired("Already refunded");
        },
        fetchRefund: async () => {
          throw new Error("There is no refund to read.");
        }}}), LegacyRefundReviewRequired);
    assert.equal(created, 1);
    assert.equal((await paymentOf("pay_native"))?.cancellationRefund.state,
      "reviewRequired");
    assert.deepEqual(await owed(), []);
  });
