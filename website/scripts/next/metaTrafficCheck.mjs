import assert from "node:assert/strict";
import fs from "node:fs";
import {fileURLToPath} from "node:url";
/**
 * Whether Meta lets the site's pixel run on the brand's own domains (#2980).
 *
 * After marketing consent the site loads fbevents.js, which fetches the
 * pixel's configuration for the page's domain. When the dataset's traffic
 * permissions leave a domain out, Meta answers with a cut-down configuration
 * that marks the pixel prohibited, and fbevents.js drops every event for it in
 * the browser. The consent, the tag and the PageView call all look right, and
 * nothing reaches Events Manager. That happened when the site moved to the new
 * brand domain while the dataset still allowed only the old one.
 *
 * This makes the same configuration request fbevents.js makes, for each brand
 * host, and fails while Meta prohibits the pixel there. It sends no event and
 * runs no browser, so Cloudflare's runner challenge (#1272) never applies. It
 * runs in Website Production Observability, never in promotion: a Meta
 * setting must not block or roll back a release.
 *
 * That workflow runs it from a sparse checkout without npm ci, so it imports
 * only node: built-ins and reads the brand record and the pixel id from the
 * files themselves.
 */
const root = new URL("../../../", import.meta.url);
const read = path => fs.readFileSync(new URL(path, root), "utf8");

/** The brand's public hosts: the apex domain and its www host. */
export function brandHosts(record = JSON.parse(read("packages/brand/brand.json"))) {
  return [...new Set([record.web.domain, new URL(record.web.wwwOrigin).hostname])];
}

/** The site's own Meta pixel, read from its one definition in the tag controller. */
export function sitePixelId(source = read("website/src/shared/analytics/adTags.ts")) {
  const destinations = source.match(/^(?:export )?const catchAdDestinations\b[\s\S]*?^\}\);/mu)?.[0] ?? "";
  const ids = [...destinations.matchAll(/^\s*metaPixel:\s*"(\d{6,20})",?\s*$/gmu)].map(match => match[1]);
  assert.equal(ids.length, 1, "catchAdDestinations in website/src/shared/analytics/adTags.ts names exactly one metaPixel");
  return ids[0];
}

export const configUrl = (pixel, host) =>
  `https://connect.facebook.net/signals/config/${pixel}?v=2.9.451&r=stable&domain=${encodeURIComponent(host)}`;

/** The block Meta's configuration puts on this pixel, or null when it may run. */
export function prohibition(body, pixel) {
  const set = new RegExp(`\\bset\\(\\s*"${pixel}"\\s*,\\s*"prohibitedPixels"\\s*,\\s*(\\{[^}]*\\})\\s*\\)`, "u").exec(body);
  if (!set) return null;
  try {return JSON.parse(set[1]);} catch {return {blockReason: "unknown"};}
}

export function blockMessage(host, pixel, block) {
  return block.blockReason === "traffic_permissions" ?
    `Meta traffic permissions block ${host}: add it in Events Manager → dataset → Settings → Traffic permissions ` +
      `(pixel ${pixel})` :
    `Meta prohibits pixel ${pixel} on ${host} (${block.blockReason ?? "no reason given"}): see Events Manager → dataset`;
}

export async function checkMetaTraffic({hosts = brandHosts(), pixel = sitePixelId(), fetchImpl = fetch, attempts = 2,
  sleep = milliseconds => new Promise(resolve => setTimeout(resolve, milliseconds))} = {}) {
  const results = [], failures = [];
  for (const host of hosts) {
    let body = null, status = null, error = null;
    for (let attempt = 1; attempt <= attempts && body === null; attempt++) {
      try {
        const response = await fetchImpl(configUrl(pixel, host), {headers: {"user-agent": "catch-production-probe/1"},
          signal: AbortSignal.timeout(30_000)});
        status = response.status;
        if (response.ok) body = await response.text();
        else await response.body?.cancel();
      } catch (caught) {error = String(caught?.message ?? caught);}
      if (body === null && attempt < attempts) await sleep(5_000);
    }
    if (body === null) {
      failures.push(`Meta's pixel configuration for ${host} did not load (${error ?? `HTTP ${status}`})`);
      results.push({host, status, error});
      continue;
    }
    const block = prohibition(body, pixel);
    results.push({host, status, bytes: body.length, block});
    if (block) failures.push(blockMessage(host, pixel, block));
  }
  if (failures.length) assert.fail(failures.join("\n"));
  return {pixel, results};
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  console.log(JSON.stringify(await checkMetaTraffic(), null, 2));
}
