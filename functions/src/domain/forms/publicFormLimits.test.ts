import assert from "node:assert/strict";
import test from "node:test";
import type {CallableRequest} from "firebase-functions/v2/https";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {AudienceTestStore} from "../audience/organizerAudienceTestStore";
import {limitPublicFormCall} from "./publicFormLimits";

const refused = {code: "resource-exhausted"};

/** One minute at the door: every call below lands in the same window. */
function door(t: {mock: {method: typeof test.mock.method}}) {
  t.mock.method(Date, "now", () => 1_800_000_000_000);
  // Deals the calls out evenly, as chance does over many of them.
  let turn = 0;
  t.mock.method(Math, "random", () => (turn++ * 0.61803398875) % 1);
  const store = new AudienceTestStore({});
  const call = (from: {address?: string; uid?: string; form?: string}) =>
    limitPublicFormCall({
      db: store.asFirestore(),
      request: {data: {}, auth: from.uid ? {uid: from.uid} : undefined,
        rawRequest: {headers: {"x-forwarded-for": from.address ?? "192.0.2.1"}},
      } as unknown as CallableRequest<unknown>,
      publicFormId: from.form ?? "form-1",
      action: "beginOrganizerFormResponse",
      perAccount: {maxRequests: 20, windowMs: 60_000}, check: checkRateLimit,
    });
  const allowed = async (count: number, from: (index: number) =>
    Parameters<typeof call>[0]) => {
    let passed = 0;
    for (let index = 0; index < count; index++) {
      await call(from(index)).then(() => passed++, (error) =>
        assert.equal((error as {code?: string}).code, refused.code));
    }
    return passed;
  };
  return {store, call, allowed};
}

test("two hundred guests on one venue's Wi-Fi all start the form",
  async (t) => {
    const {allowed} = door(t);
    assert.equal(await allowed(200, () => ({})), 200);
  });

test("one address stops at about 300 a minute and leaves the form open",
  async (t) => {
    const {allowed} = door(t);
    const passed = await allowed(1500, () => ({}));
    assert.ok(passed > 250 && passed <= 300, `${passed} passed`);
    assert.equal(await allowed(200, () => ({address: "198.51.100.7"})), 200);
  });

test("an address made up by the caller doesn't get around the limit",
  async (t) => {
    const {allowed} = door(t);
    // The caller's own entry comes first, the address Google saw last.
    const passed = await allowed(1500, (index) =>
      ({address: `203.0.113.${index % 250}, 192.0.2.1`}));
    assert.ok(passed > 250 && passed <= 300, `${passed} passed`);
  });

test("one IPv6 network counts as one, however many addresses it uses",
  async (t) => {
    const {allowed} = door(t);
    const passed = await allowed(1500, (index) =>
      ({address: `2001:db8:0:7::${index.toString(16)}`}));
    assert.ok(passed > 250 && passed <= 300, `${passed} passed`);
  });

test("a burst that arrives all at once can't pass the limit", async (t) => {
  const {call} = door(t);
  const calls = await Promise.allSettled(
    Array.from({length: 1500}, () => call({})));
  const passed = calls.filter(({status}) => status === "fulfilled").length;
  assert.ok(passed <= 300, `${passed} passed`);
});

test("many addresses together stop at about 1,000 a minute per form",
  async (t) => {
    const {allowed} = door(t);
    const from = (index: number) => ({address: `2001:db8:0:${index.toString(16)}::1`});
    const passed = await allowed(1400, from);
    assert.ok(passed > 900 && passed <= 1000, `${passed} passed`);
    assert.equal(await allowed(50, (index) =>
      ({...from(index), form: "form-2"})), 50);
  });

test("a signed-in account keeps its own limit, whatever the crowd does",
  async (t) => {
    const {allowed, call, store} = door(t);
    await allowed(400, () => ({}));
    assert.equal(await allowed(25, () => ({uid: "guest-1"})), 20);
    await call({uid: "guest-2"});
    // No network address is kept, not even as part of a counter's name.
    assert.equal(JSON.stringify(store.docs).includes("192.0.2.1"), false);
  });
