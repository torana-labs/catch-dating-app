import {seedDoc} from
  "../../../platform/testing/storedRecord";
import assert from "node:assert/strict";
import {test} from "node:test";
import {initializeApp, deleteApp} from "firebase-admin/app";
import {getFirestore, Timestamp, type Firestore} from
  "firebase-admin/firestore";
import {FormPaymentTestStore} from
  "../../forms/formPayments/formPaymentTestStore";
import {recordWhatsappSupportReceipt, supportConversationId} from
  "../supportInbox/conversations";
import {claimSupportWhatsappReply, completeSupportWhatsappReply} from
  "../supportInbox/whatsappReplies";
import {parseCatchWhatsappWebhook, WEBHOOK_RETENTION_MILLIS} from
  "./whatsappWebhookProtocol";
import {CATCH_ENDPOINT_STOPS, CATCH_RECEIPTS, readCatchReceipt} from
  "./whatsappEndpointStops";
import {consumeSupportReplyStatus, processCatchWhatsappReceipt} from
  "./whatsappReceiptConsumer";
import {onCatchWhatsappWebhookEventCreated} from
  "../../../entries/catchMessaging/wiring/nominations";

const time = 1800000000000;
const scope = {wabaId: "123", phoneNumberId: "456"};

/** One stored delivery status for the message we sent. */
function statusReceipt(status: string, start = time) {
  const raw = Buffer.from(JSON.stringify({object: "whatsapp_business_account",
    entry: [{id: scope.wabaId, changes: [{field: "messages", value: {
      messaging_product: "whatsapp", metadata: {phone_number_id: "456"},
      statuses: [{id: "wamid.outbound", status, timestamp:
        String(start / 1000 + 1), recipient_id: "919000000001"}],
    }}]}]}));
  return {...parseCatchWhatsappWebhook(raw, scope)[0],
    receivedAtMillis: start + 2000,
    expiresAt: Timestamp.fromMillis(start + WEBHOOK_RETENTION_MILLIS)};
}
function store(fake: FormPaymentTestStore, status: string) {
  const receipt = statusReceipt(status);
  fake.records.set(CATCH_RECEIPTS + "/" + receipt.eventId, receipt);
  return receipt.eventId;
}

test("inbound messages reach the router; STOPs and statuses never do",
  async () => {
    const fake = new FormPaymentTestStore();
    const db = fake as unknown as Firestore;
    const inbound = (id: string, body: string) => {
      const raw = Buffer.from(JSON.stringify({
        object: "whatsapp_business_account",
        entry: [{id: scope.wabaId, changes: [{field: "messages", value: {
          messaging_product: "whatsapp", metadata: {phone_number_id: "456"},
          messages: [{id, from: "919000000001", type: "text",
            timestamp: String(time / 1000 + 1), text: {body}}],
        }}]}]}));
      const event = parseCatchWhatsappWebhook(raw, scope)[0];
      fake.records.set(CATCH_RECEIPTS + "/" + event.eventId, {...event,
        receivedAtMillis: time + 2000,
        expiresAt: Timestamp.fromMillis(time + WEBHOOK_RETENTION_MILLIS)});
      return event.eventId;
    };
    const routed: string[] = [];
    const route = async (receipt: {text: string | null}) => {
      routed.push(receipt.text ?? "");
    };
    assert.equal(await processCatchWhatsappReceipt(db,
      inbound("wamid.nomination", "@moonmoth.example"), scope, time + 3000,
      route),
    "unchanged");
    assert.equal(await processCatchWhatsappReceipt(db,
      inbound("wamid.stop", "STOP"), scope, time + 3000, route), "applied");
    await processCatchWhatsappReceipt(db, store(fake, "delivered"), scope,
      time + 3000, route);
    assert.deepEqual(routed, ["@moonmoth.example"]);
  });

test("a receipt for another number is left alone", async () => {
  const fake = new FormPaymentTestStore();
  const db = fake as unknown as Firestore;
  const eventId = store(fake, "delivered");
  const before = new Map(fake.records);
  for (const other of [{...scope, phoneNumberId: "999"},
    {...scope, wabaId: "999"}]) {
    assert.equal(await processCatchWhatsappReceipt(db, eventId, other,
      time + 3000), "unmatched");
  }
  assert.deepEqual(fake.records, before);
  await assert.rejects(processCatchWhatsappReceipt(db, "cwhe_other", scope,
    time + 3000), /Invalid Catch receipt identity/);
});

test("a malformed or expired status never reaches a conversation",
  async () => {
    const untouched = new Proxy({}, {get: () => {
      throw new Error("Refused status read the database");
    }}) as Firestore;
    const receipt = readCatchReceipt(statusReceipt("delivered"));
    for (const patch of [{participantId: "invalid"}, {errorCodes: [131026]},
      {deliveryStatus: null}, {eventKind: "inbound" as const},
      {expiresAt: Timestamp.fromMillis(time)}]) {
      assert.equal(await consumeSupportReplyStatus(untouched,
        {...receipt, ...patch}, time + 3000), "deferred");
    }
  });

test("the exported trigger is off by default and reads nothing",
  async () => {
    const key = "CATCH_WHATSAPP_RECEIPT_CONSUMERS_ENABLED";
    const previous = process.env[key];
    delete process.env[key];
    try {
      const data = new Proxy({}, {get: () => {
        throw new Error("Disabled trigger accessed event data");
      }});
      await onCatchWhatsappWebhookEventCreated.run({data} as never);
    } finally {
      if (previous === undefined) delete process.env[key];
      else process.env[key] = previous;
    }
  });

test("the exported trigger updates a sent reply once, for its own number",
  {skip: !process.env.FIRESTORE_EMULATOR_HOST}, async () => {
    assert.match(process.env.FIRESTORE_EMULATOR_HOST!,
      /^(localhost|127\.0\.0\.1):[0-9]+$/u);
    const keys = ["CATCH_WHATSAPP_RECEIPT_CONSUMERS_ENABLED",
      "CATCH_WHATSAPP_WABA_ID", "CATCH_WHATSAPP_PHONE_NUMBER_ID"];
    const previous = keys.map((key) => process.env[key]);
    keys.forEach((key, i) => {
      process.env[key] = ["true", "123", "456"][i];
    });
    const app = initializeApp({projectId: "demo-catch-receipts"});
    const db = getFirestore(app);
    // The trigger reads the real clock, so the reply sits just behind it.
    const start = Math.floor(Date.now() / 1000) * 1000 - 3000;
    const at = () => Timestamp.fromMillis(start);
    const conversationId = supportConversationId("whatsapp",
      "+919000000001");
    const reply = {conversationId, messageId: "cwsupport_1", bodyHash: "a".repeat(64)};
    const messageRef = db.doc(
      `supportConversations/${conversationId}/messages/${reply.messageId}`);
    const deliver = async (status: string) => {
      const receipt = statusReceipt(status, start);
      const ref = db.collection(CATCH_RECEIPTS).doc(receipt.eventId);
      await seedDoc(ref, receipt);
      const data = await ref.get();
      for (let run = 0; run < 2; run++) {
        await onCatchWhatsappWebhookEventCreated.run(
          {params: {eventId: receipt.eventId}, data} as never);
      }
      assert.deepEqual((await ref.get()).data(), data.data());
      return (await messageRef.get()).get("deliveryState");
    };
    try {
      await recordWhatsappSupportReceipt({firestore: () => db, now: at,
        findUidByPhone: async () => null}, {eventId: "cwhe_1",
        eventKind: "inbound", messageType: "text",
        participantId: "919000000001", text: "Please help",
        providerTimestampSeconds: String(start / 1000)});
      await claimSupportWhatsappReply(db, {...reply, text: "Here is the help.",
        authorUid: "agent", savedReplyId: null}, {now: at,
        stopRef: () => db.collection(CATCH_ENDPOINT_STOPS).doc("none")});
      await completeSupportWhatsappReply(db, {...reply,
        providerMessageId: "wamid.outbound", now: at()});
      assert.equal(await deliver("delivered"), "delivered");
      process.env[keys[2]] = "999";
      assert.equal(await deliver("read"), "delivered");
    } finally {
      for (const collection of await db.listCollections()) {
        await db.recursiveDelete(collection);
      }
      await deleteApp(app);
      keys.forEach((key, i) => {
        if (previous[i] === undefined) delete process.env[key];
        else process.env[key] = previous[i];
      });
    }
  });
