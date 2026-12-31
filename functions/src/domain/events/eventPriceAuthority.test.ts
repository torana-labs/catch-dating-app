import assert from "node:assert/strict";
import test from "node:test";
import type {OrganizerDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {assertCanSetEventPrice, type EventPrice} from "./eventPriceAuthority";

const organizer = {ownerUserId: "owner", hostUserId: "owner",
  hostUserIds: ["owner", "events", "money"],
  hostPermissions: {events: ["events"], money: ["events", "money"]},
} as unknown as OrganizerDocument;
const price = (basePriceInPaise: number, extra: Partial<EventPrice> = {}) =>
  ({basePriceInPaise, ...extra});
const allowed = (actorUid: string, next: EventPrice,
  current: EventPrice | null, usualPriceMinor?: number) => {
  try {
    assertCanSetEventPrice({organizer, actorUid, next, current,
      usualPriceMinor});
    return true;
  } catch (error) {
    assert.equal((error as {code?: string}).code, "permission-denied");
    return false;
  }
};

test("only the owner and hosts given money choose a price", () => {
  for (const [uid, can] of [["owner", true], ["money", true],
    ["events", false]] as const) {
    assert.equal(allowed(uid, price(50000), null), can);
    assert.equal(allowed(uid, price(50000), price(40000)), can);
    assert.equal(allowed(uid, price(0), price(40000)), can);
  }
});

test("an events host makes free events and events at the usual price", () => {
  assert.equal(allowed("events", price(0), null), true);
  assert.equal(allowed("events", price(30000), null, 30000), true);
  assert.equal(allowed("events", price(30000), price(0), 30000), true);
  assert.equal(allowed("events", price(29999), null, 30000), false);
});

test("leaving the price alone is not changing it, but its rules are", () => {
  const current = price(40000, {cohortAdjustmentsInPaise: {women: 0}});
  assert.equal(allowed("events", price(40000), current), true);
  assert.equal(allowed("events", price(40000,
    {cohortAdjustmentsInPaise: {women: -40000}}), current), false);
  assert.equal(allowed("events", price(40000,
    {demandPricingRules: [{above: 10}]}), current), false);
  const fillPricing = {stepInPaise: 5000, maxIncreaseInPaise: 20000,
    placesPerStep: 10};
  assert.equal(allowed("events", price(40000, {fillPricing}), current),
    false);
  assert.equal(allowed("events", price(40000, {fillPricing}),
    price(40000, {fillPricing: {...fillPricing}})), true);
});
