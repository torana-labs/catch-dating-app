import assert from "node:assert/strict";
import {readdirSync, readFileSync} from "node:fs";
import {join, relative} from "node:path";
import test from "node:test";

const src = join(__dirname, "../../../src");
const files = (readdirSync(src, {recursive: true}) as string[])
  .filter((file) => file.endsWith(".ts") && !file.endsWith(".test.ts") &&
    !file.includes("generated"));
const read = (file: string) => readFileSync(join(src, file), "utf8");
const using = (call: RegExp) => files.filter((file) => call.test(read(file)))
  .map((file) => relative(src, join(src, file))).sort();

/** Files that open a channel, and where each asks who it may reach. */
const senders: Record<string, string> = {
  "domain/messaging/automationDeliveryWorker.ts":
    "domain/messaging/contactSuppression.ts",
  "domain/messaging/campaignDeliveryWorker.ts":
    "domain/messaging/contactSuppression.ts",
  "domain/messaging/approvalNotifications/transports.ts":
    "domain/messaging/approvalNotifications/facts.ts",
  "domain/messaging/transactional/channels.ts":
    "domain/messaging/transactional/worker.ts",
  "domain/programmes/programDeliveryWorker.ts":
    "domain/programmes/programDeliveryWorker.ts",
  "platform/messaging/sendMessage.ts": "platform/messaging/sendMessage.ts",
};

/** Files that open a channel for a person nothing has to be chosen for. */
const direct: Record<string, string> = {
  "domain/live/eventSuccess/operations/rcsDispatchStore.ts":
    "the guest agreed to this sender for this event",
  "domain/live/eventSuccess/operations/smsDispatchStore.ts":
    "the guest agreed to this sender for this event",
  "domain/live/eventSuccess/operations/whatsappDispatchStore.ts":
    "the guest agreed to this sender for this event",
  "domain/messaging/catchMessaging/catchSender.ts":
    "an answer on the channel they wrote on, or a reply they asked for",
  "domain/messaging/catchMessaging/whatsappReplyHandlers.ts":
    "an answer on the channel they wrote on",
  "domain/messaging/organizerMessagingSetup.ts":
    "a host's test to their own number",
  "domain/messaging/organizerWhatsappThreads.ts":
    "an answer on the channel they wrote on",
  "domain/payments/money/billNotices.ts": "an organizer's own bill",
  "domain/programmes/programWhatsapp/replies.ts":
    "an answer on the channel they wrote on",
  "surfaces/host/hostAlerts/delivery.ts": "an alert to us",
};

test("a sender asks the message module who it may reach", () => {
  const known = {...senders, ...direct};
  const opens = using(/(?<!function |\.)\bopenChannel\(\s*\w/)
    .filter((file) => file !== "platform/messaging/openChannel.ts");
  assert.deepEqual(opens.filter((file) => !(file in known)), [],
    "Ask channelRefusal or chooseChannels, then list the file above.");
  assert.deepEqual(Object.keys(known).filter((file) =>
    !opens.includes(file)), [], "This file no longer opens a channel.");
  for (const [file, asks] of Object.entries(senders)) {
    assert.match(read(asks), /\b(channelRefusal|chooseChannels)\(/, file);
  }
});
