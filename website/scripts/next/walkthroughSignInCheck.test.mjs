import assert from "node:assert/strict";
import fs from "node:fs";
import test from "node:test";
import {fileURLToPath} from "node:url";
import {brandHosts} from "./metaTrafficCheck.mjs";
import {expiredCode, releaseCopy, rightCode, standInAnswer, standInSlots, testNumber, verdict, wrongCode} from "./walkthroughSignInCheck.mjs";

const root = fileURLToPath(new URL("../../../", import.meta.url));
const read = (file) => fs.readFileSync(new URL(file, import.meta.url), "utf8");

test("reads the labels it presses from the release's own copy", () => {
  const copy = releaseCopy(root);
  assert.equal(copy.host, brandHosts()[0]);
  const account = read("../../src/content/account.ts");
  for (const key of ["title", "phone", "sendCode", "code", "verify", "failed", "incorrectCode", "expired"]) {
    assert.ok(account.includes(`${key}: "${copy.signIn[key]}"`), key);
  }
  const booking = read("../../src/content/walkthroughBooking.ts");
  for (const label of [copy.continue, copy.confirmAndBook, copy.doneNext]) assert.ok(booking.includes(`"${label}"`), label);
  const page = read("../../src/content/playbook/pages/host/walkthrough.json");
  for (const label of Object.values(copy.details)) assert.ok(page.includes(`"label": "${label}"`), label);
});

test("the stand-ins fail the first send, then sign in only with the right code", () => {
  const state = {slots: standInSlots(Date.parse("2026-12-22T00:00:00Z")), sends: [], bookings: []};
  const send = () => standInAnswer(state, {hostname: "identitytoolkit.googleapis.com", pathname: "/v1/accounts:sendVerificationCode",
    body: JSON.stringify({phoneNumber: testNumber.e164})});
  const confirm = (code) => standInAnswer(state, {hostname: "identitytoolkit.googleapis.com", pathname: "/v1/accounts:signInWithPhoneNumber",
    body: JSON.stringify({code})});
  assert.equal(send().json.error.message, "TOO_MANY_ATTEMPTS_TRY_LATER");
  assert.equal(send().status, 200);
  assert.equal(confirm(wrongCode).json.error.message, "INVALID_CODE");
  assert.equal(confirm(expiredCode).json.error.message, "SESSION_EXPIRED");
  assert.equal(confirm(rightCode).json.phoneNumber, testNumber.e164);
  assert.deepEqual(state.sends, [testNumber.e164, testNumber.e164]);
});

test("the stand-ins book only an open time and refuse every other outside host", () => {
  const state = {slots: standInSlots(Date.parse("2026-12-22T00:00:00Z")), sends: [], bookings: []};
  const call = (name, data) => standInAnswer(state, {hostname: "asia-south1-stand-in.cloudfunctions.net", pathname: `/${name}`,
    body: JSON.stringify({data})});
  assert.equal(call("getWalkthroughSlots", {}).json.result.days.length, 2);
  const open = state.slots.days[0].slots[0].startAt;
  assert.equal(call("bookWalkthrough", {slotStartAt: open}).json.result.slot.startAt, open);
  assert.equal(call("bookWalkthrough", {slotStartAt: "2020-01-01T00:00:00.000Z"}).status, 400);
  assert.equal(call("somethingElse", {}), null);
  for (const hostname of ["www.facebook.com", "www.clarity.ms", "firestore.googleapis.com", "www.googletagmanager.com"]) {
    assert.equal(standInAnswer(state, {hostname, pathname: "/", body: ""}), null, hostname);
  }
});

test("a run passes only with no reload, three sends, one booking for the chosen time and every step clear", () => {
  const chosen = "2026-12-24T04:30:00.000Z";
  const passing = {label: "x", loads: 1, sameDocument: true, sends: Array(3).fill(testNumber.e164),
    bookings: [{slotStartAt: chosen}], chosen, steps: {"a wrong code says so": null}};
  assert.deepEqual(verdict(passing), []);
  assert.match(verdict({...passing, loads: 2}).join(), /reloaded/u);
  assert.match(verdict({...passing, sameDocument: false}).join(), /reloaded/u);
  assert.match(verdict({...passing, sends: []}).join(), /three code sends/u);
  assert.match(verdict({...passing, bookings: []}).join(), /one booking/u);
  assert.match(verdict({...passing, bookings: [passing.bookings[0], passing.bookings[0]]}).join(), /one booking/u);
  assert.match(verdict({...passing, bookings: [{slotStartAt: "other"}]}).join(), /not the chosen/u);
  assert.match(verdict({...passing, steps: {"a wrong code says so": "never showed"}}).join(), /a wrong code says so: never showed/u);
});
