import assert from "node:assert/strict";
import fs from "node:fs";
import http from "node:http";
import {initializeApp} from "firebase-admin/app";
import {getFirestore, Timestamp} from "firebase-admin/firestore";
import {chromium} from "playwright";
import {organizerFixture} from "./organizerFixture.mjs";
import {rebuildPublicPages} from "./publicPagesEmulator.mjs";
import {sharedCachePage} from "./deployedSmoke.mjs";
import {PUBLIC_PAGE_CACHE_CONTROL} from "../../src/app/next/publicPageCache.ts";
import {checkPrivatePages} from "./privatePagesCheck.mjs";
import {explorePageCopy} from "../../src/content/explorePage.ts";
import {marketingConsentPreferencesCopy} from "../../src/content/marketingConsent.ts";
import {organizerPageCopy} from "../../src/content/organizerPage.ts";
import {publicSiteCopy} from "../../src/content/site.ts";

// Writes are hard-bound to the task's isolated emulator; never a live project.
if (process.env.FIRESTORE_EMULATOR_HOST !== "127.0.0.1:8765") throw new Error("Isolated emulator required");
const origin = "http://127.0.0.1:3107";
const db = getFirestore(initializeApp({projectId: "demo-catch-nextjs"}, "next-runtime-acceptance"));
const organizer = organizerFixture();
organizer.publicPage.legacyPaths = ["/organizers/old-next-proof/"];
await db.doc("organizers/next-proof").set(organizer);
await db.doc("events/next-native-event").set({name: "Next proof event", organizerId: "next-proof", publicationState: "published", status: "active", eventFormat: {activityKind: "socialRun"},
  startTime: Timestamp.fromDate(new Date("2090-01-01T12:00:00Z")), endTime: Timestamp.fromDate(new Date("2090-01-01T14:00:00Z")),
  meetingLocation: {name: "Public park"}, currency: "INR", priceInPaise: 0, capacityLimit: 20, bookedCount: 2});
const external = JSON.parse(fs.readFileSync(new URL("../../../contracts/fixtures/valid/external_event_doc.json", import.meta.url), "utf8"));
external.canonicalHostId = external.canonicalHostId = "next-proof";
await db.doc(`externalEvents/${external.eventId}`).set(external);
// Nobody has claimed this organizer, and the home and browse pages leave such
// organizers out unless the owner's Discovery settings let them in.
const shown = {onCatch: true, notOnCatch: true};
await db.doc("discoverySettings/current").set({homeOrganizersMinimum: 1, homeClaimAction: false,
  surfaces: {homeOrganizers: shown, cityOrganizers: shown, plans: shown, totals: shown}});
const rebuild = () => rebuildPublicPages("demo-catch-nextjs", "next-proof");
rebuild();
const results = [];
function customHostRequest(path) {
  return new Promise((resolve, reject) => {
    http.get(origin + path, {headers: {Host: "forms.client.example"}}, response => {
      let body = ""; response.setEncoding("utf8"); response.on("data", chunk => {body += chunk;});
      response.on("end", () => resolve({status: response.statusCode, headers: response.headers, body}));
    }).on("error", reject);
  });
}
async function check(path, status, needle) {
  const response = await fetch(origin + path, {redirect: "manual"});
  const text = await response.text();
  assert.equal(response.status, status, path);
  if (needle) assert(text.includes(needle), `${path} missing ${needle}`);
  if (status === 200 && path !== "/robots.txt" && !path.startsWith("/.well-known/")) {
    if (sharedCachePage(new URL(path, origin).pathname)) assert.equal(response.headers.get("cache-control"), PUBLIC_PAGE_CACHE_CONTROL, path);
    else assert.match(response.headers.get("cache-control"), /no-store/, path);
  } else assert.doesNotMatch(response.headers.get("cache-control") ?? "", /s-maxage/, path);
  assert.equal(response.headers.get("x-catch-public-page"), null, `${path} leaked the cache mark`);
  results.push({path, status});
  return {response, text};
}
let browser;
try {
  for (const path of ["/", "/explore/", "/host/", "/privacy/", "/terms/", "/help/", "/delete-account/", "/refunds/", "/contact/"]) await check(path, 200, "<h1");
  for (const path of ["/?city=indore", "/indore/"]) await check(path, 200, "Next proof organizer");
  await check("/claim/", 200, "Next proof organizer");
  const listing = await check("/organizers/next-proof/", 200, "Next proof organizer");
  assert(listing.text.includes('application/ld+json'));
  const event = await check("/events/next-native-event/", 200, "Next proof event");
  // Organiser and event pages link a card drawn from their own record; others keep the brand card.
  const ogImage = text => new URL(/<meta property="og:image" content="([^"]+)"/.exec(text)[1].replaceAll("&amp;", "&"));
  for (const [path, text] of [["/organizers/next-proof/", listing.text], ["/events/next-native-event/", event.text]]) {
    const image = ogImage(text);
    assert.equal(image.pathname, `/og${path}card.png`);
    const card = await fetch(origin + image.pathname + image.search);
    assert.equal(card.status, 200, image.pathname);
    assert.equal(card.headers.get("content-type"), "image/png");
    assert.match(card.headers.get("cache-control"), /s-maxage=3600/);
    const png = Buffer.from(await card.arrayBuffer());
    assert.deepEqual([png.readUInt32BE(16), png.readUInt32BE(20)], [1200, 630]);
    results.push({path: image.pathname, status: card.status});
  }
  const unpublishedCard = await fetch(origin + "/og/events/not-published/card.png", {redirect: "manual"});
  assert.equal(unpublishedCard.status, 302);
  assert.match(unpublishedCard.headers.get("location"), /^\/assets\/og\/default\.png\?v=/);
  // Event maps call the Static API only for a published event's meeting point.
  assert.equal((await fetch(origin + "/maps/events/not-published/map.png")).status, 404);
  await check(`/events/${external.eventId}/`, 200, "Nightfall: Run + Rave");
  await check("/missing-route-proof/", 404);
  const missingRsc = await fetch(origin + "/missing-route-proof/?_rsc", {headers: {RSC: "1"}});
  assert.equal(missingRsc.status, 404);
  await check("/privacy/unknown-child/", 404);
  await check("/events/not-published/", 404);
  const alias = await check("/organizers/old-next-proof/?utm_source=proof", 301);
  assert.equal(alias.response.headers.get("location"), "/organizers/next-proof/?utm_source=proof");
  // Links the apps shared carry record ids; they lead to the page's own address.
  const sharedEvent = await check("/organizers/next-proof/events/next-native-event/?invite=proof&il=link", 301);
  assert.equal(sharedEvent.response.headers.get("location"), "/events/next-native-event/?invite=proof&il=link");
  const retired = await check("/host/platform/?utm_source=proof", 301);
  assert.equal(retired.response.headers.get("location"), "/host/?utm_source=proof#features");
  // The host pilot application retired: Catch Host's free trial starts in the app.
  const application = await check("/host/apply/?utm_source=proof", 301);
  assert.equal(application.response.headers.get("location"), "/host/?utm_source=proof#start");
  results.push({privatePages: await checkPrivatePages(origin)});
  assert.equal((await fetch(origin + "/form-embed-resize.js")).status, 200, "/form-embed-resize.js");
  const association = await check("/.well-known/apple-app-site-association", 200);
  assert.match(association.response.headers.get("content-type"), /application\/json/);
  const custom = await customHostRequest("/organizers/next-proof/");
  const customBody = custom.body;
  assert(!customBody.includes("Next proof organizer") && !customBody.includes("next-proof"));
  assert.match(custom.headers["cache-control"], /no-store/);
  assert.equal((await customHostRequest("/api/public-catalog")).status, 404);
  assert.equal((await customHostRequest("/og/organizers/next-proof/card.png")).status, 404);
  assert.equal((await customHostRequest("/maps/events/next-native-event/map.png")).status, 404);
  browser = await chromium.launch({headless: true});
  const nojs = await browser.newContext({javaScriptEnabled: false, viewport: {width: 1440, height: 1000}});
  const nojsPage = await nojs.newPage();
  await nojsPage.goto(origin + "/organizers/next-proof/");
  assert.equal(await nojsPage.getByRole("heading", {level: 1}).innerText(), "Next proof organizer");
  assert(await nojsPage.getByRole("heading", {level: 1}).isVisible());
  await nojs.close();
  const context = await browser.newContext({viewport: {width: 1440, height: 1000}, permissions: ["clipboard-read", "clipboard-write"]});
  const page = await context.newPage(); const errors = [];
  page.on("pageerror", error => errors.push(error.message));
  await page.goto(origin + "/organizers/next-proof/");
  await page.getByRole("button", {name: marketingConsentPreferencesCopy.reject, exact: true}).click();
  await page.getByRole("button", {name: "Share", exact: true}).click();
  await page.getByRole("button", {name: organizerPageCopy.copyLink, exact: true}).click();
  await page.getByRole("button", {name: organizerPageCopy.copied, exact: true}).waitFor();
  assert.match(await page.evaluate(() => navigator.clipboard.readText()), /\/organizers\/next-proof\//);
  await page.screenshot({path: "/tmp/catch-nextjs-organizer-desktop.png"});
  await page.setViewportSize({width: 390, height: 844});
  await page.screenshot({path: "/tmp/catch-nextjs-organizer-mobile.png"});
  // Next's CSS minifier can drop the reset that gives phones two footer columns; Storybook's own build never shows that.
  const footerColumns = await page.locator("footer [data-columns] > * > *").evaluateAll(groups =>
    new Set(groups.map(group => Math.round(group.getBoundingClientRect().left))).size);
  assert.equal(footerColumns, 2, "The footer must keep two columns on a phone");
  // The directory redirects to Explore's organisers view, which searches the city's organisers (CAT-261).
  await page.goto(origin + "/organizers/?city=indore");
  assert.equal(new URL(page.url()).pathname, "/explore/");
  assert.equal(new URL(page.url()).searchParams.get("show"), "organisers");
  const field = page.getByPlaceholder(explorePageCopy.search.placeholder);
  await field.fill("no-matching-organizer-proof");
  await field.press("Enter");
  await page.locator('a[href^="/organizers/next-proof/"]').first().waitFor({state: "hidden"});
  assert(new URL(page.url()).searchParams.get("q")?.includes("no-matching"));
  await field.fill("Next proof");
  await field.press("Enter");
  await page.locator('a[href^="/organizers/next-proof/"]').first().waitFor({state: "visible"});
  await page.goto(origin + "/host/");
  const menu = page.getByRole("button", {name: "Menu", exact: true});
  for (let step = 0; step < 10 && !await menu.evaluate(node => node === document.activeElement); step++) await page.keyboard.press("Tab");
  assert(await menu.evaluate(node => node === document.activeElement), "Menu must be reachable by keyboard");
  await page.keyboard.press("Enter");
  // The phone menu opens on its first link, moves with the arrows and gives focus back on Escape.
  const links = page.getByRole("menuitem");
  await links.first().waitFor();
  const focused = locator => locator.evaluate(node => node === document.activeElement);
  assert(await focused(links.first()), "The menu must open on its first link");
  await page.keyboard.press("ArrowDown");
  assert(await focused(links.nth(1)));
  await page.keyboard.press("ArrowUp");
  assert(await focused(links.first()));
  await page.keyboard.press("Escape");
  await links.first().waitFor({state: "hidden"});
  assert(await focused(menu));
  await page.keyboard.press("Enter");
  assert(await focused(page.getByRole("menuitem", {name: publicSiteCopy.whatsOn.label, exact: true})));
  await page.keyboard.press("Enter");
  await page.waitForURL("**/explore/");
  // A page still starting rewrites its own history entry, which can swallow a step back.
  await page.waitForLoadState("networkidle");
  await page.goBack();
  assert.equal(new URL(page.url()).pathname, "/host/");
  await page.setViewportSize({width: 1440, height: 1000});
  await page.locator('a[href="#start"]').first().click();
  await page.waitForURL("**/host/#start");
  await page.waitForFunction(() => {
    const bounds = document.getElementById("start").getBoundingClientRect();
    return bounds.top > -1 && bounds.top < innerHeight; // A section can start on a fraction of a pixel.
  });
  await page.goBack(); await page.waitForURL(url => url.pathname === "/host/" && url.hash === "");
  await page.goForward(); await page.waitForURL("**/host/#start");
  await page.goto(origin + "/organizers/next-proof/");
  await db.doc("organizers/next-proof").update({"publicPage.publishStatus": "removed"});
  rebuild();
  await check("/organizers/next-proof/", 404);
  await check("/events/next-native-event/", 404);
  const sitemap = await check("/sitemap.xml", 200);
  assert(!sitemap.text.includes("next-proof") && !sitemap.text.includes("next-native-event"));
  await page.evaluate(() => window.dispatchEvent(new Event("focus")));
  await page.getByRole("heading", {level: 1, name: "Next proof organizer", exact: true}).waitFor({state: "hidden"});
  await db.doc("organizers/next-proof").set({...organizer, publicPage: {...organizer.publicPage, indexStatus: "noindex", robots: "noindex, follow"}});
  rebuild();
  const noindex = await check("/organizers/next-proof/", 200);
  assert(noindex.text.includes('content="noindex, follow"'));
  assert(!(await check("/sitemap.xml", 200)).text.includes("next-proof"));
  assert.deepEqual(errors, []);
  console.log(JSON.stringify({passed: true, http: results, browser: ["no-JS content", "desktop/mobile", "share", "directory filter", "keyboard menu", "back/forward/hash navigation", "live withdrawal", "no hydration errors"]}, null, 2));
} finally {
  await browser?.close();
  await db.doc("organizers/next-proof").set(organizer);
  rebuild();
  await db.terminate();
}
