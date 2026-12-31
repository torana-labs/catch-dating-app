import assert from "node:assert/strict";
import test from "node:test";
import {messageRules, messageTypeForSetting} from "./messageTypes";
import {openChannel} from "./openChannel";
import {stoppedChannels} from "./stop";

function platform(initial?: unknown) {
  let stop = initial;
  let reads = 0;
  let broken = false;
  const db = {collection: () => ({doc: () => ({get: async () => {
    reads++;
    if (broken) throw new Error("unavailable");
    return {exists: stop !== undefined, data: () => stop};
  }})})} as unknown as FirebaseFirestore.Firestore;
  return {db, reads: () => reads,
    set: (value: unknown) => {
      stop = value;
    },
    break: (value: boolean) => {
      broken = value;
    }};
}

test("an open channel hands the message to its provider", async () => {
  const {db} = platform();
  const whatsapp = await openChannel(db, "organizerCampaign", "whatsapp");
  const sent: unknown[] = [];
  const provider = {sendTemplate: async (message: unknown) => {
    sent.push(message);
    return {providerMessageId: "wamid.1"};
  }};
  const message = {toE164: "+919800000001"} as never;
  assert.deepEqual(await whatsapp!.sendTemplate(provider, message),
    {providerMessageId: "wamid.1"});
  assert.deepEqual(sent, [message]);
});

test("a channel that is switched off never opens", async () => {
  const {db, reads} = platform();
  for (const channel of ["whatsapp", "sms", "email"] as const) {
    assert.equal(await openChannel(db, "eventCancelled", channel), null);
  }
  assert.equal(await openChannel(db, "eventReminder", "whatsapp"), null);
  assert.equal(reads(), 0);
});

test("a stop closes its channel for every kind, programs included",
  async () => {
    const {db} = platform({channels: ["whatsapp"]});
    for (const type of ["programReminder", "organizerCampaign",
      "organizerAutomation", "followerUpdate", "conversationReply",
      "applicationApproved", "eventDayNotice"] as const) {
      assert.equal(await openChannel(db, type, "whatsapp"), null, type);
    }
    assert.ok(await openChannel(db, "applicationApproved", "email"));
    assert.ok(await openChannel(db, "staffTask", "app"));
  });

test("a stop reaches a running server within ten seconds", async () => {
  const {db, reads, set} = platform();
  assert.equal((await stoppedChannels(db, 1_000)).size, 0);
  set({channels: ["email"]});
  assert.equal((await stoppedChannels(db, 10_999)).size, 0);
  assert.equal(reads(), 1);
  assert.deepEqual([...await stoppedChannels(db, 11_000)], ["email"]);
});

test("a stop that can't be read never lets a message through", async () => {
  const world = platform();
  world.break(true);
  await assert.rejects(openChannel(world.db, "operatorAlert", "email"));
  // The failure is not remembered.
  world.break(false);
  assert.ok(await openChannel(world.db, "operatorAlert", "email"));
  for (const value of [{}, {channels: null}, {channels: ["fax"]}, "stop"]) {
    const {db} = platform(value);
    assert.equal((await stoppedChannels(db)).size, 5);
  }
});

test("a setting names the kind of message it turns off", () => {
  for (const setting of ["matches", "messages", "eventReminders",
    "eventStatusUpdates", "organizerUpdates", "weeklyRoundup",
    "crossPathsInvitations"]) {
    const type = messageTypeForSetting(setting);
    assert.ok(type);
    assert.equal(messageRules[type].setting, setting);
  }
  assert.equal(messageTypeForSetting("newsletter"), null);
  assert.equal(messageTypeForSetting("toString"), null);
});
