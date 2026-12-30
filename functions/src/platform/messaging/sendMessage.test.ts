import {seededRecord} from
  "../../platform/testing/storedRecord";
import assert from "node:assert/strict";
import test from "node:test";
import type {FcmParams} from "../push/notifications";
import {chooseDevices, sendMessage, type Message} from "./sendMessage";

const at = (millis: number) => ({toMillis: () => millis});
const guestPhone = {appRole: "consumer", token: "phone", updatedAt: at(2)};
const guestTablet = {appRole: "consumer", token: "tablet", updatedAt: at(1)};
const hostPhone = {appRole: "host", token: "host-phone", updatedAt: at(3)};

const gone = () => Object.assign(new Error("gone"),
  {code: "messaging/registration-token-not-registered"});

function world(options: {user?: Record<string, unknown> | null;
  devices?: Record<string, unknown>[]; fails?: Record<string, Error>;
  stopped?: unknown} = {}) {
  const {user = {}, devices = [guestPhone, guestTablet, hostPhone],
    fails = {}, stopped} = options;
  const pushes: FcmParams[] = [];
  const removed: string[] = [];
  let userReads = 0;
  const rows = devices.map((data) => ({data: () => data, updateTime: "v1",
    ref: {delete: async () => {
      removed.push(String(data.token));
    }}}));
  const db = {collection: (path: string) => path === "users" ?
    {doc: () => ({get: async () => {
      userReads++;
      return {data: () => user ?
        seededRecord("users/guest-1", user) : undefined};
    }})} : path === "messagingStops" ?
      {doc: () => ({get: async () =>
        ({exists: stopped !== undefined, data: () => stopped})})} :
      {limit: () => ({get: async () => ({docs: rows})})},
  } as unknown as FirebaseFirestore.Firestore;
  const send = (message: Partial<Message> = {}) => sendMessage(db, {
    type: "eventChanged", uid: "guest-1",
    content: {type: "eventUpdated", title: "Moved", body: "New time",
      eventId: "event-1"}, ...message}, async (push) => {
    pushes.push(push);
    const error = fails[push.token];
    if (error) throw error;
  });
  return {send, pushes, removed, reads: () => userReads};
}

test("a message rings the newest device with exactly what was asked",
  async () => {
    const {send, pushes} = world();
    assert.deepEqual(await send(), {status: "accepted"});
    assert.deepEqual(pushes, [{type: "eventUpdated", title: "Moved",
      body: "New time", eventId: "event-1", token: "phone"}]);
  });

test("a chat rings every device of the app it is for", async () => {
  const guest = world();
  await guest.send({type: "chatMessage"});
  assert.deepEqual(guest.pushes.map((push) => push.token),
    ["phone", "tablet"]);
  const host = world({user: null});
  await host.send({type: "chatMessage", app: "host"});
  assert.deepEqual(host.pushes.map((push) => push.token), ["host-phone"]);
});

test("settings, a mute, no account and no device each stop it", async () => {
  const cases: [Parameters<typeof world>[0], Partial<Message>, string][] = [
    [{user: {prefsRunStatusUpdates: false}}, {}, "setting"],
    [{}, {type: "organizerNews", muted: true}, "setting"],
    [{user: null}, {}, "setting"],
    // Cross Paths needs an explicit yes.
    [{user: {prefsCrossPathsInvitations: false}},
      {type: "crossPathsInvitation"}, "setting"],
    [{user: {prefsMessages: false}}, {type: "chatMessage", app: "host"},
      "setting"],
    [{devices: [hostPhone]}, {}, "unreachable"],
  ];
  for (const [options, message, reason] of cases) {
    const {send, pushes} = world(options);
    assert.deepEqual(await send(message), {status: "notSent", reason});
    assert.deepEqual(pushes, []);
  }
});

test("settings the caller has read are not read again", async () => {
  const {send, reads} = world({user: null});
  assert.equal((await send({person: {settings: {}}})).status, "accepted");
  assert.equal((await send({person: {settings: undefined}})).status,
    "notSent");
  assert.equal(reads(), 0);
});

test("a dead device is forgotten and never fails the caller", async () => {
  const {send, removed} = world({devices: [guestPhone],
    fails: {phone: gone()}});
  assert.equal((await send()).status, "failed");
  assert.deepEqual(removed, ["phone"]);
  const chat = world({fails: {phone: gone()}});
  assert.equal((await chat.send({type: "chatMessage"})).status, "accepted");
  assert.deepEqual(chat.removed, ["phone"]);
  const outage = world({fails: {phone: new Error("unavailable")}});
  assert.equal((await outage.send()).status, "failed");
  assert.deepEqual(outage.removed, [], "an outage keeps the device");
  assert.equal(outage.pushes.length, 1, "it may have rung, so ring no other");
});

test("the next newest device rings when the newest is gone", async () => {
  const {send, pushes, removed} = world({fails: {phone: gone()}});
  assert.deepEqual(await send({type: "eventCancelled"}),
    {status: "accepted"});
  assert.deepEqual(pushes.map((push) => push.token), ["phone", "tablet"]);
  assert.deepEqual(removed, ["phone"]);
});

test("a caller in a transaction gets the same answer without sending", () => {
  const devices = [guestPhone, guestTablet, hostPhone];
  assert.deepEqual(chooseDevices({type: "eventChatMessage", devices,
    settings: {}}), {tokens: ["phone", "tablet"], reason: null});
  assert.deepEqual(chooseDevices({type: "eventChatMessage", devices,
    settings: {prefsMessages: false}}), {tokens: [], reason: "setting"});
});

test("nothing rings while staff have stopped the app", async () => {
  // A stop we can't read counts as one.
  for (const stopped of [{channels: ["app"]}, {channels: "app"}]) {
    const {send, pushes} = world({stopped});
    assert.deepEqual(await send(), {status: "notSent", reason: "paused"});
    assert.deepEqual(pushes, []);
  }
  const {send} = world({stopped: {channels: ["whatsapp", "sms"]}});
  assert.deepEqual(await send(), {status: "accepted"});
});
