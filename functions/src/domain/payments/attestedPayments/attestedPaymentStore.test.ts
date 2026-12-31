import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {FakeDocRef, FakeFirestore} from
  "../../../platform/testing/programFirestore";
import {billablePaymentsByOrganizer} from "../money/billSources";
import {openIssues} from "../../../surfaces/admin/money/paymentIssues";
import {readHostSaleView, salePurposes} from
  "../../../surfaces/host/hostReadModels/saleViewStore";
import {guestPaymentReceiptInput} from
  "../../messaging/guestReceipts/guestPaymentInput";
import {
  ATTESTED_GUEST_PAYMENT_PURPOSE, GUEST_PAYMENT_PURPOSES, GUEST_PAYMENTS,
} from "../guestPayments";
import {
  type AttestedDecisionInput, type AttestedPayment, pendingAttestedPayment,
} from "./attestedPayment";
import {
  readAttestedPaymentIn, resolveAttestedPaymentCreate,
  resolveAttestedPaymentDecision, writeAttestedPaymentIn,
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
/** Creates a record as the offer service does: read, resolve, then write. */
const create = (db: FakeFirestore, paymentId: string,
  payment: AttestedPayment) => inTx(db, async (tx) => {
  const resolved = resolveAttestedPaymentCreate(
    await readAttestedPaymentIn(asDb(db), tx, paymentId), paymentId, payment);
  if (resolved.created) {
    writeAttestedPaymentIn(asDb(db), tx, paymentId, payment, false);
  }
  return resolved;
});
const read = (db: FakeFirestore, paymentId: string) => inTx(db, (tx) =>
  readAttestedPaymentIn(asDb(db), tx, paymentId));
/** Records the organizer's decision the same way. */
const decide = (db: FakeFirestore, organizerId: string, paymentId: string,
  decision: AttestedDecisionInput) => inTx(db, async (tx) => {
  const decided = resolveAttestedPaymentDecision(
    await readAttestedPaymentIn(asDb(db), tx, paymentId), organizerId,
    decision, later);
  writeAttestedPaymentIn(asDb(db), tx, paymentId, decided, true);
  return decided;
});
const refusal = (code: string) => (error: unknown) =>
  (error as {code?: string}).code === code;

test("creating twice stores one record and returns the first", async () => {
  const db = new FakeFirestore({});
  const {paymentId, payment} = pending();
  const first = await create(db, paymentId,
    payment);
  assert.equal(first.created, true);
  const retried = await create(db, paymentId,
    {...payment, amountMinor: 60_000, note: "retried"});
  assert.equal(retried.created, false);
  assert.equal(retried.payment.amountMinor, 50_000);
  assert.equal(retried.payment.note, null);
  assert.equal([...db.docs.keys()].length, 1);
  assert.equal(db.getDoc(`${GUEST_PAYMENTS}/${paymentId}`)?.amountMinor,
    50_000);
  assert.equal((await read(db, paymentId))?.status, "pending");
  assert.equal(await read(db, "ap_missing"), null);
});

test("a record is refused under an id it does not own", async () => {
  const db = new FakeFirestore({});
  const {paymentId, payment} = pending();
  const other = pending({offerId: "offer-lakeside-9"});
  await assert.rejects(create(db,
    other.paymentId, payment), refusal("failed-precondition"));
  await assert.rejects(create(db, paymentId,
    {...payment, status: "received", attestedByUid: "host-meera",
      attestedAtMillis: nowMillis}), refusal("failed-precondition"));
  await create(db, paymentId, payment);
  await assert.rejects(create(db, paymentId,
    pending({organizerId: "org-hillside"}).payment),
  refusal("failed-precondition"));
  // A document under the id that is not an attested record is never read
  // as one.
  db.setDoc(`${GUEST_PAYMENTS}/${paymentId}`,
    {...payment, purpose: "offer"});
  await assert.rejects(read(db, paymentId),
    refusal("failed-precondition"));
});

test("the organizer marks a stored record received once", async () => {
  const db = new FakeFirestore({});
  const {paymentId, payment} = pending();
  await create(db, paymentId, payment);
  const decision = {status: "received" as const, byUid: "host-meera",
    statementChecked: true};
  await assert.rejects(decide(db, "org-hillside",
    paymentId, decision), refusal("not-found"));
  await assert.rejects(decide(db, "org-riverside",
    "ap_missing", decision), refusal("not-found"));
  const received = await decide(db,
    "org-riverside", paymentId, decision);
  assert.equal(received.status, "received");
  assert.equal(db.getDoc(`${GUEST_PAYMENTS}/${paymentId}`)?.attestedByUid,
    "host-meera");
  await assert.rejects(decide(db,
    "org-riverside", paymentId, {...decision, status: "rejected"}),
  refusal("failed-precondition"));
  assert.equal((await read(db, paymentId))?.status,
    "received");
});

/**
 * Runs a callback in one fake transaction, typed as Firestore's.
 * @param {FakeFirestore} db The fake.
 * @param {Function} callback The transaction body.
 * @return {Promise} The callback's result.
 */
function inTx<T>(db: FakeFirestore,
  callback: (tx: FirebaseFirestore.Transaction) => Promise<T>): Promise<T> {
  return db.runTransaction((tx) =>
    callback(tx as unknown as FirebaseFirestore.Transaction));
}

test("a shared transaction creates and decides a record, reading first",
  async () => {
    const db = new FakeFirestore({});
    const {paymentId, payment} = pending();
    const decision = {status: "received" as const, byUid: "host-meera",
      statementChecked: true, note: "Statement checked"};
    // Created and decided in one transaction: one read, then one write.
    const decided = await inTx(db, async (tx) => {
      const stored = await readAttestedPaymentIn(asDb(db), tx, paymentId);
      assert.equal(stored, null);
      const created = resolveAttestedPaymentCreate(stored, paymentId,
        payment);
      assert.equal(created.created, true);
      const result = resolveAttestedPaymentDecision(created.payment,
        "org-riverside", decision, later);
      writeAttestedPaymentIn(asDb(db), tx, paymentId, result, false);
      return result;
    });
    assert.equal(decided.status, "received");
    assert.equal(db.getDoc(`${GUEST_PAYMENTS}/${paymentId}`)?.status,
      "received");
    assert.equal(db.getDoc(`${GUEST_PAYMENTS}/${paymentId}`)?.note,
      "Statement checked");
    // A record of another organizer reads as missing; none at all too.
    assert.throws(() => resolveAttestedPaymentDecision(payment,
      "org-hillside", decision, later), refusal("not-found"));
    assert.throws(() => resolveAttestedPaymentDecision(null,
      "org-riverside", decision, later), refusal("not-found"));
    // A write that is not an attested record under its id is refused.
    await assert.rejects(inTx(db, async (tx) => writeAttestedPaymentIn(
      asDb(db), tx, "ap_missing", payment, false)),
    refusal("failed-precondition"));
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
