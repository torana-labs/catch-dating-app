import assert from "node:assert/strict";
import test from "node:test";
import {canonicalMarkets} from "../locations/marketConfig";
import {channelsForPhone, type Channel} from "./channels";
import {chooseChannels, type ChannelRule, type ChoiceInput} from "./chooser";
import {messageRules} from "./messageTypes";

const all: Channel[] = ["app", "whatsapp", "rcs", "sms", "email"];
const allOn = (rule: ChannelRule): ChannelRule => ({...rule, off: []});
const cancelled = allOn(messageRules.eventCancelled);
const receipt: ChannelRule = {purpose: "billing",
  legs: [["whatsapp"], ["email"]], off: []};
const reminder: ChannelRule = {purpose: "reminder",
  legs: [["app", "whatsapp"]], off: []};
const marketing: ChannelRule = {purpose: "marketing",
  legs: [["whatsapp", "sms", "email"]], off: []};

const given = (input: Partial<ChoiceInput> = {}): ChoiceInput => ({
  country: new Set(all), settingOff: false,
  permission: {whatsapp: "granted"}, reachable: new Set(all), ...input});
const without = (...channels: Channel[]) =>
  new Set(all.filter((channel) => !channels.includes(channel)));

test("a cancelled event uses the app first and never a text beside WhatsApp",
  () => {
    const choice = chooseChannels(cancelled, given());
    assert.deepEqual(choice.legs, [["app", "whatsapp", "email"]]);
    assert.equal(choice.skipped.sms, "whatsappReaches");
  });

test("a cancelled event falls to WhatsApp, then a text, then email", () => {
  const cases: [Partial<ChoiceInput>, Channel[][]][] = [
    [{reachable: without("app")}, [["whatsapp", "email"]]],
    [{permission: {}, country: without("rcs"), reachable: without("app")},
      [["sms", "email"]]],
    [{permission: {}, reachable: new Set(["email"])}, [["email"]]],
    [{reachable: new Set()}, []],
  ];
  for (const [input, legs] of cases) {
    assert.deepEqual(chooseChannels(cancelled, given(input)).legs, legs);
  }
});

test("turning a kind off silences it, except what a person must know", () => {
  assert.deepEqual(chooseChannels(reminder, given({settingOff: true})).legs,
    []);
  const known = chooseChannels(cancelled, given({settingOff: true}));
  assert.deepEqual(known.legs, [["whatsapp", "email"]]);
  assert.equal(known.skipped.app, "setting");
});

test("a receipt goes out on WhatsApp and by email, each on its own", () => {
  assert.deepEqual(chooseChannels(receipt, given()).legs,
    [["whatsapp"], ["email"]]);
  assert.deepEqual(chooseChannels(receipt, given({permission: {}})).legs,
    [["email"]]);
});

test("a reminder reaches WhatsApp only with a yes", () => {
  const noApp = {reachable: without("app")};
  assert.deepEqual(chooseChannels(reminder, given(noApp)).legs,
    [["whatsapp"]]);
  assert.equal(chooseChannels(reminder,
    given({...noApp, permission: {}})).skipped.whatsapp, "noPermission");
});

test("marketing uses only channels the person agreed to", () => {
  assert.deepEqual(chooseChannels(marketing, given({permission: {}})).legs,
    []);
  assert.deepEqual(chooseChannels(marketing,
    given({permission: {email: "granted"}})).legs, [["email"]]);
});

test("STOP and an off channel each win on their own", () => {
  for (const rule of [cancelled, receipt, reminder, marketing]) {
    for (const [on, input, reason] of [
      [rule, {permission: {whatsapp: "stopped"}}, "stopped"],
      [{...rule, off: ["whatsapp"]}, {}, "switchedOff"],
    ] as const) {
      const choice = chooseChannels(on, given(input));
      assert.ok(!choice.legs.flat().includes("whatsapp"));
      assert.equal(choice.skipped.whatsapp, reason);
    }
  }
});

test("the country decides only for someone who has not chosen WhatsApp", () => {
  const abroad = {country: without("whatsapp")};
  const unasked = {...cancelled, whatsappBeforeAnswer: true} as const;
  assert.equal(chooseChannels(unasked, given({...abroad, permission: {}}))
    .skipped.whatsapp, "country");
  assert.ok(chooseChannels(cancelled, given(abroad)).legs.flat()
    .includes("whatsapp"));
  // A yes doesn't give us a text sender where we have none.
  assert.equal(chooseChannels(cancelled, given({country: without("sms"),
    permission: {sms: "granted"}})).skipped.sms, "country");
});

test("agreed channels stay off until someone switches them on", () => {
  // Emptying one of these starts new, paid messages to real people.
  const off = Object.fromEntries(Object.entries(messageRules)
    .filter(([, rule]) => rule.off.length > 0)
    .map(([type, rule]) => [type, [...rule.off]]));
  assert.deepEqual(off, {bookingConfirmed: ["whatsapp"],
    eventCancelled: ["whatsapp", "rcs", "sms"],
    eventChanged: ["whatsapp", "rcs", "sms"], organizerNews: ["whatsapp"],
    eventReminder: ["whatsapp"], guestPaymentReceipt: ["whatsapp"],
    paymentRequest: ["whatsapp"],
    hostMembershipRenewalReminder: ["whatsapp", "email"],
    cityOpening: ["whatsapp"]});
  for (const type of ["organizerNews", "eventReminder"] as const) {
    assert.deepEqual(chooseChannels(messageRules[type], given()).legs,
      [["app"]], type);
  }
  for (const type of ["eventCancelled", "eventChanged"] as const) {
    assert.deepEqual(chooseChannels(messageRules[type], given()).legs,
      [["app", "email"]], type);
  }
});

test("every country we serve has its channels, going by the phone", () => {
  const served: Record<string, [string, Channel[]]> = {
    IN: ["+919876543210", ["app", "whatsapp", "sms", "email"]],
    NP: ["+9779812345678", ["app", "whatsapp", "email"]],
    AU: ["+61412345678", ["app", "whatsapp", "email"]],
    US: ["+12125550123", ["app", "rcs", "sms", "email"]],
  };
  assert.deepEqual(Object.keys(served).sort(),
    [...new Set(canonicalMarkets.map((market) => market.countryIsoCode))]
      .sort());
  for (const [phone, channels] of Object.values(served)) {
    assert.deepEqual([...channelsForPhone(phone)], channels, phone);
  }
  // Canada shares +1 with the United States but isn't a country we text.
  for (const phone of ["+14165550123", "not a phone", null]) {
    assert.deepEqual([...channelsForPhone(phone)], ["app", "email"]);
  }
});
