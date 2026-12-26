import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import {createRequire} from "node:module";
import {fileURLToPath} from "node:url";
import {brandHosts, sitePixelId} from "./metaTrafficCheck.mjs";
/**
 * The built container's consent → Meta Pixel chain, in a real browser (#2980).
 *
 * The tags load only on the brand's production host, so the browser asks for
 * the brand's own origin and every request to it is answered by the container.
 * On each page this asserts:
 * - before any choice, nothing loads fbevents.js and nothing sends to Meta;
 * - after "Allow analytics and marketing" on the banner, the page loads
 *   fbevents.js and sends a PageView for the site's pixel.
 *
 * fbevents.js itself is a small stand-in here. It replays the page's queued
 * fbq calls and turns init + trackSingle into the request the real script
 * sends to facebook.com/tr, which the check records and aborts. So the check
 * covers everything the site does, with no Meta network in the release path,
 * no test event in the dataset and no dependency on Meta's settings. Whether
 * Meta lets the pixel run on the domain is metaTrafficCheck.mjs's job, in
 * production observability.
 *
 * The preview build job runs main's copy of this script without npm ci. It
 * loads Playwright from TAG_CHECK_MODULES (a directory with node_modules) and
 * reads the brand, the pixel and the banner label from the release source.
 */
export const fbeventsUrl = "https://connect.facebook.net/en_US/fbevents.js";

/** Stands in for fbevents.js: replays the stub's queue and sends tr requests as the real script would. */
export const fbeventsStandIn = `(function () {
  var stub = window.fbq; if (!stub) return;
  var pixels = {}, granted = false;
  function send(pixel, name, options) {
    var image = new Image();
    image.src = "https://www.facebook.com/tr/?id=" + encodeURIComponent(pixel) + "&ev=" + encodeURIComponent(name) +
      "&eid=" + encodeURIComponent((options && options.eventID) || "") + "&dl=" + encodeURIComponent(location.href);
  }
  function call(command) {
    var args = Array.prototype.slice.call(arguments);
    if (command === "consent") granted = args[1] === "grant";
    else if (command === "init") pixels[args[1]] = true;
    else if (command === "trackSingle" && granted && pixels[args[1]]) send(args[1], args[2], args[4]);
    else if (command === "track" && granted) for (var pixel in pixels) send(pixel, args[1], args[3]);
  }
  stub.callMethod = call;
  var queue = stub.queue || []; stub.queue = [];
  for (var index = 0; index < queue.length; index++) call.apply(null, queue[index]);
})();`;

/** The banner's marketing button label, from the release's consent copy. */
export function allowMarketingLabel(source) {
  const label = source.match(/^\s*allowMarketing:\s*"([^"]+)",?\s*$/mu)?.[1];
  assert.ok(label, "website/src/content/marketingConsent.ts names allowMarketing");
  return label;
}

export function releaseFacts(sourceRoot) {
  const read = file => fs.readFileSync(path.join(sourceRoot, file), "utf8");
  return {
    host: brandHosts(JSON.parse(read("packages/brand/brand.json")))[0],
    pixel: sitePixelId(read("website/src/shared/analytics/adTags.ts")),
    label: allowMarketingLabel(read("website/src/content/marketingConsent.ts")),
  };
}

/** What one page sent to Meta: the fbevents.js loads and the tr hits, split at the consent click. */
export function verdict({path: page, pixel, before, after}) {
  const failures = [];
  if (before.scripts || before.hits.length) failures.push(`${page}: Meta loaded or sent before any consent choice`);
  if (!after.scripts) failures.push(`${page}: fbevents.js did not load after marketing consent`);
  const views = after.hits.map(hit => new URL(hit).searchParams).filter(query => query.get("ev") === "PageView");
  if (!views.some(query => query.get("id") === pixel && query.get("eid"))) {
    failures.push(`${page}: no PageView with an event id reached facebook.com/tr for pixel ${pixel} after marketing consent`);
  }
  return failures;
}

export async function checkContainerTags({baseUrl, sourceRoot, paths = ["/", "/host/"], chromium}) {
  const {host, pixel, label} = releaseFacts(sourceRoot);
  const origin = `https://${host}`;
  const browser = await chromium.launch();
  const results = [], failures = [];
  try {
    for (const page of paths) {
      const context = await browser.newContext();
      const scripts = [], hits = [];
      await context.route(`${origin}/**`, async route => {
        const url = new URL(route.request().url());
        const response = await fetch(`${baseUrl}${url.pathname}${url.search}`,
          {headers: route.request().headers(), redirect: "manual"});
        const headers = Object.fromEntries(response.headers);
        if (headers.location) headers.location = headers.location.replace(baseUrl, origin);
        await route.fulfill({status: response.status, headers, body: Buffer.from(await response.arrayBuffer())});
      });
      await context.route(/^https:\/\/connect\.facebook\.net\//u, route => {
        if (route.request().url() !== fbeventsUrl) return route.abort();
        scripts.push(route.request().url());
        return route.fulfill({status: 200, contentType: "text/javascript", body: fbeventsStandIn});
      });
      await context.route(/^https:\/\/(?:www\.)?facebook\.com\/tr/u, route => {hits.push(route.request().url()); return route.abort();});
      // Nothing else leaves the runner: Google, Clarity and every other outside host are refused.
      await context.route(url => url.hostname !== host && url.hostname !== "connect.facebook.net" &&
        !/(?:^|\.)facebook\.com$/u.test(url.hostname), route => route.abort());
      const tab = await context.newPage();
      await tab.goto(`${origin}${page}`, {waitUntil: "load", timeout: 30_000});
      await tab.waitForTimeout(1_500);
      const before = {scripts: scripts.length, hits: [...hits]};
      await tab.getByRole("button", {name: label}).click({timeout: 15_000});
      await tab.waitForFunction(() => document.readyState === "complete");
      await tab.waitForTimeout(2_000);
      const after = {scripts: scripts.length - before.scripts, hits: hits.slice(before.hits.length)};
      failures.push(...verdict({path: page, pixel, before, after}));
      results.push({path: page, before, after});
      await context.close();
    }
  } finally {await browser.close();}
  if (failures.length) assert.fail(failures.join("\n"));
  return {host, pixel, results};
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const [baseUrl, sourceRoot = fileURLToPath(new URL("../../../", import.meta.url))] = process.argv.slice(2);
  assert.match(baseUrl ?? "", /^http:\/\/127\.0\.0\.1:\d+$/u, "Usage: containerTagCheck.mjs http://127.0.0.1:<port> [source]");
  const modules = process.env.TAG_CHECK_MODULES ?? fileURLToPath(new URL("../../", import.meta.url));
  const {chromium} = createRequire(path.join(modules, "package.json"))("playwright");
  console.log(JSON.stringify(await checkContainerTags({baseUrl, sourceRoot, chromium}), null, 2));
}
