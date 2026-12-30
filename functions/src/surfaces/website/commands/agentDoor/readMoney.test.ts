import assert from "node:assert/strict";
import {test} from "node:test";
import Ajv from "ajv";
import {contractFile} from "../../../../platform/testing/contractFixtures";
import {FakeFirestore, type FakeData} from
  "../../../../platform/testing/fakeFirestore";
import type {AgentReadContext, Data} from "./readKit";
import {getMoneySummary} from "./readMoney";
import {personIds} from "./personIds";
import {AgentDoorRefusal} from "./refusal";
import {membershipCharge} from "../../../../domain/payments/money/membershipSalesFixture";
import {seededRecord} from "../../../../platform/testing/storedRecord";

// What a connected agent learns about an organizer's sales.

const validate = new Ajv({allErrors: true, strict: false,
  validateSchema: false}).compile(
  contractFile("agent_reads/get_money_summary_output.schema.json"));

interface Total {currency: string; salesCount: number;
  gross: Data; refunded: Data; fees: Data; net: Data}
interface Answer {
  period: Data | null;
  event: Data | null;
  totals: Total[];
  inAppBookings: Data | null;
  memberships: Data[] | null;
  byEvent: Array<{eventId: string | null; name: string | null;
    totals: Total[]}> | null;
  note: string;
}

const sale = (changes: FakeData = {}): FakeData => ({
  organizerId: "org-one", paymentId: "pp_secret", purpose: "publicEvent",
  month: "2026-12", capturedAtMillis: Date.UTC(2026, 11, 10),
  currency: "INR", amountMinor: 100_000, refundedMinor: 0,
  providerFeeMinor: 2_360, netMinor: 97_640, placeCount: 1, status: "paid",
  eventId: "event-one", itemName: "Harbor Lane Run",
  guestName: "Guest Secret", providerPaymentId: "pay_secret", version: 1,
  ...changes});

function agent(sales: FakeData[], memberUid = "owner-uid",
  now = "2026-12-21T10:00:00.000Z") {
  const db = new FakeFirestore({
    "organizers/org-one": {hostUserId: "owner-uid", ownerUserId: "owner-uid",
      hostUserIds: ["owner-uid", "member-uid"], hostProfiles: []},
    "events/event-one": {organizerId: "org-one", name: "Harbor Lane Run"},
    "events/event-two": {organizerId: "org-two"},
    ...Object.fromEntries(sales.map((data, i) =>
      [`hostSaleViews/sale-${i}`, data])),
  });
  const context: AgentReadContext = {db: db.asFirestore(),
    now: new Date(now), organizerId: "org-one", memberUid,
    scopes: new Set(["money:read"]),
    personIds: personIds("test-person-id-secret-of-32-chars", "org-one"),
    meter: {
      people: async () => assert.fail("Sales name no people"),
      exportFile: async () => assert.fail("Sales export no file")}};
  const read = async (input: Data = {}): Promise<Answer> => {
    const answer = await getMoneySummary(context, input);
    assert.ok(validate(answer), JSON.stringify(validate.errors));
    return answer as unknown as Answer;
  };
  return {db, read};
}

test("this month's sales by default, by currency and by event", async () => {
  const {read} = agent([sale(), sale({refundedMinor: 100_000}),
    sale({currency: "NPR"}), sale({month: "2026-11"}),
    sale({organizerId: "org-two"})]);
  const answer = await read();
  assert.deepEqual(answer.period, {fromMonth: "2026-12", toMonth: "2026-12"});
  const inr = (amountMinor: number) => ({amountMinor, currency: "INR"});
  assert.deepEqual(answer.totals[0], {currency: "INR", salesCount: 2,
    gross: inr(200_000), refunded: inr(100_000), fees: inr(4_720),
    net: inr(95_280)});
  assert.deepEqual(answer.totals.map((row) => row.currency), ["INR", "NPR"]);
  assert.deepEqual(answer.byEvent?.map((row) => [row.eventId, row.name]),
    [["event-one", "Harbor Lane Run"]]);
  assert.match(answer.note, /not bank payouts/u);
  assert.equal(answer.inAppBookings, null);
  assert.match(answer.note, /app aren't included/u);
  assert.doesNotMatch(JSON.stringify(answer), /secret/iu);
  // Half past midnight on 1 January in India.
  const newYear = await agent([], "owner-uid", "2026-12-31T19:00:00.000Z")
    .read();
  assert.deepEqual(newYear.period,
    {fromMonth: "2027-01", toMonth: "2027-01"});
  assert.deepEqual(newYear.totals, []);
});

test("memberships are a line of their own, never in the totals", async () => {
  const {db, read} = agent([sale()]);
  db.put("hostMembershipCharges/pay_Member1", seededRecord("hostMembershipCharges/pay_Member1", membershipCharge()));
  const answer = await read();
  assert.equal(answer.totals[0].salesCount, 1);
  assert.deepEqual(answer.memberships, [{currency: "INR", paymentsCount: 1,
    paid: {amountMinor: 49_900, currency: "INR"},
    received: {amountMinor: 49_900, currency: "INR"}}]);
  assert.match(answer.note, /Memberships are apart/u);
  assert.doesNotMatch(JSON.stringify(answer), /member-uid|pay_Member1/u);
  assert.equal((await read({eventId: "event-one"})).memberships, null);
});

test("one event's sales, with in-app bookings on their own line", async () => {
  const {db, read} = agent([sale(), sale({month: "2026-11"}),
    sale({eventId: "event-three"})]);
  db.put("guestPayments/pay_one", seededRecord("guestPayments/pay_one", {purpose: "booking", eventId: "event-one",
    amount: 5_000, currency: "INR", status: "completed", signUpFailed: false}));
  const answer = await read({eventId: "event-one"});
  assert.deepEqual([answer.period, answer.byEvent], [null, null]);
  assert.deepEqual(answer.event,
    {eventId: "event-one", name: "Harbor Lane Run"});
  assert.equal(answer.totals[0].salesCount, 2);
  assert.deepEqual(answer.inAppBookings, {unclearCount: 0, totals: [
    {currency: "INR", salesCount: 1,
      gross: {amountMinor: 5_000, currency: "INR"},
      refunded: {amountMinor: 0, currency: "INR"}}]});
});

test("a host sees sales only while the owner lets them, checked on every call", async () => {
  await assert.rejects(agent([sale()], "member-uid").read(), (error: Error) =>
    error instanceof AgentDoorRefusal &&
      error.message === "Ask the organizer's owner to let you see sales.");
  const {db, read} = agent([sale()], "member-uid");
  const setTo = (permissions: string[]) => db.put("organizers/org-one", seededRecord("organizers/org-one", {
    hostUserId: "owner-uid", ownerUserId: "owner-uid", hostProfiles: [],
    hostUserIds: ["owner-uid", "member-uid"],
    hostPermissions: {"member-uid": permissions}}));
  setTo(["sales"]);
  await read();
  setTo(["guests"]);
  await assert.rejects(read(), /let you see sales/u);
});

test("the event must be the organizer's, and the months must make sense",
  async () => {
    const {read} = agent([]);
    for (const [input, refusal] of [
      [{eventId: "event-two"}, /isn't one of this organizer's events/u],
      [{eventId: "event-one", fromMonth: "2026-12"}, /not both/u],
      [{fromMonth: "2026-12"}, /together/u],
      [{fromMonth: "2026-13", toMonth: "2026-13"}, /such as 2026-01/u],
      [{fromMonth: "2026-12", toMonth: "2026-11"}, /can't be after/u],
      [{fromMonth: "2025-12", toMonth: "2026-12"}, /at most 12 months/u],
      [{month: "2026-12"}, /Unknown input/u],
    ] as Array<[Data, RegExp]>) {
      await assert.rejects(read(input), refusal);
    }
    const year = await read({fromMonth: "2026-01", toMonth: "2026-12"});
    assert.deepEqual(year.byEvent, []);
  });

test("past 50 events the list stops and says so; the totals don't",
  async () => {
    const {read} = agent(Array.from({length: 51}, (_, i) =>
      sale({eventId: `event-${i}`})));
    const answer = await read();
    assert.equal(answer.byEvent?.length, 50);
    assert.equal(answer.totals[0].salesCount, 51);
    assert.match(answer.note, /lists the 50 with the most sales, of 51/u);
  });

test("past the cap it refuses in a plain sentence", async () => {
  const {read} = agent(Array.from({length: 5001}, () => sale()));
  await assert.rejects(read(), /That month has more than 5,000 sales/u);
});
