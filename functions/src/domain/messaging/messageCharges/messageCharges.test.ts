import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp, type Firestore} from "firebase-admin/firestore";
import {FakeFirestore} from "../../../platform/operations/testFirestore";
import {countryOfWhatsappNumber} from
  "../../../platform/contact/mobileNumber";
import {messageChargeId, type Charge} from
  "../../payments/money/messageCharges";
import {CATCH_RECEIPTS} from "../catchMessaging/whatsappEndpointStops";
import {processCatchWhatsappReceipt} from
  "../catchMessaging/whatsappReceiptConsumer";
import {parseCatchWhatsappWebhook, WEBHOOK_RETENTION_MILLIS} from
  "../catchMessaging/whatsappWebhookProtocol";
import {guestPaymentReceiptInput} from "../guestReceipts/guestPaymentInput";
import {recordGuestReceipts} from "../guestReceipts/recordGuestReceipts";
import type {BridgeConfig} from "../transactional/config";
import {messages, parseMessage} from "../transactional/model";
import {TransactionalMessageWorker} from "../transactional/worker";
import {isDailySettleRun, settleWaitingCharges} from "./chargeAcceptedSends";

const now = 1_800_000_000_000;
const scope = {wabaId: "100", phoneNumberId: "200"};
const phone = "+919000000001";
const off = {email: false, whatsapp: false};
const config: BridgeConfig = {catchWhatsapp: scope, lanes: {
  guestPaymentReceipt: {email: false, whatsapp: true},
  hostMembershipRenewalReminder: off, paymentRequest: off,
  eventRunUpdate: off}};
const chargePath = "organizerMessageCharges/" +
  messageChargeId(scope.phoneNumberId, "wamid.one");
const paid = {purpose: "publicEvent", organizerId: "org", eventId: "ev1",
  recipientUid: "guest", amountPaise: 150_000, currency: "INR",
  refundedAmountPaise: 0, capturedAt: {_seconds: 1, _nanoseconds: 0},
  eventName: "River Walk Social", displayName: "Asha Rao",
  phoneE164: phone, status: "admitted"};

type Pricing = Record<string, unknown> | string | null | undefined;
function status(kind: string, pricing: Pricing, seconds = 1) {
  return parseCatchWhatsappWebhook(Buffer.from(JSON.stringify({
    object: "whatsapp_business_account", entry: [{id: scope.wabaId,
      changes: [{field: "messages", value: {messaging_product: "whatsapp",
        metadata: {phone_number_id: scope.phoneNumberId}, statuses: [{
          id: "wamid.one", status: kind, recipient_id: phone.slice(1),
          timestamp: String(now / 1000 + seconds), pricing}]}}]}]})),
  scope)[0];
}
const utility = {billable: true, pricing_model: "PMP", category: "utility",
  type: "regular"};

async function setup() {
  const fake = new FakeFirestore();
  const db = fake as unknown as Firestore;
  let clock = now;
  let sends = 0;
  fake.write("organizers/org", {name: "Lantern Walks"});
  fake.write("events/ev1", {name: "River Walk Social", organizerId: "org"});
  fake.write("guestPayments/pay-1", paid);
  await recordGuestReceipts(db, {paymentId: "pay-1", before: null,
    after: guestPaymentReceiptInput("pay-1", paid), eventTimeMillis: now, now,
    config});
  const id = fake.entries().find(([path]) =>
    path.startsWith(messages + "/"))![0].split("/")[1];
  const worker = new TransactionalMessageWorker(db, {config: () => config,
    channels: {email: async () => null, whatsapp: async () => async () => {
      sends++;
      return "wamid.one";
    }}, account: async () => ({uid: "guest", email: null, phoneE164: phone,
      displayName: "Asha Rao", disabled: false}), now: () => clock});
  const keep = (event: ReturnType<typeof status>) => {
    fake.write(`${CATCH_RECEIPTS}/${event.eventId}`, {...event,
      receivedAtMillis: clock,
      expiresAt: Timestamp.fromMillis(now + WEBHOOK_RETENTION_MILLIS)});
    return event.eventId;
  };
  return {fake, db, id, worker, keep, sends: () => sends,
    charge: () => fake.read(chargePath) as unknown as Charge | undefined,
    outbox: () => parseMessage(fake.read(`${messages}/${id}`)),
    advance: (ms: number) => {
      clock += ms;
    },
    report: (event: ReturnType<typeof status>) =>
      processCatchWhatsappReceipt(db, keep(event), scope, clock)};
}

test("a sent message is charged to its organizer once it is delivered",
  async () => {
    const s = await setup();
    assert.equal((await s.worker.process(s.id)).reason, "providerAccepted");
    assert.deepEqual([s.charge()?.organizerId, s.charge()?.eventId,
      s.charge()?.messageType, s.charge()?.outcome],
    ["org", "ev1", "guestPaymentReceipt", "waiting"]);
    await s.report(status("sent", utility));
    assert.equal(s.charge()?.outcome, "waiting");
    await s.report(status("read", undefined, 9));
    await s.report(status("delivered", utility, 5));
    await s.report(status("delivered", utility, 5));
    assert.deepEqual([s.charge()?.outcome, s.charge()?.amountMicros,
      s.charge()?.country], ["priced", 115_000, "IN"]);
    const text = JSON.stringify(s.charge());
    for (const secret of [phone.slice(1), "wamid", "Asha"]) {
      assert.equal(text.includes(secret), false);
    }
  });

test("a delivery report that arrives before the send is saved still counts",
  async () => {
    const s = await setup();
    await s.report(status("delivered", utility));
    assert.equal(s.charge(), undefined);
    await s.worker.process(s.id);
    assert.equal(s.charge()?.outcome, "priced");
  });

test("a charge that can't be noted is retried and never resends",
  async () => {
    const s = await setup();
    const collection = s.fake.collection.bind(s.fake);
    let broken = true;
    s.fake.collection = ((name: string) => {
      if (broken && name === "organizerMessageCharges") {
        throw new Error("unavailable");
      }
      return collection(name);
    }) as typeof s.fake.collection;
    const outcome = await s.worker.process(s.id);
    assert.deepEqual([outcome.status, outcome.reason],
      ["retry", "chargeNotNoted"]);
    assert.notEqual(s.outbox().dueAtMillis, null);
    // The webhook is accepted all the same.
    await s.report(status("delivered", utility));
    broken = false;
    s.advance(10 * 60_000);
    assert.equal(await s.worker.processDue(), 1);
    assert.equal(s.charge()?.outcome, "priced");
    assert.equal(s.outbox().dueAtMillis, null);
    assert.equal(s.sends(), 1);
  });

test("the daily repair prices a message whose report was missed", async () => {
  const s = await setup();
  await s.worker.process(s.id);
  // Kept, but nothing read it.
  s.keep(status("delivered", utility));
  assert.deepEqual(await settleWaitingCharges(s.db, now + 86_400_000),
    {waiting: 1, failed: 0});
  assert.equal(s.charge()?.outcome, "priced");
  assert.deepEqual(await settleWaitingCharges(s.db, now + 86_400_000),
    {waiting: 0, failed: 0});
});

test("a failed message costs nothing", async () => {
  const s = await setup();
  await s.worker.process(s.id);
  await s.report(status("failed", utility));
  assert.equal(s.charge()?.outcome, "waiting");
  assert.equal(s.charge()?.amountMicros, 0);
});

test("WhatsApp's pricing is kept, and one it can't read refuses nothing",
  () => {
    assert.deepEqual(status("sent", utility).pricing,
      {billable: true, category: "utility", type: "regular"});
    assert.deepEqual(status("sent", {category: "utility",
      type: "free_customer_service"}).pricing,
    {billable: false, category: "utility", type: "free_customer_service"});
    for (const odd of [undefined, null, "free", {}, {billable: true},
      {category: "utility"}, {billable: true, category: "<b>"}]) {
      const event = status("sent", odd);
      assert.equal(event.deliveryStatus, "sent");
      assert.equal("pricing" in event, false);
    }
  });

test("the price list's country comes from the number", () => {
  assert.equal(countryOfWhatsappNumber("919000000001"), "IN");
  assert.equal(countryOfWhatsappNumber("9779800000000"), "NP");
  assert.equal(countryOfWhatsappNumber("999000000001"), null);
  assert.equal(countryOfWhatsappNumber("not a number"), null);
});

test("one five-minute sweep a day settles what waits, before the bills run",
  () => {
    const midnight = Date.parse("2026-12-27T00:00:00+05:30");
    for (const offset of [0, 1, 4]) {
      const runs = Array.from({length: 288}, (_, index) =>
        midnight + (index * 5 + offset) * 60_000).filter(isDailySettleRun);
      assert.deepEqual(runs, [midnight + (330 + offset) * 60_000]);
    }
  });
