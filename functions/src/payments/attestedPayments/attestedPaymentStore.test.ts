import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {FakeDocRef, FakeFirestore} from
  "../../shared/testing/programFirestore";
import {billablePaymentsByOrganizer} from "../../money/billSources";
import {openIssues} from "../../money/paymentIssues";
import {readHostSaleView, salePurposes} from
  "../../hostReadModels/saleViewStore";
import {guestPaymentReceiptInput} from
  "../../messaging/guestReceipts/guestPaymentInput";
import {
  ATTESTED_GUEST_PAYMENT_PURPOSE, GUEST_PAYMENT_PURPOSES, GUEST_PAYMENTS,
} from "../guestPayments";
import {
  type AttestedPayment, pendingAttestedPayment,
} from "./attestedPayment";
import {
  createAttestedPaymentIfAbsent, decideStoredAttestedPayment,
  readAttestedPayment,
} from "./attestedPaymentStore";

const nowMillis = Date.UTC(2026, 11, 20, 9, 0);
const now = Timestamp.fromMillis(nowMillis);
const later = Timestamp.fromMillis(nowMillis + 60 * 60_000);

function pending(overrides: {offerId?: string; organizerId?: string} = {}):
  {paymentId: string; payment: AttestedPayment} {
  return pendingAttestedPayment({offerId: overrides.offerId ??
    "offer-lakeside-1", generation: 2,
  organizerId: overrides.organizerId ?? "org-riverside",
  eventId: "event-sunrise-5k", contactId: "contact-asha",
  responseId: null, countryIsoCode: "IN", method: "localTransfer",
  rail: "upi", reference: {kind: "transfer", value: "412345678901"},
  amountMinor: 50_000, currency: "INR", termsRevision: 3,
  termsHash: "c".repeat(64), recordedByUid: "guest-asha", note: null}, now);
}

const asDb = (db: FakeFirestore) =>
  db as unknown as FirebaseFirestore.Firestore;
const refusal = (code: string) => (error: unknown) =>
  (error as {code?: string}).code === code;

test("creating twice stores one record and returns the first", async () => {
  const db = new FakeFirestore({});
  const {paymentId, payment} = pending();
  const first = await createAttestedPaymentIfAbsent(asDb(db), paymentId,
    payment);
  assert.equal(first.created, true);
  const retried = await createAttestedPaymentIfAbsent(asDb(db), paymentId,
    {...payment, amountMinor: 60_000, note: "retried"});
  assert.equal(retried.created, false);
  assert.equal(retried.payment.amountMinor, 50_000);
  assert.equal(retried.payment.note, null);
  assert.equal([...db.docs.keys()].length, 1);
  assert.equal(db.getDoc(`${GUEST_PAYMENTS}/${paymentId}`)?.amountMinor,
    50_000);
  const read = await readAttestedPayment(asDb(db), paymentId);
  assert.equal(read?.status, "pending");
  assert.equal(await readAttestedPayment(asDb(db), "ap_missing"), null);
});

test("a record is refused under an id it does not own", async () => {
  const db = new FakeFirestore({});
  const {paymentId, payment} = pending();
  const other = pending({offerId: "offer-lakeside-9"});
  await assert.rejects(createAttestedPaymentIfAbsent(asDb(db),
    other.paymentId, payment), refusal("failed-precondition"));
  await assert.rejects(createAttestedPaymentIfAbsent(asDb(db), paymentId,
    {...payment, status: "received", attestedByUid: "host-meera",
      attestedAtMillis: nowMillis}), refusal("failed-precondition"));
  await createAttestedPaymentIfAbsent(asDb(db), paymentId, payment);
  await assert.rejects(createAttestedPaymentIfAbsent(asDb(db), paymentId,
    pending({organizerId: "org-hillside"}).payment),
  refusal("failed-precondition"));
  // A document under the id that is not an attested record is never read
  // as one.
  db.setDoc(`${GUEST_PAYMENTS}/${paymentId}`,
    {...payment, purpose: "offer"});
  await assert.rejects(readAttestedPayment(asDb(db), paymentId),
    refusal("failed-precondition"));
});

test("the organizer marks a stored record received once", async () => {
  const db = new FakeFirestore({});
  const {paymentId, payment} = pending();
  await createAttestedPaymentIfAbsent(asDb(db), paymentId, payment);
  const decision = {status: "received" as const, byUid: "host-meera",
    statementChecked: true};
  await assert.rejects(decideStoredAttestedPayment(asDb(db), "org-hillside",
    paymentId, decision, later), refusal("not-found"));
  await assert.rejects(decideStoredAttestedPayment(asDb(db), "org-riverside",
    "ap_missing", decision, later), refusal("not-found"));
  const received = await decideStoredAttestedPayment(asDb(db),
    "org-riverside", paymentId, decision, later);
  assert.equal(received.status, "received");
  assert.equal(db.getDoc(`${GUEST_PAYMENTS}/${paymentId}`)?.attestedByUid,
    "host-meera");
  await assert.rejects(decideStoredAttestedPayment(asDb(db),
    "org-riverside", paymentId, {...decision, status: "rejected"}, later),
  refusal("failed-precondition"));
  assert.equal((await readAttestedPayment(asDb(db), paymentId))?.status,
    "received");
});

/**
 * An attested record, and the same record carrying every field a provider
 * checkout reader keys on, so only its purpose keeps it out.
 * @return {object} Seed documents and their ids.
 */
function ledgerSeed() {
  const {paymentId, payment} = pending();
  const received = {...payment, status: "received",
    attestedByUid: "host-meera", attestedAtMillis: nowMillis};
  const lookalikeId = "ap_lookalike";
  const lookalike = {...received, status: "captured",
    capturedAt: Timestamp.fromMillis(nowMillis - 30 * 60_000),
    amountPaise: 50_000, refundedAmountPaise: 0, admissionReceiptId: null,
    providerPaymentId: "pay_lookalike", recipientUid: "guest-asha"};
  const offerId = "ep_control";
  const offer = {purpose: "offer", organizerId: "org-riverside",
    eventId: "event-sunrise-5k", contactId: "contact-asha",
    recipientUid: "guest-asha", amountPaise: 80_000, currency: "INR",
    refundedAmountPaise: 0, status: "captured", admissionReceiptId: null,
    providerPaymentId: "pay_control", lastErrorCode: null,
    capturedAt: Timestamp.fromMillis(nowMillis - 30 * 60_000),
    updatedAt: Timestamp.fromMillis(nowMillis - 30 * 60_000)};
  return {paymentId, lookalikeId, offerId, seed: {
    [`${GUEST_PAYMENTS}/${paymentId}`]: received,
    [`${GUEST_PAYMENTS}/${lookalikeId}`]: lookalike,
    [`${GUEST_PAYMENTS}/${offerId}`]: offer,
  }};
}

test("attested is not a checkout purpose", () => {
  assert.equal((GUEST_PAYMENT_PURPOSES as readonly string[])
    .includes(ATTESTED_GUEST_PAYMENT_PURPOSE), false);
  assert.equal(salePurposes.has(ATTESTED_GUEST_PAYMENT_PURPOSE), false);
  assert.equal(salePurposes.has("offer"), true);
});

test("bills skip attested payments", async () => {
  const {seed} = ledgerSeed();
  const db = new FakeFirestore(seed);
  const bills = await billablePaymentsByOrganizer(asDb(db),
    nowMillis - 86_400_000, nowMillis + 86_400_000);
  const lines = bills.get("org-riverside") ?? [];
  assert.equal(lines.length, 1);
  assert.equal(lines[0].amountMinor, 80_000);
});

test("sales skip attested payments", async () => {
  const {paymentId, lookalikeId, offerId, seed} = ledgerSeed();
  const db = new FakeFirestore(seed);
  const view = (id: string) => db.runTransaction((tx) =>
    readHostSaleView(asDb(db),
      tx as unknown as FirebaseFirestore.Transaction, id));
  assert.equal(await view(paymentId), null);
  assert.equal(await view(lookalikeId), null);
  assert.equal((await view(offerId))?.purpose, "offer");
});

test("guest receipts skip attested payments", () => {
  const {paymentId, lookalikeId, offerId, seed} = ledgerSeed();
  assert.equal(guestPaymentReceiptInput(paymentId,
    seed[`${GUEST_PAYMENTS}/${paymentId}`]), null);
  assert.equal(guestPaymentReceiptInput(lookalikeId,
    seed[`${GUEST_PAYMENTS}/${lookalikeId}`]), null);
  assert.equal(guestPaymentReceiptInput(offerId,
    seed[`${GUEST_PAYMENTS}/${offerId}`])?.purpose, "offer");
});

test("payment issues skip attested payments", async () => {
  const {offerId, seed} = ledgerSeed();
  const db = new FakeFirestore(seed);
  // openIssues reads resolutions and organizer names with db.getAll.
  const withGetAll = Object.assign(db, {getAll: (...refs: FakeDocRef[]) =>
    Promise.all(refs.map(async (ref) => {
      const snapshot = await ref.get();
      return Object.assign(snapshot,
        {get: (field: string) => snapshot.data()?.[field]});
    }))});
  const issues = await openIssues(asDb(withGetAll), nowMillis);
  assert.deepEqual(issues.map((issue) => issue.issueId),
    [`offer:${offerId}`]);
});
