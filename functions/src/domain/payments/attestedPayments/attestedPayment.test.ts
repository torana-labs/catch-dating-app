import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {
  type AttestedPayment, attestedPaymentId, attestedSubjectPaymentId,
  type AttestedSubject, decideAttestedPayment, parseAttestedPayment,
  pendingAttestedPayment, type PendingAttestedPaymentInput,
  validateReference,
} from "./attestedPayment";

const now = Timestamp.fromMillis(Date.UTC(2026, 11, 20, 9, 0));
const later = Timestamp.fromMillis(Date.UTC(2026, 11, 20, 10, 0));

function attestedInput(
  overrides: Partial<PendingAttestedPaymentInput> = {}):
  PendingAttestedPaymentInput {
  return {offerId: "offer-lakeside-1", generation: 2,
    organizerId: "org-riverside", eventId: "event-sunrise-5k",
    contactId: "contact-asha", responseId: "response-asha",
    countryIsoCode: "IN", method: "localTransfer", rail: "upi",
    reference: {kind: "transfer", value: " 412345678901 "},
    amountMinor: 50_000, currency: "INR", termsRevision: 3,
    termsHash: "c".repeat(64), recordedByUid: "guest-asha", note: null,
    ...overrides};
}

const refusal = (code: string) => (error: unknown) =>
  (error as {code?: string}).code === code;

test("an offer generation has one stable id", () => {
  assert.equal(attestedPaymentId("offer-lakeside-1", 2),
    "ap_42e6dac00a188b8bdcf9caf499e99ac5");
  assert.equal(attestedPaymentId("offer-lakeside-1", 2),
    attestedPaymentId("offer-lakeside-1", 2));
  assert.match(attestedPaymentId("offer-lakeside-1", 3),
    /^ap_[a-f0-9]{32}$/u);
  assert.notEqual(attestedPaymentId("offer-lakeside-1", 3),
    attestedPaymentId("offer-lakeside-1", 2));
  assert.notEqual(attestedPaymentId("offer-lakeside-2", 2),
    attestedPaymentId("offer-lakeside-1", 2));
  for (const [offerId, generation] of [["", 1], ["offer", 0],
    ["offer", 1.5], ["x".repeat(181), 1]] as const) {
    assert.throws(() => attestedPaymentId(offerId, generation),
      refusal("invalid-argument"));
  }
});

test("a transfer names a rail of the organizer's country and is checked " +
  "softly against its pattern", () => {
  const transfer = (value: string) => ({kind: "transfer" as const, value});
  const check = (country: string | null, rail: string | null,
    value: string) => validateReference(country, "localTransfer", rail,
    transfer(value));
  assert.deepEqual(check("IN", "upi", " 412345678901 "),
    {reference: transfer("412345678901"), looksRight: true});
  // A reference that misses the rail's pattern is accepted, flagged for
  // the host: apps show different IDs.
  assert.deepEqual(check("IN", "upi", " 41234 "),
    {reference: transfer("41234"), looksRight: false});
  assert.deepEqual(check("NP", "nepalQr", "TXN-7781"),
    {reference: transfer("TXN-7781"), looksRight: true});
  assert.deepEqual(check("NP", "nepalQr", "T1"),
    {reference: transfer("T1"), looksRight: false});
  // PayID has no reference pattern: nothing to warn about.
  assert.deepEqual(check("AU", "payId", "Riverside run club"),
    {reference: transfer("Riverside run club"), looksRight: true});
  // A rail outside the country, an unknown rail, a rail with no country,
  // or no rail where the country has one.
  for (const [country, rail] of [["NP", "upi"], ["IN", "nepalQr"],
    ["IN", "swift"], [null, "upi"], ["IN", null]] as const) {
    assert.throws(() => check(country, rail, "412345678901"),
      refusal("invalid-argument"));
  }
  assert.throws(() => validateReference("IN", "localTransfer", "upi",
    {kind: "paymentRecord", value: "412345678901"}),
  refusal("invalid-argument"));
  for (const value of ["   ", "", "4".repeat(241)]) {
    assert.throws(() => check("IN", "upi", value),
      refusal("invalid-argument"));
  }
  assert.equal(check("IN", "upi", "4".repeat(240)).looksRight, false);
});

test("a transfer in a country without catalog rails names none", () => {
  const transfer = {kind: "transfer" as const, value: " Bank transfer 4417 "};
  assert.deepEqual(validateReference("US", "localTransfer", null, transfer),
    {reference: {kind: "transfer", value: "Bank transfer 4417"},
      looksRight: true});
  // Still a transfer reference, and still no rail the country lacks.
  assert.throws(() => validateReference("US", "localTransfer", null,
    {kind: "paymentRecord", value: "ap_1"}), refusal("invalid-argument"));
  assert.throws(() => validateReference("US", "localTransfer", "upi",
    transfer), refusal("invalid-argument"));
  // A country with rails still needs one. No known country offers no
  // rail either, so the transfer is recorded without one.
  for (const country of ["IN", "AU", "NP"]) {
    assert.throws(() => validateReference(country, "localTransfer", null,
      transfer), refusal("invalid-argument"));
  }
  assert.equal(validateReference(null, "localTransfer", null, transfer)
    .looksRight, true);
  const {payment} = pendingAttestedPayment(attestedInput({
    countryIsoCode: "US", rail: null, currency: "USD",
    reference: transfer}), now);
  assert.equal(payment.method, "localTransfer");
  assert.equal(payment.rail, null);
});

test("links and cash quote their own references and name no rail", () => {
  const accepted = (reference: {kind: string; value: string}) =>
    ({reference, looksRight: true});
  assert.deepEqual(validateReference("IN", "paymentLink", null,
    {kind: "paymentLink", value: " PL-2231 "}),
  accepted({kind: "paymentLink", value: "PL-2231"}));
  assert.deepEqual(validateReference(null, "paymentLink", null,
    {kind: "paymentRecord", value: "ap_1"}),
  accepted({kind: "paymentRecord", value: "ap_1"}));
  assert.deepEqual(validateReference("IN", "cash", null,
    {kind: "paymentRecord", value: "ap_1"}),
  accepted({kind: "paymentRecord", value: "ap_1"}));
  assert.throws(() => validateReference("IN", "cash", null,
    {kind: "transfer", value: "412345678901"}), refusal("invalid-argument"));
  assert.throws(() => validateReference("IN", "cash", null,
    {kind: "paymentLink", value: "PL-2231"}), refusal("invalid-argument"));
  assert.throws(() => validateReference("IN", "paymentLink", "upi",
    {kind: "paymentLink", value: "PL-2231"}), refusal("invalid-argument"));
});

test("a new record is pending, attested by nobody, and fits its contract",
  () => {
    const {paymentId, payment} = pendingAttestedPayment(attestedInput(), now);
    assert.equal(paymentId, "ap_42e6dac00a188b8bdcf9caf499e99ac5");
    assert.equal(payment.purpose, "attested");
    assert.equal(payment.confirmation, "hostAttested");
    assert.equal(payment.status, "pending");
    assert.deepEqual(payment.reference,
      {kind: "transfer", value: "412345678901"});
    assert.equal(payment.attestedByUid, null);
    assert.equal(payment.attestedAtMillis, null);
    assert.equal(payment.recordedAtMillis, now.toMillis());
    assert.deepEqual(payment.refunds, []);
    assert.equal(parseAttestedPayment(payment, paymentId), payment);
    assert.equal(parseAttestedPayment(payment,
      attestedPaymentId("offer-lakeside-1", 3)), null);
    assert.equal(parseAttestedPayment({...payment, routing: {}}, paymentId),
      null);
    assert.equal(parseAttestedPayment({...payment, refundedAmountMinor:
      payment.amountMinor + 1}, paymentId), null);
    const cash = pendingAttestedPayment(attestedInput({method: "cash",
      rail: null, reference: {kind: "paymentRecord", value: paymentId},
      note: "  Paid at the start line  "}), now).payment;
    assert.equal(cash.rail, null);
    assert.equal(cash.note, "Paid at the start line");
    assert.throws(() => pendingAttestedPayment(attestedInput({
      amountMinor: 0}), now), refusal("invalid-argument"));
    assert.deepEqual(pendingAttestedPayment(attestedInput({
      reference: {kind: "transfer", value: "UTR 4123"}}), now)
      .payment.reference, {kind: "transfer", value: "UTR 4123"});
  });

test("a pending record is marked received or rejected once", () => {
  const {payment} = pendingAttestedPayment(attestedInput(), now);
  const received = decideAttestedPayment(payment, {status: "received",
    byUid: "host-meera", statementChecked: true}, later);
  assert.equal(received.status, "received");
  assert.equal(received.attestedByUid, "host-meera");
  assert.equal(received.attestedAtMillis, later.toMillis());
  assert.equal(received.statementChecked, true);
  assert.equal(received.updatedAt, later);
  assert.equal(received.createdAt, now);
  const rejected = decideAttestedPayment(payment, {status: "rejected",
    byUid: "host-meera", statementChecked: true,
    note: "Not on the statement"}, later);
  assert.equal(rejected.status, "rejected");
  assert.equal(rejected.note, "Not on the statement");
  for (const decided of [received, rejected]) {
    for (const status of ["received", "rejected"] as const) {
      assert.throws(() => decideAttestedPayment(decided, {status,
        byUid: "host-meera", statementChecked: false}, later),
      refusal("failed-precondition"));
    }
  }
  assert.throws(() => decideAttestedPayment(payment, {
    status: "pending" as never, byUid: "host-meera",
    statementChecked: false}, later), refusal("invalid-argument"));
});

const eventDoor: AttestedSubject = {kind: "eventDoor",
  attendeeId: "attendee-asha", operationId: "door-entry-0001"};
const programDoor: AttestedSubject = {kind: "programDoor",
  programId: "program-lakeside", functionId: "function-welcome",
  guestId: "walkin-asha", operationId: "door-entry-0001"};

/** A received door record: staff took the money, no statement checked. */
function doorPayment(subject: AttestedSubject): AttestedPayment {
  const {payment} = pendingAttestedPayment(attestedInput(), now);
  return {...payment, for: subject,
    eventId: subject.kind === "programDoor" ? null : "event-sunrise-5k",
    contactId: null, responseId: null, termsRevision: null, termsHash: null,
    recordedByUid: "host-meera", status: "received",
    attestedByUid: "host-meera", attestedAtMillis: now.toMillis()};
}

test("each door entry has its own stable id, and offers keep theirs", () => {
  assert.equal(attestedSubjectPaymentId({kind: "offer",
    offerId: "offer-lakeside-1", generation: 2}),
  "ap_42e6dac00a188b8bdcf9caf499e99ac5");
  const subjects: AttestedSubject[] = [eventDoor, programDoor,
    {...eventDoor, operationId: "door-entry-0002"},
    {...eventDoor, attendeeId: "attendee-ravi"},
    {...programDoor, operationId: "door-entry-0002"},
    {...programDoor, functionId: "function-dinner"},
    {...programDoor, guestId: "walkin-ravi"},
    {...programDoor, programId: "program-hillside"}];
  const ids = subjects.map(attestedSubjectPaymentId);
  for (const id of ids) assert.match(id, /^ap_[a-f0-9]{32}$/u);
  assert.equal(new Set(ids).size, subjects.length);
  assert.deepEqual(subjects.map(attestedSubjectPaymentId), ids);
});

test("a door record reads back under its own id only", () => {
  for (const subject of [eventDoor, programDoor]) {
    const payment = doorPayment(subject);
    const paymentId = attestedSubjectPaymentId(subject);
    assert.equal(parseAttestedPayment(payment, paymentId), payment);
    assert.equal(parseAttestedPayment(payment,
      attestedPaymentId("offer-lakeside-1", 2)), null);
    // A door has no offer terms, form answer or payment page.
    for (const wrong of [{termsRevision: 3}, {termsHash: "c".repeat(64)},
      {responseId: "response-asha"}, {contactId: "contact-asha"},
      {method: "paymentLink", rail: null,
        reference: {kind: "paymentLink", value: "PL-2231"}}]) {
      assert.equal(parseAttestedPayment({...payment, ...wrong}, paymentId),
        null, JSON.stringify(wrong));
    }
  }
  assert.equal(parseAttestedPayment({...doorPayment(eventDoor),
    eventId: null}, attestedSubjectPaymentId(eventDoor)), null);
  assert.equal(parseAttestedPayment({...doorPayment(programDoor),
    eventId: "event-sunrise-5k"}, attestedSubjectPaymentId(programDoor)),
  null);
});

test("an offer record still needs its event, contact and terms", () => {
  const {paymentId, payment} = pendingAttestedPayment(attestedInput(), now);
  for (const field of ["eventId", "contactId", "termsRevision",
    "termsHash"] as const) {
    assert.equal(parseAttestedPayment({...payment, [field]: null}, paymentId),
      null, field);
  }
});
