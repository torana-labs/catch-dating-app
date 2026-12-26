import assert from "node:assert/strict";
import fs from "node:fs";
import test from "node:test";
import {blockMessage, brandHosts, checkMetaTraffic, configUrl, prohibition, sitePixelId} from "./metaTrafficCheck.mjs";

const pixel = sitePixelId();
const [apex, www] = brandHosts();
const blocked = `x.set("${pixel}", "prohibitedPixels", {"lockWebpage":false,"blockReason":"traffic_permissions"});`;
const allowed = `fbq.registerPlugin("${pixel}", {});`;
const answer = bodyFor => async url => {
  const host = new URL(url).searchParams.get("domain");
  const body = bodyFor(host);
  return body === null ? new Response("", {status: 500}) : new Response(body, {status: 200});
};
const noSleep = async () => {};

test("reads the brand hosts and the one pixel the tag controller defines", () => {
  const record = JSON.parse(fs.readFileSync(new URL("../../../packages/brand/brand.json", import.meta.url), "utf8"));
  assert.deepEqual(brandHosts(), [record.web.domain, new URL(record.web.wwwOrigin).hostname]);
  assert.match(pixel, /^\d{6,20}$/u);
  assert.throws(() => sitePixelId("const catchAdDestinations = Object.freeze({\n});\n"), /exactly one metaPixel/u);
  assert.equal(configUrl(pixel, apex), `https://connect.facebook.net/signals/config/${pixel}?v=2.9.451&r=stable&domain=${apex}`);
});

test("finds Meta's block for this pixel and no other", () => {
  assert.deepEqual(prohibition(blocked, pixel), {lockWebpage: false, blockReason: "traffic_permissions"});
  assert.equal(prohibition(allowed, pixel), null);
  assert.equal(prohibition(blocked.replace(pixel, "123456789"), pixel), null);
  // The handler code in every configuration names the field but blocks nothing.
  assert.equal(prohibition('switch(i.blockReason){case"traffic_permissions":}', pixel), null);
});

test("passes while Meta lets the pixel run on every brand host", async () => {
  const result = await checkMetaTraffic({fetchImpl: answer(() => allowed), sleep: noSleep});
  assert.deepEqual(result.results.map(entry => [entry.host, entry.block]), [[apex, null], [www, null]]);
});

test("names the traffic-permission block and the setting that lifts it", async () => {
  await assert.rejects(checkMetaTraffic({fetchImpl: answer(host => host === www ? blocked : allowed), sleep: noSleep}),
    {message: `Meta traffic permissions block ${www}: add it in Events Manager → dataset → Settings → Traffic permissions (pixel ${pixel})`});
  assert.match(blockMessage(apex, pixel, {blockReason: "other"}), /prohibits pixel .* \(other\)/u);
});

test("fails when Meta's configuration does not load, after a retry", async () => {
  let calls = 0;
  await assert.rejects(checkMetaTraffic({hosts: [apex], fetchImpl: async () => {calls++; return new Response("", {status: 503});},
    sleep: noSleep}), new RegExp(`configuration for ${apex.replaceAll(".", "\\.")} did not load \\(HTTP 503\\)`, "u"));
  assert.equal(calls, 2);
});

test("observability runs the Meta alert after the live check, whatever that found, and promotion never runs it", () => {
  const read = name => fs.readFileSync(new URL(`../../../.github/workflows/${name}`, import.meta.url), "utf8");
  const observability = read("website-production-observability.yml");
  for (const file of ["website/scripts/next/metaTrafficCheck.mjs", "website/src/shared/analytics/adTags.ts", "packages/brand/brand.json"]) {
    assert.ok(observability.includes(`            ${file}\n`), `the sparse checkout includes ${file}`);
  }
  const step = observability.slice(observability.indexOf("Check Meta lets the pixel run"));
  assert.ok(observability.indexOf("run: node website/scripts/next/liveOriginCheck.mjs") <
    observability.indexOf("run: node website/scripts/next/metaTrafficAlert.mjs"), "the Meta step follows the live check");
  assert.match(step, /if: \$\{\{ !cancelled\(\) \}\}/u);
  assert.match(step, /run: node website\/scripts\/next\/metaTrafficAlert\.mjs$/mu);
  for (const name of ["website-next-promote.yml", "website-next-preview.yml"]) assert.ok(!/metaTraffic(?:Check|Alert)/u.test(read(name)));
});
