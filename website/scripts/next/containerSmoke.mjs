import assert from "node:assert/strict";
import {explorePageCopy} from "../../src/content/explorePage.ts";
import {homePageCopy} from "../../src/content/homePage.ts";
import {hostLandingCopy, hostNightFormats} from "../../src/content/hostLanding.ts";
import {inMarket as activeMarket} from "../../src/content/markets/in.ts";
import {eventInviteStorageKey} from "../../src/shared/eventInviteCapture.ts";
const base = process.argv[2];
assert.match(base ?? "", /^http:\/\/127\.0\.0\.1:\d+$/u);
async function get(path) {
  return fetch(`${base}${path}`, {redirect: "manual", signal: AbortSignal.timeout(15_000)});
}
/** An invitation must leave the address before `pageCode`, the first thing that can start any page code. */
function assertInviteCapturedBefore(html, pageCode) {
  const at = html.indexOf(eventInviteStorageKey);
  assert.ok(at > 0 && at < html.indexOf(pageCode), `The invitation capture must come before ${pageCode}`);
}
let response;
for (let attempt = 0; attempt < 30; attempt++) {
  try { response = await get("/host/"); break; }
  catch (error) { if (attempt === 29) throw error; await new Promise(resolve => setTimeout(resolve, 1000)); }
}
assert.equal(response.status, 200, "Production-eligible container must render the authored Host page");
const hostHtml = await response.text();
assert.ok(hostHtml.includes(hostLandingCopy.hero.title), "Container must serve the redesigned Host page");
// The night scene opens on the first format's evening; its authored moments
// must survive packaging (the redesign replaced the night's chapters with them).
assert.ok(hostHtml.includes(hostLandingCopy.night.title), "The night scene must survive packaging");
assert.ok(hostHtml.includes(hostNightFormats[0].moments[0].title), "The night's moments must survive packaging");
assertInviteCapturedBefore(hostHtml, "__next_f");
assert.equal((await get("/not-a-real-preview-route/")).status, 404);
// Without credentials nothing public can be read. Home, Explore and the city
// pages keep their own unavailable message, but answer an uncached 503 at once,
// so neither the CDN nor a monitor takes them for a healthy page.
const city = activeMarket.cities.find(candidate => candidate.status === "live") ?? activeMarket.cities[0];
for (const [path, marker] of [["/", homePageCopy.week.unavailable], ["/explore/", explorePageCopy.unavailable],
  [`/${city.slug}/`, explorePageCopy.unavailable]]) {
  const started = performance.now();
  const unavailable = await get(path);
  const html = await unavailable.text();
  const seconds = (performance.now() - started) / 1000;
  assert.equal(unavailable.status, 503, `${path} must fail closed on public database reads`);
  assert.match(unavailable.headers.get("cache-control") ?? "", /no-store/u, `${path} must not be cached`);
  assert.equal(unavailable.headers.get("retry-after"), "30", `${path} retry hint`);
  assert.ok(html.includes("<h1") && html.includes(marker), `${path} must keep its unavailable message`);
  assert.ok(seconds < 5, `${path} took ${seconds.toFixed(1)}s to say it is unavailable`);
}
// Organiser and event pages fail closed before rendering anything.
for (const path of ["/organizers/preview-smoke-organizer/", "/events/preview-smoke-event/"]) {
  const unavailable = await get(path);
  assert.equal(unavailable.status, 503, `${path} must fail closed on public database reads`);
  assert.match(unavailable.headers.get("cache-control") ?? "", /no-store/u, `${path} must not be cached`);
}
const privatePage = await get("/f/preview-secret-token/");
assert.equal(privatePage.status, 200);
assert.match(privatePage.headers.get("x-robots-tag"), /noindex/u);
const privateHtml = await privatePage.text();
assert.doesNotMatch(privateHtml, /preview-secret-token/u);
assertInviteCapturedBefore(privateHtml, 'type="module"');
const association = await get("/.well-known/apple-app-site-association");
assert.equal(association.status, 200);
assert.ok((await association.json()).applinks);
console.log("Container source, production eligibility, failure, private-shell and app-link checks passed.");
