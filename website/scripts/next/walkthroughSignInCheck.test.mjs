import assert from "node:assert/strict";
import fs from "node:fs";
import test from "node:test";
import {fileURLToPath} from "node:url";
import {brandHosts} from "./metaTrafficCheck.mjs";
import {expiredCode, forwardSiteRequest, onDomain, releaseCopy, rightCode, siteRequestRefusal, standInAnswer, standInSlots, testNumber, verdict, wrongCode} from "./walkthroughSignInCheck.mjs";

const root = fileURLToPath(new URL("../../../", import.meta.url));
const read = (file) => fs.readFileSync(new URL(file, import.meta.url), "utf8");

test("reads the labels it presses from the release's own copy", () => {
  const copy = releaseCopy(root);
  assert.equal(copy.host, brandHosts()[0]);
  const account = read("../../src/content/account.ts");
  for (const key of ["title", "phone", "sendCode", "code", "verify"]) {
    assert.ok(account.includes(`${key}: "${copy.signIn[key]}"`), key);
  }
  const shared = read("../../../packages/web-data/src/phone.ts");
  for (const [key, word] of [["failed", "tooManyRequests"], ["incorrectCode", "invalidCode"], ["expired", "verificationExpired"], ["sendAgain", "resend"]]) {
    assert.ok(shared.includes(`${word}: "${copy.signIn[key]}"`), key);
  }
  const booking = read("../../src/content/walkthroughBooking.ts");
  for (const label of [copy.continue, copy.confirmAndBook, copy.doneNext]) assert.ok(booking.includes(`"${label}"`), label);
  const page = read("../../src/content/playbook/pages/host/walkthrough.json");
  for (const label of Object.values(copy.details)) assert.ok(page.includes(`"label": "${label}"`), label);
});

test("every label it looks for exists", () => {
  // Only a release runs the browser part, and a missing label there matches
  // every field on the page instead of failing by name.
  const copy = releaseCopy(root);
  const run = read("./walkthroughSignInCheck.mjs");
  const paths = new Set([...run.matchAll(/\bcopy\.([a-zA-Z]+(?:\.[a-zA-Z]+)?)/gu)].map(([, path]) => path));
  assert.ok(paths.size > 10, "found the labels the browser part reads");
  for (const path of paths) {
    const label = path.split(".").reduce((part, key) => part?.[key], copy);
    assert.ok(typeof label === "string" && label, `copy.${path}`);
  }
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

test("a write to the site's own origin never reaches the server under test, and fails the run without its body", async () => {
  const refused = [];
  const sent = [];
  const send = async (url, init) => {sent.push([url, init.method]); return new Response("ok", {status: 200});};
  const site = {baseUrl: "http://127.0.0.1:3131", origin: "https://site.example", refused, send};
  const post = await forwardSiteRequest({...site, method: "POST", url: "https://site.example/api/join-waitlist",
    headers: {"content-type": "application/json"}, body: JSON.stringify({phone: "+919800000001", secret: "never-logged"})});
  assert.equal(post, null);
  assert.deepEqual(sent, []);
  assert.deepEqual(refused, ["POST /api/join-waitlist"]);
  const failures = verdict({label: "chromium 390px", loads: 1, sameDocument: true, sends: Array(3).fill(testNumber.e164),
    bookings: [{slotStartAt: "t"}], chosen: "t", steps: {}, refused});
  assert.equal(failures.length, 1);
  assert.match(failures[0], /POST \/api\/join-waitlist/u);
  assert.doesNotMatch(failures.join(), /never-logged|9800000001/u);
});

test("only GET and HEAD of pages and assets are forwarded; every /api route and every other method is refused", async () => {
  for (const [method, pathname] of [["GET", "/api/form-domain"], ["GET", "/api/join-waitlist"], ["GET", "/api/public-catalog"],
    ["GET", "/api"], ["POST", "/host/walkthrough/"], ["PUT", "/"], ["DELETE", "/x"], ["PATCH", "/api/x"], ["OPTIONS", "/"]]) {
    assert.equal(siteRequestRefusal({method, pathname}), `${method} ${pathname}`, `${method} ${pathname}`);
  }
  for (const [method, pathname] of [["GET", "/host/walkthrough/"], ["HEAD", "/"], ["get", "/_next/static/chunks/a.js"]]) {
    assert.equal(siteRequestRefusal({method, pathname}), null, `${method} ${pathname}`);
  }
  const sent = [];
  const send = async (url, init) => {sent.push([url, init.method]); return new Response("page", {status: 200});};
  const page = await forwardSiteRequest({baseUrl: "http://127.0.0.1:3131", origin: "https://site.example", refused: [], send,
    method: "GET", url: "https://site.example/host/walkthrough/?a=1", headers: {}});
  assert.equal(page.status, 200);
  assert.deepEqual(sent, [["http://127.0.0.1:3131/host/walkthrough/?a=1", "GET"]]);
});


test("a stand-in answers only the real domain and its subdomains", () => {
  assert.equal(onDomain("asia-south1-demo.cloudfunctions.net", "cloudfunctions.net"), true);
  assert.equal(onDomain("cloudfunctions.net", "cloudfunctions.net"), true);
  assert.equal(onDomain("evilcloudfunctions.net", "cloudfunctions.net"), false);
  assert.equal(onDomain("cloudfunctions.net.example", "cloudfunctions.net"), false);
  const state = {sends: [], bookings: [], slots: {days: []}};
  assert.equal(standInAnswer(state, {hostname: "evilcloudfunctions.net", pathname: "/getWalkthroughSlots", body: ""}), null);
});

test("the preview build runs main's copy against the container in both engines, before anything is kept or deployed", () => {
  const preview = read("../../../.github/workflows/website-next-preview.yml");
  const smoke = preview.indexOf("containerSmoke.mjs");
  const check = preview.indexOf('node website/scripts/next/walkthroughSignInCheck.mjs http://127.0.0.1:3132 "$RELEASE_SOURCE"');
  assert.ok(smoke > 0 && check > smoke, "the booking check follows the container smoke");
  assert.ok(check < preview.indexOf("Preserve the tested image"), "the booking check runs before the image is kept");
  assert.match(preview, /playwright" install --with-deps chromium webkit/u, "both engines the check drives are installed");
  const step = preview.slice(preview.lastIndexOf("- name:", check), check);
  assert.match(step, /timeout-minutes: \d+/u, "a hung browser stops the step, not the whole job");
  assert.match(step, /TAG_CHECK_MODULES: \$\{\{ runner\.temp \}\}\/tag-check/u);
  assert.match(step, /CATCH_PUBLIC_FIRESTORE_PROJECT=catch-dating-app-64e51/u, "the production image answers 503 for any other project");
  assert.ok(!/WALKTHROUGH_CHECK_EVIDENCE/u.test(step), "no screenshots are kept from a release run");
});
