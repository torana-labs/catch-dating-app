import assert from "node:assert/strict";
import test from "node:test";
import {channelRefusal, permissionFrom, type ChannelPerson} from
  "./channelRefusal";
import type {MessageType} from "./messageTypes";

const india = "+919876543210";
const britain = "+447400123456";
const person = (input: Partial<ChannelPerson> = {}): ChannelPerson => ({
  phoneE164: india, permission: "granted", reachable: true, ...input});
const whatsapp = (type: MessageType, input: Partial<ChannelPerson>) =>
  channelRefusal(type, "whatsapp", person(input));

test("marketing and updates from an organizer need a yes", () => {
  for (const type of ["organizerCampaign", "organizerAutomation",
    "followerUpdate"] as const) {
    assert.equal(whatsapp(type, {}), null, type);
    assert.equal(whatsapp(type, {permission: "unknown"}), "noPermission");
    assert.equal(whatsapp(type, {permission: "stopped"}), "stopped");
  }
});

test("a program's messages go out until the household says no", () => {
  for (const type of ["programReminder", "programAnnouncement"] as const) {
    assert.equal(whatsapp(type, {permission: "unknown"}), null, type);
    assert.equal(whatsapp(type, {permission: "stopped"}), "stopped");
  }
});

test("a guest abroad is still reached on WhatsApp", () => {
  assert.equal(whatsapp("programReminder",
    {phoneE164: britain, permission: "unknown"}), null);
  assert.equal(whatsapp("organizerCampaign", {phoneE164: britain}), null);
  assert.equal(whatsapp("applicationApproved", {phoneE164: britain}), null);
});

test("a text goes only where we have a sender, whatever was agreed", () => {
  const text = (phoneE164: string) =>
    channelRefusal("applicationApproved", "sms", person({phoneE164}));
  assert.equal(text(india), null);
  assert.equal(text(britain), "country");
});

test("a channel the kind doesn't list, or has off, is refused", () => {
  assert.equal(channelRefusal("organizerCampaign", "email", person()),
    "switchedOff");
  assert.equal(whatsapp("eventReminder", {}), "switchedOff");
});

test("a no is the reason given, even where the channel is off", () => {
  for (const type of ["guestPaymentReceipt", "paymentRequest",
    "eventReminder"] as const) {
    assert.equal(whatsapp(type, {permission: "stopped"}), "stopped", type);
  }
});

test("someone without an address is unreachable", () => {
  assert.equal(whatsapp("programReminder",
    {phoneE164: null, reachable: false}), "unreachable");
});

test("a stored answer keeps its meaning", () => {
  assert.deepEqual((["optedIn", "optedOut", "unknown"] as const)
    .map(permissionFrom), ["granted", "stopped", "unknown"]);
});
