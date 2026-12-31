import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import type {Firestore} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {canonicalMarkets} from "../../../platform/locations/marketConfig";
import {messageRules} from "../../../platform/messaging/messageTypes";
import {FakeFirestore} from "../../../platform/operations/testFirestore";
import {contractValidator} from
  "../../../platform/testing/contractTestValidators";
import {validateAdminManageNotifySignupsCallablePayload} from
  "../../../platform/generated/validators/adminManageNotifySignupsInput";
import {catchEndpointHash, catchStopId} from
  "../../messaging/catchMessaging/whatsappReply";
import type {BridgeConfig} from "../../messaging/transactional/config";
import {TransactionalMessageWorker} from
  "../../messaging/transactional/worker";
import {adminListNotifySignupsHandler, adminManageNotifySignupsHandler,
  type NotifySignupDeps} from "./adminNotifySignups";
import {maskPhone} from "./signups";

type Data = Record<string, unknown>;
// Noon in India.
const NOW = Date.UTC(2027, 0, 9, 6, 30);
const DAY = 24 * 3_600_000;
const SCOPE = {wabaId: "1", phoneNumberId: "2"};
const open = canonicalMarkets.find((market) => market.lifecycle === "live" &&
  market.countryIsoCode === "IN")!;
const closed = canonicalMarkets.find((market) =>
  market.lifecycle === "waitlist" && market.countryIsoCode === "IN")!;
const person = (n: number) => `+91980000000${n}`;
const validNotice = contractValidator("LaunchWaitlistDocument");

const notice = (n: number, more: Data = {}) => ({channel: "whatsapp",
  notice: "cityLaunch", phone: person(n), city: open.label,
  cityId: open.marketId, role: "member", source: "example.com",
  consents: {launchNotice: {granted: true, channel: "whatsapp"},
    marketing: {granted: false, channel: "whatsapp"}},
  createdAt: Timestamp.fromMillis(NOW - n * DAY), ...more});

function setup({on = true, now = NOW} = {}) {
  const store = new FakeFirestore();
  store.write("launchWaitlist/one", notice(1, {interests: ["runs"]}));
  store.write("launchWaitlist/two", notice(2,
    {interests: ["quizzes", "runs", "a word we don't list"]}));
  // The same person, who typed the city another way.
  store.write("launchWaitlist/twoAgain", notice(2, {city: "the city",
    interests: ["runs"],
    createdAt: Timestamp.fromMillis(NOW - 20 * DAY)}));
  store.write("launchWaitlist/stopped", notice(3));
  store.write("launchWaitlist/app", notice(4, {notice: "appLaunch",
    consents: {launchNotice: {granted: true, channel: "whatsapp"},
      newPlans: {granted: true}, marketing: {granted: true}}}));
  store.write("launchWaitlist/elsewhere", notice(5, {cityId: null,
    city: "=Smallville"}));
  store.write("launchWaitlist/waiting", notice(6, {cityId: closed.marketId,
    city: closed.label}));
  store.write("launchWaitlist/host", {channel: "email", role: "host",
    email: "host@example.com", phone: person(7)});
  store.write("catchWhatsappEndpointStops/" +
    catchStopId(SCOPE, catchEndpointHash(person(3))), {stopped: true});
  const db = store as unknown as Firestore;
  let clock = now;
  const config = (): BridgeConfig => ({
    lanes: {cityOpening: {whatsapp: on}}, catchWhatsapp: SCOPE});
  const deps: NotifySignupDeps = {firestore: () => db, now: () => clock,
    config, checkRateLimit: async () => undefined,
    serverTimestamp: () => Timestamp.fromMillis(clock) as never};
  const call = (data: Data, role: string) => ({data,
    auth: {uid: `${role}-1`, token: {[role]: true}},
    rawRequest: {headers: {}}}) as unknown as CallableRequest<unknown>;
  const texts: {to: string; template: string}[] = [];
  const worker = new TransactionalMessageWorker(db, {config,
    now: () => clock, account: async () => null, channels: {
      email: async () => null,
      whatsapp: async () => async (to, template) => {
        texts.push({to, template});
        return `wamid.${texts.length}`;
      }}});
  return {store, texts, worker,
    wait: (millis: number) => {
      clock += millis;
    },
    list: (data: Data = {}, role = "admin") =>
      adminListNotifySignupsHandler(call(data, role), deps),
    manage: (data: Data, role = "adminOwner") =>
      adminManageNotifySignupsHandler(call(data, role), deps),
    audits: () => store.entries()
      .filter(([path]) => path.startsWith("adminAuditLogs/"))
      .map(([, value]) => value)};
}

const refused = (code: string) => (error: {code?: string}) =>
  error.code === code;

test("the list counts people by city and by what they asked for", async () => {
  const h = setup();
  const all = await h.list();
  const seen = Object.fromEntries(all.groups.map((group) =>
    [`${group.label} ${group.notice}`, [group.people, group.last7]]));
  assert.deepEqual(seen, {
    [`${open.label} cityLaunch`]: [3, 2],
    [`${open.label} appLaunch`]: [1, 1],
    [`${closed.label} cityLaunch`]: [1, 1],
    "=Smallville cityLaunch": [1, 1]});
  assert.equal(all.people, 6);
  assert.equal(all.complete, true);
  // What they'd come to, each person once, most wanted first.
  assert.deepEqual(all.groups.map((group) => group.interests).filter(
    (interests) => interests.length > 0), [[{label: "Run clubs", people: 2},
    {label: "Quiz and game nights", people: 1}]]);
  const app = await h.list({notice: "appLaunch"});
  assert.deepEqual(app.signups.map((row) =>
    [row.phoneMasked, row.newPlans, row.marketing]),
  [["+91 ••••• 0004", true, true]]);
  // Nothing on the screen gives a number away.
  assert.doesNotMatch(JSON.stringify(all), /91980/u);
});

test("a number is masked after its own country's code", () => {
  assert.equal(maskPhone("+9779812345678"), "+977 ••••• 5678");
  assert.equal(maskPhone("+12125550123"), "+1 ••••• 0123");
});

test("an export holds the numbers and says who took them", async () => {
  const h = setup();
  const {export: file} = await h.manage({action: "export",
    notice: "cityLaunch", cityKey: "other:=smallville"}, "admin");
  assert.equal(file?.fileName, "get-notified-2027-01-09.csv");
  assert.equal(file?.rowCount, 1);
  // A spreadsheet must not run what someone typed as their city.
  assert.match(file!.csv, /'\+919800000005,'=Smallville,City opening/u);
  assert.equal(h.audits()[0].actorUid, "admin-1");
  const {recentExports} = await h.list();
  assert.deepEqual(recentExports, [{byUid: "admin-1", atMillis: NOW,
    people: 1, label: "City opening, =Smallville"}]);
  await assert.rejects(h.manage({action: "export", cityKey: "other:none"}),
    refused("failed-precondition"));
});

test("only the two roles that may see numbers get in", async () => {
  const h = setup();
  for (const role of ["support", "salesStaff", "safetyReviewer"]) {
    await assert.rejects(h.list({}, role), refused("permission-denied"));
    await assert.rejects(h.manage({action: "export"}, role),
      refused("permission-denied"));
  }
});

/** Runs as it will once the template is approved and the rule switched on. */
async function switchedOn(run: () => Promise<unknown>) {
  const rule = messageRules.cityOpening as {off: readonly string[]};
  const {off} = rule;
  rule.off = [];
  try {
    await run();
  } finally {
    rule.off = off;
  }
}

test("an approved city is told once each, never those who said stop", () =>
  switchedOn(async () => {
    const h = setup();
    const review = async () =>
      (await h.list({openingCityId: open.marketId})).opening!;
    const opening = await review();
    assert.equal(opening.people, 2);
    assert.equal(opening.stopped, 1);
    assert.equal(opening.blockedBy, null);
    assert.match(opening.message!, new RegExp(`now open in ${open.label}`,
      "u"));
    const approve = {action: "approveOpening", cityId: open.marketId,
      people: opening.people, reviewHash: opening.reviewHash};
    assert.ok(validateAdminManageNotifySignupsCallablePayload({...approve}));
    await assert.rejects(h.manage(approve, "admin"),
      refused("permission-denied"));
    await assert.rejects(h.manage({...approve, people: 9}),
      refused("aborted"));

    assert.equal((await h.manage(approve)).queued, 2);
    await h.worker.processDue();
    assert.deepEqual(h.texts.map(({to}) => to).sort(),
      [person(1), person(2)]);
    assert.ok(h.texts.every(({template}) => template === "city_open"));
    assert.ok(validNotice(h.store.read("launchWaitlist/one")),
      JSON.stringify(validNotice.errors));

    const after = await review();
    assert.deepEqual([after.people, after.messaged, after.blockedBy],
      [0, 2, "nobody"]);
    await assert.rejects(h.manage(approve), refused("failed-precondition"));
    // Asking again after being told, however it is spelt, sends nothing.
    h.store.write("launchWaitlist/twoOnceMore", notice(2));
    assert.equal((await review()).people, 0);
    // The outbox never holds a number.
    assert.ok(h.store.entries().filter(([path]) =>
      path.startsWith("deliveryMessages/")).every(([, value]) =>
      !JSON.stringify(value).includes("98000")));
  }));

test("someone who joins after the review makes it a new review", () =>
  switchedOn(async () => {
    const h = setup();
    const opening = (await h.list({openingCityId: open.marketId})).opening!;
    h.store.write("launchWaitlist/late", notice(8));
    await assert.rejects(h.manage({action: "approveOpening",
      cityId: open.marketId, people: opening.people,
      reviewHash: opening.reviewHash}), refused("aborted"));
  }));

test("a message approved at night waits for the morning", () =>
  switchedOn(async () => {
    const h = setup({now: NOW + 11 * 3_600_000});
    const opening = (await h.list({openingCityId: open.marketId})).opening!;
    await h.manage({action: "approveOpening", cityId: open.marketId,
      people: opening.people, reviewHash: opening.reviewHash});
    await h.worker.processDue();
    assert.equal(h.texts.length, 0);
    h.wait(10 * 3_600_000);
    await h.worker.processDue();
    assert.equal(h.texts.length, 2);
  }));

test("someone who has since turned our WhatsApp off isn't messaged", () =>
  switchedOn(async () => {
    const h = setup();
    const opening = (await h.list({openingCityId: open.marketId})).opening!;
    await h.manage({action: "approveOpening", cityId: open.marketId,
      people: opening.people, reviewHash: opening.reviewHash});
    h.store.write("users/one", {phoneNumber: person(1)});
    h.store.write("users/one/contactPermissions/catch", {senderKind: "catch",
      senderId: "catch", granted: [], grants: {"whatsapp:marketing": {
        status: "optedOut", endpointE164: null, receiptId: null}}});
    await h.worker.processDue();
    assert.deepEqual(h.texts.map(({to}) => to), [person(2)]);
  }));

test("nothing can be approved before the switch, or for a closed city",
  async () => {
    const h = setup();
    // Our own rule keeps it off, whatever an environment's switch says.
    const approve = async (cityId: string) => {
      const {opening} = await h.list({openingCityId: cityId});
      await assert.rejects(h.manage({action: "approveOpening", cityId,
        people: opening!.people, reviewHash: opening!.reviewHash}),
      refused("failed-precondition"));
      return opening!.blockedBy;
    };
    const environmentOff = setup({on: false});
    assert.equal((await environmentOff.list({openingCityId: open.marketId}))
      .opening?.blockedBy, "switchedOff");
    assert.equal(await approve(closed.marketId), "cityNotOpen");
    assert.equal(h.audits().length, 0);
  });
