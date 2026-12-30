import assert from "node:assert/strict";
import test from "node:test";
import type {Firestore} from "firebase-admin/firestore";
import {FakeFirestore} from "../../../platform/operations/testFirestore";
import {MetaProviderError} from
  "../../../platform/delivery/organizerWhatsappProvider";
import {catchEndpointHash, catchStopId} from
  "../catchMessaging/whatsappReply";
import type {CatchTemplateName} from "../catchMessaging/catchTemplates";
import {CATCH_TEMPLATES} from "../catchMessaging/catchTemplates";
import type {EmailSubmission, TransactionalEmail} from
  "../../../platform/email/emailProvider";
import type {GuestReceiptDocument} from
  "../../../platform/generated/guestReceiptDocument";
import {BRAND} from "../../../platform/generated/brand";
import {formatMinorAmount} from "../transactional/money";
import {messages, parseMessage} from "../transactional/model";
import type {BridgeConfig} from "../transactional/config";
import {TransactionalMessageWorker} from "../transactional/worker";
import type {Channels} from "../transactional/channels";
import type {AccountContact} from "../transactional/registry";
import {guestPaymentReceiptInput} from "./guestPaymentInput";
import {
  guestReceiptId,
  plannedReceipts,
  type ReceiptInput,
} from "./receiptInput";
import {GUEST_RECEIPTS, recordGuestReceipts} from "./recordGuestReceipts";
import {renderGuestReceipt} from "./guestReceiptMessage";

const now = 1_800_000_000_000;
const uid = "guest-uid-1";
const organizerId = "org-lantern";
const eventId = "event-river-walk";
const phone = "+15550101234";
const address = "river.guest@example.com";

const configOn: BridgeConfig = {
  lanes: {guestPaymentReceipt: {email: true, whatsapp: true},
    hostMembershipRenewalReminder: {email: false, whatsapp: false},
    paymentRequest: {email: false, whatsapp: false},
    eventRunUpdate: {email: false, whatsapp: false}},
  catchWhatsapp: {wabaId: "100", phoneNumberId: "200"},
};

function publicEventPayment(overrides: Record<string, unknown> = {}) {
  return {
    purpose: "publicEvent",
    organizerId,
    eventId,
    recipientUid: uid,
    amountPaise: 150_000,
    currency: "NPR",
    refundedAmountPaise: 0,
    capturedAt: {_seconds: 1, _nanoseconds: 0},
    eventName: "River Walk Social",
    displayName: "Asha Rao",
    phoneE164: phone,
    status: "admitted",
    ...overrides,
  };
}

function seed(db: FakeFirestore) {
  db.write(`organizers/${organizerId}`, {name: "Lantern Walks"});
  db.write(`events/${eventId}`, {name: "River Walk Social", organizerId});
  db.write("billingNoticeSettings/platform", {
    schemaVersion: 1,
    email: {
      provider: "resend",
      accountId: "acct-1",
      from: "receipts@example.com",
      credentialVersion: "projects/p/secrets/email/versions/1",
    },
    updatedAtMillis: 5,
  });
}

function harness(overrides: {
  email?: (message: TransactionalEmail) => Promise<EmailSubmission>;
  whatsapp?: () => Promise<string>;
  account?: AccountContact | null;
  config?: BridgeConfig;
} = {}) {
  const sentEmail: TransactionalEmail[] = [];
  const sentWhatsapp: Array<{to: string; template: CatchTemplateName;
    variables: Record<string, string>}> = [];
  let clock = now;
  const channels: Channels = {
    email: async () => async (message) => {
      sentEmail.push(message);
      return overrides.email ? overrides.email(message) :
        {kind: "accepted", providerMessageId: "email-" + sentEmail.length};
    },
    whatsapp: async () => async (to, template, variables) => {
      sentWhatsapp.push({to, template, variables});
      return overrides.whatsapp ? overrides.whatsapp() :
        "wamid-" + sentWhatsapp.length;
    },
  };
  const account: AccountContact | null = overrides.account === undefined ?
    {uid, email: address, phoneE164: phone, displayName: "Asha Rao",
      disabled: false} :
    overrides.account;
  const db = new FakeFirestore();
  seed(db);
  const worker = new TransactionalMessageWorker(db as unknown as Firestore, {
    config: () => overrides.config ?? configOn,
    channels,
    account: async () => account,
    now: () => clock,
  });
  return {db, worker, sentEmail, sentWhatsapp,
    advance: (ms: number) => {
      clock += ms;
    },
    at: () => clock};
}

const input = (value: unknown) => guestPaymentReceiptInput("pay-1", value);
const planned = (before: unknown, after: unknown) =>
  plannedReceipts(input(before), input(after));

async function record(db: FakeFirestore, before: unknown, after: unknown,
  config = configOn, at = now) {
  return recordGuestReceipts(db as unknown as Firestore, {
    paymentId: "pay-1", before: input(before), after: input(after),
    eventTimeMillis: at, now: at, config});
}

function outbox(db: FakeFirestore) {
  return db.entries().filter(([path]) => path.startsWith(messages + "/"))
    .map(([, value]) => parseMessage(value));
}

test("receipt input reads each purpose's own fields", () => {
  assert.deepEqual(input({purpose: "booking", status: "completed",
    amount: 2500, currency: "USD", userId: uid, eventId}), {
    method: "providerCheckout", confirmation: "provider",
    reference: {kind: "paymentRecord", value: "pay-1"},
    purpose: "booking", paid: true, amountMinor: 2500, refundedMinor: 0,
    currency: "USD", organizerId: null, eventId, recipientUid: uid,
    itemName: null, displayName: null, email: null, phoneE164: null});
  assert.deepEqual(input(publicEventPayment({providerPaymentId: "pp_77"}))
    ?.reference, {kind: "providerPayment", value: "pp_77"});
  assert.equal(input({purpose: "booking", status: "refunded",
    amount: 2500, currency: "USD", userId: uid})?.refundedMinor, 2500);
  const form = input({purpose: "form", mode: "live",
    organizerId, respondentUid: uid, amountPaise: 900, currency: "INR",
    refundedAmountPaise: 0, capturedAt: null, description: "Trail fee",
    identity: {displayName: "Asha Rao", email: address,
      phoneE164: phone, searchName: null, origin: "respondentGranted"}});
  assert.equal(form?.paid, false);
  assert.equal(form?.email, address);
  assert.equal(form?.itemName, "Trail fee");
  assert.equal(input({purpose: "form", mode: "test",
    amountPaise: 900, currency: "INR", capturedAt: 1}), null);
  assert.equal(input({...publicEventPayment(), synthetic: true}),
    null);
  assert.equal(input({...publicEventPayment(), currency: "inr"}),
    null);
});

test("a receipt is planned when a payment becomes paid or its refund grows",
  () => {
    const unpaid = publicEventPayment({capturedAt: null,
      status: "checkoutReady"});
    const paid = publicEventPayment();
    assert.deepEqual(planned(unpaid, paid),
      [{kind: "payment", amountMinor: 150_000}]);
    assert.deepEqual(planned(undefined, paid),
      [{kind: "payment", amountMinor: 150_000}]);
    assert.deepEqual(planned(paid, paid), []);
    assert.deepEqual(planned(unpaid, unpaid), []);
    const partly = publicEventPayment({refundedAmountPaise: 50_000});
    assert.deepEqual(planned(paid, partly), [{kind: "refund",
      amountMinor: 50_000, refundedTotalMinor: 50_000}]);
    const fully = publicEventPayment({refundedAmountPaise: 150_000});
    assert.deepEqual(planned(partly, fully), [{kind: "refund",
      amountMinor: 100_000, refundedTotalMinor: 150_000}]);
    assert.notEqual(guestReceiptId("pay-1", planned(paid, partly)[0]),
      guestReceiptId("pay-1", planned(partly, fully)[0]));
  });

test("amounts use the catalog's symbol and decimal places", () => {
  assert.equal(formatMinorAmount(150_000, "INR"), "₹1,500");
  assert.equal(formatMinorAmount(1250, "USD"), "$12.50");
  assert.equal(formatMinorAmount(900, "JPY"), "¥900");
  assert.equal(formatMinorAmount(150_000, "NPR"), "Rs 1,500");
  assert.equal(formatMinorAmount(1550, "XTS"), "15.50 XTS");
  // Digits group as the currency's own country writes them.
  assert.equal(formatMinorAmount(15_000_050, "INR"), "₹1,50,000.50");
  assert.equal(formatMinorAmount(15_000_000, "USD"), "$150,000");
  assert.throws(() => formatMinorAmount(-1, "USD"));
});

test("recording a paid payment writes one receipt and one message a lane",
  async () => {
    const {db} = harness();
    const ids = await record(db, publicEventPayment({capturedAt: null}),
      publicEventPayment());
    assert.equal(ids.length, 1);
    const receipt = db.read(`${GUEST_RECEIPTS}/${ids[0]}`) as unknown as
      GuestReceiptDocument;
    assert.equal(receipt.kind, "payment");
    assert.equal(receipt.organizerName, "Lantern Walks");
    assert.equal(receipt.itemName, "River Walk Social");
    assert.equal(receipt.currency, "NPR");
    assert.equal(receipt.recipientUid, uid);
    assert.equal(JSON.stringify(receipt).includes(phone), false);
    const lanes = outbox(db).map((m) => m.intent.lane).sort();
    assert.deepEqual(lanes, ["email", "whatsapp"]);
    // A retried event changes nothing.
    const before = db.entries();
    await record(db, publicEventPayment({capturedAt: null}),
      publicEventPayment());
    assert.deepEqual(db.entries(), before);
  });

test("nothing is recorded while every lane is off or the write is too old",
  async () => {
    const {db} = harness();
    const off: BridgeConfig = {
      lanes: {guestPaymentReceipt: {email: false, whatsapp: true},
        hostMembershipRenewalReminder: {email: false, whatsapp: false},
        paymentRequest: {email: false, whatsapp: false},
        eventRunUpdate: {email: false, whatsapp: false}},
      catchWhatsapp: null,
    };
    assert.deepEqual(await record(db, undefined, publicEventPayment(), off),
      []);
    assert.deepEqual(await recordGuestReceipts(db as unknown as Firestore, {
      paymentId: "pay-1", before: null, after: input(publicEventPayment()),
      eventTimeMillis: now - 49 * 3_600_000, now, config: configOn}), []);
    assert.equal(db.entries().some(([path]) =>
      path.startsWith(GUEST_RECEIPTS)), false);
  });

test("a booking takes its organizer and item from the event", async () => {
  const {db} = harness();
  const ids = await record(db, {purpose: "booking", status: "pending",
    amount: 2500, currency: "USD", userId: uid, eventId},
  {purpose: "booking", status: "completed", amount: 2500, currency: "USD",
    userId: uid, eventId});
  const receipt = db.read(`${GUEST_RECEIPTS}/${ids[0]}`) as unknown as
    GuestReceiptDocument;
  assert.equal(receipt.organizerId, organizerId);
  assert.equal(receipt.organizerName, "Lantern Walks");
  assert.equal(receipt.itemName, "River Walk Social");
});

test("each lane is sent once, in the payment's own currency", async () => {
  const {db, worker, sentEmail, sentWhatsapp} = harness();
  await record(db, undefined, publicEventPayment());
  for (const message of outbox(db)) {
    const outcome = await worker.process(message.messageId);
    assert.equal(outcome.status, "done");
    assert.equal(outcome.reason, "providerAccepted");
  }
  assert.equal(sentEmail.length, 1);
  assert.equal(sentEmail[0].to, address);
  assert.equal(sentEmail[0].from, "receipts@example.com");
  assert.equal(sentEmail[0].subject, "Your receipt from Lantern Walks");
  assert.match(sentEmail[0].text, /Amount paid: Rs 1,500/u);
  assert.equal(sentEmail[0].text.includes("₹"), false);
  assert.equal(sentWhatsapp.length, 1);
  assert.equal(sentWhatsapp[0].to, phone);
  assert.equal(sentWhatsapp[0].template, "guest_payment_receipt");
  assert.equal(sentWhatsapp[0].variables.amount, "Rs 1,500");
  for (const message of outbox(db)) {
    assert.equal(message.dueAtMillis, null);
    await worker.process(message.messageId);
  }
  assert.equal(sentEmail.length, 1);
  assert.equal(sentWhatsapp.length, 1);
  assert.equal(await worker.processDue(), 0);
});

test("a deferred email is retried and then sent", async () => {
  let calls = 0;
  const emailOnly: BridgeConfig = {...configOn, catchWhatsapp: null};
  const {db, worker, sentEmail, advance} = harness({
    config: emailOnly,
    email: async () => ++calls === 1 ?
      {kind: "deferred", reason: "rateLimited", retryAfterMillis: 1000} :
      {kind: "accepted", providerMessageId: "email-ok"},
  });
  await record(db, undefined, publicEventPayment(), emailOnly);
  const [message] = outbox(db);
  const first = await worker.process(message.messageId);
  assert.equal(first.status, "retry");
  assert.notEqual(outbox(db)[0].dueAtMillis, null);
  advance(120_000);
  assert.equal(await worker.processDue(), 1);
  assert.equal(sentEmail.length, 2);
  assert.equal(sentEmail[0].idempotencyKey, sentEmail[1].idempotencyKey);
  assert.equal(outbox(db)[0].dueAtMillis, null);
});

test("a WhatsApp send with a lost answer is never repeated", async () => {
  const whatsappOnly: BridgeConfig = {
    lanes: {guestPaymentReceipt: {email: false, whatsapp: true},
      hostMembershipRenewalReminder: {email: false, whatsapp: false},
      paymentRequest: {email: false, whatsapp: false},
      eventRunUpdate: {email: false, whatsapp: false}},
    catchWhatsapp: configOn.catchWhatsapp,
  };
  const {db, worker, sentWhatsapp, advance} = harness({
    config: whatsappOnly,
    whatsapp: async () => {
      throw new MetaProviderError("timeout", null, null, "outcomeUnknown");
    },
  });
  await record(db, undefined, publicEventPayment(), whatsappOnly);
  const [message] = outbox(db);
  assert.equal((await worker.process(message.messageId)).reason,
    "providerUnknown");
  advance(3_600_000);
  await worker.process(message.messageId);
  assert.equal(sentWhatsapp.length, 1);
});

test("a receipt waits while staff have stopped its channel, then is sent",
  async () => {
    const {db, worker, sentEmail, sentWhatsapp, advance, at} = harness();
    const [receiptId] = await record(db, null, publicEventPayment());
    assert.ok(receiptId);
    db.write("messagingStops/platform", {channels: ["email", "whatsapp"]});
    for (const message of outbox(db)) {
      const held = await worker.process(message.messageId);
      assert.deepEqual([held.status, held.reason, held.dueAt],
        ["retry", "channelStopped", at() + 5 * 60_000]);
    }
    assert.equal(sentEmail.length + sentWhatsapp.length, 0);
    assert.ok(outbox(db).every((message) => message.attempts.length === 0));

    db.write("messagingStops/platform", {channels: []});
    advance(5 * 60_000);
    assert.equal(await worker.processDue(), 2);
    assert.deepEqual([sentEmail.length, sentWhatsapp.length], [1, 1]);
  });

test("STOP to the platform's number keeps WhatsApp receipts away",
  async () => {
    const {db, worker, sentWhatsapp, sentEmail} = harness();
    db.write(`catchWhatsappEndpointStops/${catchStopId(configOn
      .catchWhatsapp!, catchEndpointHash(phone))}`, {stopped: true});
    await record(db, undefined, publicEventPayment());
    for (const message of outbox(db)) await worker.process(message.messageId);
    assert.equal(sentWhatsapp.length, 0);
    assert.equal(sentEmail.length, 1);
  });

test("no receipt goes to a deleted account", async () => {
  const {db, worker, sentEmail, sentWhatsapp} = harness();
  await record(db, undefined, publicEventPayment());
  db.write(`deletedUsers/${uid}`, {uid});
  for (const message of outbox(db)) {
    assert.equal((await worker.process(message.messageId)).reason,
      "accountDeleted");
  }
  assert.equal(sentEmail.length + sentWhatsapp.length, 0);
});

test("a website guest without an account gets the payment's phone",
  async () => {
    const {db, worker, sentWhatsapp, sentEmail} = harness({account: null});
    db.write("guestPayments/pay-1", publicEventPayment());
    await record(db, undefined, publicEventPayment());
    for (const message of outbox(db)) await worker.process(message.messageId);
    assert.equal(sentWhatsapp[0]?.to, phone);
    assert.equal(sentEmail.length, 0);
  });

test("refund receipts say how much came back and the total", () => {
  const base: GuestReceiptDocument = {
    schemaVersion: 1, receiptId: "gr_" + "a".repeat(64), kind: "refund",
    paymentId: "pay-1", purpose: "publicEvent", method: "providerCheckout",
    confirmation: "provider",
    reference: {kind: "providerPayment", value: "pp_77"}, organizerId,
    recipientUid: uid, organizerName: "Lantern Walks",
    itemName: "River Walk Social", amountMinor: 5000,
    paymentAmountMinor: 15000, refundedTotalMinor: 5000, currency: "USD",
    occurredAtMillis: now, createdAtMillis: now,
  };
  const partial = renderGuestReceipt(base, "Asha Rao");
  assert.equal(partial.email!.subject, "Your refund from Lantern Walks");
  assert.match(partial.email!.text, /^Hi Asha,/u);
  assert.match(partial.email!.text, /Lantern Walks refunded \$50 of your/u);
  assert.match(partial.email!.text, /Refunded in all: \$50 of \$150/u);
  assert.match(partial.email!.text, /Reference: pp_77/u);
  assert.match(partial.email!.text,
    new RegExp(`${BRAND.name} sends this receipt on behalf of Lantern Walks`,
      "u"));
  const full = renderGuestReceipt({...base, amountMinor: 15000,
    refundedTotalMinor: 15000, organizerName: null}, null);
  assert.equal(full.email!.subject, "Your refund for River Walk Social");
  assert.match(full.email!.text, /^Hi there,/u);
  assert.match(full.email!.text,
    /This is a full refund of your \$150 payment/u);
  assert.equal(full.whatsapp!.template, "guest_refund_receipt");
  assert.equal(full.whatsapp!.variables.organizer_name, "The organizer");
  const text = CATCH_TEMPLATES.guest_refund_receipt.text(
    full.whatsapp!.variables);
  assert.match(text, /The organizer refunded \$150 of your payment/u);
  for (const variable of Object.values(full.whatsapp!.variables)) {
    assert.ok(variable.length > 0);
  }
  assert.deepEqual(
    CATCH_TEMPLATES.guest_refund_receipt.snapshot.variableNames,
    Object.keys(full.whatsapp!.variables));
  assert.deepEqual(
    CATCH_TEMPLATES.guest_payment_receipt.snapshot.variableNames,
    Object.keys(renderGuestReceipt({...base, kind: "payment"}, null)
      .whatsapp!.variables));
});

test("a host-attested cash payment gets the same receipt", async () => {
  const {db, worker, sentEmail, sentWhatsapp} = harness();
  const cash: ReceiptInput = {
    purpose: "publicEvent", method: "cash", confirmation: "hostAttested",
    paid: true, amountMinor: 2000, refundedMinor: 0, currency: "USD",
    reference: {kind: "paymentRecord", value: "pay-1"}, organizerId,
    eventId, recipientUid: uid, itemName: null, displayName: null,
    email: null, phoneE164: null};
  const refunded = {...cash, refundedMinor: 2000};
  const recordInput = (before: ReceiptInput | null, after: ReceiptInput) =>
    recordGuestReceipts(db as unknown as Firestore, {paymentId: "pay-1",
      before, after, eventTimeMillis: now, now, config: configOn});
  const [paymentId] = await recordInput(null, cash);
  const [refundId] = await recordInput(cash, refunded);
  const receipt = db.read(`${GUEST_RECEIPTS}/${paymentId}`) as unknown as
    GuestReceiptDocument;
  assert.equal(receipt.method, "cash");
  assert.equal(receipt.confirmation, "hostAttested");
  assert.notEqual(paymentId, refundId);
  for (const message of outbox(db)) await worker.process(message.messageId);
  const [paidEmail, refundEmail] = sentEmail;
  assert.match(paidEmail.text,
    /Lantern Walks confirmed they received your payment/u);
  assert.match(paidEmail.text, /Paid by: cash/u);
  assert.match(refundEmail.text,
    /Lantern Walks returns this money to you directly/u);
  assert.equal(refundEmail.text.includes("bank or card"), false);
  // The refund template speaks of the guest's bank, so only the payment
  // receipt goes out on WhatsApp.
  assert.deepEqual(sentWhatsapp.map((sent) => sent.template),
    ["guest_payment_receipt"]);
});
