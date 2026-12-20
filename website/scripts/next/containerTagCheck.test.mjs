import assert from "node:assert/strict";
import fs from "node:fs";
import test from "node:test";
import vm from "node:vm";
import {fileURLToPath} from "node:url";
import {allowMarketingLabel, fbeventsStandIn, releaseFacts, verdict} from "./containerTagCheck.mjs";
import {brandHosts, sitePixelId} from "./metaTrafficCheck.mjs";

const root = fileURLToPath(new URL("../../../", import.meta.url));
const pixel = sitePixelId();
const tr = (query) => `https://www.facebook.com/tr/?${new URLSearchParams(query)}`;

test("reads the host, pixel and banner label from the release source", () => {
  const facts = releaseFacts(root);
  assert.equal(facts.host, brandHosts()[0]);
  assert.equal(facts.pixel, pixel);
  const copy = fs.readFileSync(new URL("../../src/content/marketingConsent.ts", import.meta.url), "utf8");
  assert.ok(copy.includes(`allowMarketing: "${facts.label}"`));
  assert.throws(() => allowMarketingLabel("allowAnalytics: \"x\""), /names allowMarketing/u);
});

test("a page passes only with nothing before consent and a PageView for the pixel after it", () => {
  const view = tr({id: pixel, ev: "PageView", eid: "catch_1"});
  const after = {scripts: 1, hits: [view]};
  assert.deepEqual(verdict({path: "/", pixel, before: {scripts: 0, hits: []}, after}), []);
  assert.match(verdict({path: "/", pixel, before: {scripts: 1, hits: []}, after}).join(), /before any consent/u);
  assert.match(verdict({path: "/", pixel, before: {scripts: 0, hits: [view]}, after}).join(), /before any consent/u);
  assert.match(verdict({path: "/", pixel, before: {scripts: 0, hits: []}, after: {scripts: 0, hits: [view]}}).join(),
    /fbevents\.js did not load/u);
  for (const hits of [[], [tr({id: "999", ev: "PageView", eid: "e"})], [tr({id: pixel, ev: "Lead", eid: "e"})],
    [tr({id: pixel, ev: "PageView"})]]) {
    assert.match(verdict({path: "/host/", pixel, before: {scripts: 0, hits: []}, after: {scripts: 1, hits}}).join(),
      /no PageView with an event id/u);
  }
});

test("the stand-in replays the queue and sends only for an initialised pixel under granted consent", () => {
  const sent = [];
  const run = (queue) => {
    sent.length = 0;
    const stub = function () {}; stub.queue = queue;
    vm.runInNewContext(fbeventsStandIn, {window: {fbq: stub}, location: {href: "https://site.test/"},
      Image: function () {return {set src(value) {sent.push(value);}};}, encodeURIComponent});
    return stub;
  };
  const stub = run([["set", "autoConfig", false, pixel], ["consent", "grant"], ["init", pixel],
    ["trackSingle", pixel, "PageView", {}, {eventID: "catch_1"}]]);
  assert.equal(sent.length, 1);
  assert.deepEqual(Object.fromEntries(new URL(sent[0]).searchParams), {id: pixel, ev: "PageView", eid: "catch_1",
    dl: "https://site.test/"});
  stub.callMethod("trackSingle", "999", "PageView", {}, {eventID: "x"});
  stub.callMethod("consent", "revoke");
  stub.callMethod("trackSingle", pixel, "PageView", {}, {eventID: "y"});
  assert.equal(sent.length, 1, "nothing for another pixel or after a revoke");
  run([["init", pixel], ["trackSingle", pixel, "PageView", {}, {eventID: "z"}]]);
  assert.equal(sent.length, 0, "nothing before consent is granted");
});

test("the preview build runs main's copy against the container, after the smoke, with a pinned browser", () => {
  const preview = fs.readFileSync(new URL("../../../.github/workflows/website-next-preview.yml", import.meta.url), "utf8");
  const smoke = preview.indexOf("containerSmoke.mjs");
  const check = preview.indexOf('node website/scripts/next/containerTagCheck.mjs http://127.0.0.1:3131 "$RELEASE_SOURCE"');
  assert.ok(smoke > 0 && check > smoke, "the tag check follows the container smoke");
  assert.ok(check < preview.indexOf("Preserve the tested image"), "the tag check runs before the image is kept");
  assert.match(preview, /packages\["node_modules\/playwright"\]\.version/u);
  assert.match(preview, /TAG_CHECK_MODULES: \$\{\{ runner\.temp \}\}\/tag-check/u);
});
