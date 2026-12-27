import assert from "node:assert/strict";
import test from "node:test";
import {
  whatsappMessageRateVersions,
  type WhatsappMessageRateVersion,
} from "../../../platform/generated/whatsappMessageRates";
import {FakeFirestore} from "../../../platform/testing/programFirestore";
import {
  applyMessageChargeReports,
  chargeWaitMillis,
  messageChargeId,
  noteMessageCharge,
  priceMessage,
  waitingMessageCharges,
  type Charge,
  type ChargeReport,
} from "./messageCharges";
import {chargesMinor} from "./messageChargeTotals";

const at = Date.parse("2026-12-27T12:00:00+05:30");
const price = (country: string | null, category: string, billable = true,
  when = at, versions?: readonly WhatsappMessageRateVersion[]) =>
  priceMessage({pricing: {billable, category}, country,
    deliveredAtMillis: when, versions});

const rateVersion = "2026-10-01";

test("a message costs what WhatsApp charges for it, and nothing more", () => {
  assert.deepEqual(price("IN", "utility"),
    {kind: "priced", amountMicros: 115_000, rateVersion});
  assert.deepEqual(price("IN", "marketing"),
    {kind: "priced", amountMicros: 863_100, rateVersion});
  assert.deepEqual(price("CA", "utility"),
    {kind: "priced", amountMicros: 249_100, rateVersion});
  assert.deepEqual(price("AU", "marketing"),
    {kind: "priced", amountMicros: 6_171_400, rateVersion});
});

test("what WhatsApp gives free is free, and nothing is priced on a guess",
  () => {
    assert.deepEqual(price("IN", "utility", false), {kind: "free"});
    assert.deepEqual(price("ZZ", "utility"),
      {kind: "unpriced", reason: "market"});
    assert.deepEqual(price(null, "utility"),
      {kind: "unpriced", reason: "market"});
    assert.deepEqual(price("IN", "authentication"),
      {kind: "unpriced", reason: "category"});
    assert.deepEqual(price("IN", "utility", true,
      Date.parse("2026-09-30T12:00:00+05:30")),
    {kind: "unpriced", reason: "date"});
  });

test("a new price list starts at midnight in India", () => {
  const next: WhatsappMessageRateVersion = {version: "2027-01-01",
    effectiveFrom: "2027-01-01",
    markets: {IN: {marketing: 1, utility: 2, service: 3}}};
  const versions = [...whatsappMessageRateVersions, next];
  assert.deepEqual(price("IN", "utility", true,
    Date.parse("2026-12-31T23:59:59+05:30"), versions),
  {kind: "priced", amountMicros: 115_000, rateVersion});
  assert.deepEqual(price("IN", "utility", true,
    Date.parse("2027-01-01T00:00:00+05:30"), versions),
  {kind: "priced", amountMicros: 2, rateVersion: "2027-01-01"});
});

test("totals round down once", () => {
  assert.equal(chargesMinor(100 * 115_000), 1_150);
  assert.equal(chargesMinor(115_000), 11);
  assert.equal(chargesMinor(0), 0);
});

const chargeId = messageChargeId("200", "wamid.one");
const accepted = {chargeId, organizerId: "org", eventId: "ev1",
  messageType: "paymentRequest", deliveryMessageId: "delivery-1",
  acceptedAtMillis: at};
const utility = {billable: true, category: "utility", type: "regular"};
const sent: ChargeReport = {deliveredAtMillis: null, country: "IN",
  pricing: utility};
const delivered: ChargeReport = {deliveredAtMillis: at + 1_000,
  country: "IN", pricing: utility};
const read: ChargeReport = {deliveredAtMillis: at + 60_000, country: "IN",
  pricing: null};

function store() {
  const fake = new FakeFirestore({});
  return {fake, db: fake as unknown as FirebaseFirestore.Firestore,
    charge: () => fake.getDoc(`organizerMessageCharges/${chargeId}`) as
      unknown as Charge};
}

test("a delivered message is charged once, however reports arrive",
  async () => {
    for (const order of [[sent, delivered, read], [read, delivered, sent],
      [delivered, delivered, read], [read, sent, delivered]]) {
      const {db, charge} = store();
      assert.equal(await noteMessageCharge(db, accepted, at), "noted");
      let now = at + 100_000;
      for (const report of order) {
        await applyMessageChargeReports(db, chargeId, [report], now++);
      }
      assert.equal(await noteMessageCharge(db, accepted, now), "exists");
      const saved = charge();
      assert.deepEqual([saved.outcome, saved.amountMicros, saved.category,
        saved.country], ["priced", 115_000, "utility", "IN"]);
      const settledAt = saved.chargedAtMillis;
      await applyMessageChargeReports(db, chargeId, order, now + 5_000);
      assert.equal(charge().chargedAtMillis, settledAt);
    }
  });

test("a message is not charged before it is delivered", async () => {
  const {db, charge} = store();
  await noteMessageCharge(db, accepted, at);
  const result = await applyMessageChargeReports(db, chargeId, [sent], at);
  assert.equal(result.outcome, "waiting");
  assert.deepEqual([charge().chargedAtMillis, charge().amountMicros],
    [null, 0]);
});

test("a delivery without WhatsApp's price waits for it", async () => {
  const {db, charge} = store();
  await noteMessageCharge(db, accepted, at);
  await applyMessageChargeReports(db, chargeId, [read], at);
  assert.equal(charge().outcome, "waiting");
  await applyMessageChargeReports(db, chargeId, [delivered], at + 1);
  assert.deepEqual([charge().outcome, charge().deliveredAtMillis],
    ["priced", at + 1_000]);
});

test("a free or unpriced message is counted and costs nothing", async () => {
  for (const [pricing, country, outcome, reason] of [
    [{...utility, billable: false}, "IN", "free", null],
    [utility, null, "unpriced", "market"],
    [{...utility, category: "authentication"}, "IN", "unpriced", "category"],
  ] as const) {
    const {db, charge} = store();
    await noteMessageCharge(db, accepted, at);
    await applyMessageChargeReports(db, chargeId,
      [{...delivered, pricing, country}], at + 1);
    const saved = charge();
    assert.deepEqual([saved.outcome, saved.unpricedReason, saved.amountMicros,
      saved.chargedAtMillis], [outcome, reason, 0, at + 1]);
  }
});

test("a report for a message no organizer pays for makes no charge",
  async () => {
    const {db, charge} = store();
    assert.equal((await applyMessageChargeReports(db, chargeId, [delivered],
      at)).outcome, "unmatched");
    assert.equal(charge(), undefined);
  });

test("the daily repair looks at waiting charges of the last 30 days",
  async () => {
    const {db} = store();
    const old = messageChargeId("200", "wamid.old");
    const done = messageChargeId("200", "wamid.done");
    await noteMessageCharge(db, accepted, at);
    await noteMessageCharge(db, {...accepted, chargeId: old,
      acceptedAtMillis: at - chargeWaitMillis}, at);
    await noteMessageCharge(db, {...accepted, chargeId: done}, at);
    await applyMessageChargeReports(db, done, [delivered], at);
    assert.deepEqual((await waitingMessageCharges(db, at, 10))
      .map((item) => item.chargeId), [chargeId]);
  });
