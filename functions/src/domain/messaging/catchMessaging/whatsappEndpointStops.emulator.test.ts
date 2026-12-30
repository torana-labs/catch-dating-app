import assert from "node:assert/strict";
import {createHmac} from "node:crypto";
import {test} from "node:test";
import {initializeApp, deleteApp} from "firebase-admin/app";
import {FieldValue, getFirestore, type Firestore, Timestamp} from
  "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {FormPaymentTestStore} from
  "../../forms/formPayments/formPaymentTestStore";
import {recordWhatsappSupportReceipt, supportConversationId} from
  "../supportInbox/conversations";
import {handleCatchWhatsappWebhook, parseCatchWhatsappWebhook,
  WEBHOOK_RETENTION_MILLIS} from "./whatsappWebhookProtocol";
import {persistCatchWhatsappWebhookEvents} from "./whatsappWebhook";
import {CATCH_RECEIPTS, isCatchStopReceipt} from "./whatsappEndpointStops";
import {sendSupportConversationReply} from "./supportConversationReply";

const now = 1800000000000;
const webhook = {wabaId: "123", phoneNumberId: "456",
  appSecret: "mock-app-secret", verifyToken: "t".repeat(32)};

function message(id: string, text: string) {
  return {id, from: "919000000001", timestamp: String(now / 1000),
    type: "text", text: {body: text}};
}
function payload(messages: object[], wabaId = "123") {
  return Buffer.from(JSON.stringify({object: "whatsapp_business_account",
    entry: [{id: wabaId, changes: [{field: "messages", value: {
      messaging_product: "whatsapp", metadata: {phone_number_id: "456"},
      messages,
    }}]}]}));
}
async function receive(db: Firestore, rawBody: Buffer, at = now,
  appSecret = webhook.appSecret) {
  return handleCatchWhatsappWebhook({method: "POST", query: {}, rawBody,
    signature: "sha256=" + createHmac("sha256", appSecret)
      .update(rawBody).digest("hex")}, webhook,
  (events) => persistCatchWhatsappWebhookEvents(db, events, at));
}
function fakeDatabase() {
  const fake = new FormPaymentTestStore();
  const db = fake as unknown as Firestore;
  return {fake, db};
}
test("wired ingress commits STOP first and preserves original receipt TTL",
  async () => {
    const {fake, db} = fakeDatabase();
    // Support is deliberately first in provider order.
    const raw = payload([message("wamid.support", "Please help"),
      message("wamid.stop", " STOP ")]);
    const events = parseCatchWhatsappWebhook(raw, webhook);
    fake.failNextCommit = true;
    assert.equal((await receive(db, raw)).status, 503);
    assert.equal(fake.records.size, 0,
      "Failed STOP cannot publish a same-batch support receipt");
    assert.equal((await receive(db, raw)).status, 200);
    const receiptKey = CATCH_RECEIPTS + "/" + events[1].eventId;
    const original = fake.records.get(receiptKey)!;
    assert.equal((await receive(db, raw, now + 5000)).status, 200);
    assert.deepEqual(fake.records.get(CATCH_RECEIPTS + "/" + events[1].eventId),
      original);
    assert.equal((original.expiresAt as Timestamp).toMillis(),
      now + WEBHOOK_RETENTION_MILLIS);
  });

test("signature and tenant rejection cannot create a suppression record",
  async () => {
    const {fake, db} = fakeDatabase();
    assert.equal((await receive(db, payload([message("wamid.stop", "stop")]),
      now, "foreign-secret")).status, 401);
    assert.equal((await receive(db, payload([message("wamid.stop", "stop")],
      "999"))).status, 403);
    assert.equal(fake.records.size, 0);
  });

test("only untruncated dispatchable text commands enter the STOP path", () => {
  const [event] = parseCatchWhatsappWebhook(payload([
    message("wamid.stop", " UnSubscribe ")]), webhook);
  assert.equal(isCatchStopReceipt(event), true);
  for (const patch of [{textTruncated: true}, {messageType: "button"},
    {text: "Please stop the video"}, {participantId: "invalid"}]) {
    assert.equal(isCatchStopReceipt({...event, ...patch}), false);
  }
});

test("a signed STOP blocks every reply not already claimed",
  {skip: !process.env.FIRESTORE_EMULATOR_HOST, timeout: 30000}, async () => {
    assert.match(process.env.FIRESTORE_EMULATOR_HOST!,
      /^(localhost|127\.0\.0\.1):[0-9]+$/u);
    for (const order of ["claim-first", "stop-first"] as const) {
      const app = initializeApp({projectId: `demo-catch-stop-${order}`},
        `stop-${order}-${Date.now()}`);
      const db = getFirestore(app);
      const clock = () => now + 1000;
      const conversationId = supportConversationId("whatsapp",
        "+919000000001");
      const ask = payload([message("wamid.support", "Please help")]);
      const stop = payload([message("wamid.stop", "stop")]);
      const [asked] = parseCatchWhatsappWebhook(ask, webhook);
      let sends = 0;
      const receiveStop = async () => {
        assert.equal((await receive(db, stop)).status, 200);
      };
      const reply = (clientRequestId: string, hooks: {
        beforeClaim?: () => Promise<void>; beforeSend?: () => Promise<void>;
      } = {}) => sendSupportConversationReply({
        auth: {uid: "agent", token: {support: true}}, app: {appId: "admin"},
        rawRequest: {headers: {}},
        data: {purpose: "supportConversation", conversationId,
          clientRequestId, body: "Here is the help.", savedReplyId: null},
      } as unknown as CallableRequest<unknown>, {
        config: () => ({enabled: true, wabaId: "123", phoneNumberId: "456"}),
        db: () => db,
        now: clock,
        rateLimit: async () => undefined,
        // The sender is opened before the claim and used after it.
        sender: async () => {
          await hooks.beforeClaim?.();
          return async () => {
            await hooks.beforeSend?.();
            return `wamid.out${++sends}`;
          };
        },
        serverTimestamp: () => FieldValue.serverTimestamp(),
      });
      try {
        assert.equal((await receive(db, ask)).status, 200);
        await recordWhatsappSupportReceipt({firestore: () => db,
          now: () => Timestamp.fromMillis(clock()),
          findUidByPhone: async () => null}, asked);
        if (order === "claim-first") {
          const sent = await reply("request-0001", {beforeSend: receiveStop});
          assert.equal(sent.providerMessageId, "wamid.out1");
        } else {
          await assert.rejects(reply("request-0001",
            {beforeClaim: receiveStop}), /stop messaging/u);
        }
        await assert.rejects(reply("request-0002"), /stop messaging/u);
        assert.equal(sends, order === "claim-first" ? 1 : 0);
      } finally {
        for (const collection of await db.listCollections()) {
          await db.recursiveDelete(collection);
        }
        await deleteApp(app);
      }
    }
  });
