import assert from "node:assert/strict";
import {brand} from "../../src/content/brand.ts";
import fs from "node:fs";
import path from "node:path";
import test from "node:test";
import {fileURLToPath} from "node:url";
import {awaitServedRelease, expectedRelease, exploreLeads, sharedCacheSeconds, sharedCachePage, verifyDeployedWebsite} from "./deployedSmoke.mjs";
import {homePageCopy} from "../../src/content/homePage.ts";
import {hostLandingCopy} from "../../src/content/hostLanding.ts";
import {explorePageCopy} from "../../src/content/explorePage.ts";
const sourceSha = "a".repeat(40), preview = "https://catch-dating-app-64e51--next-release-proof.web.app";
const organizerPage = {listings: [{path: "/organizers/mumbai/club/", catchEvents: [{id: "event"}]}]};
function responder(base, change = () => {}) {
  return async url => {
    assert.ok(url.startsWith(base + "/"));
    const path = url.slice(base.length), live = base === brand.web.origin;
    const headers = {"x-catch-release": sourceSha, "cache-control": "private, no-store", ...(!live || path.startsWith("/f/") ? {"x-robots-tag": "noindex"} : {})};
    let body = "<h1>Content</h1>", status = path.includes("not-a-real") ? 404 : 200;
    const titles = {"/": homePageCopy.hero.title, "/host/": hostLandingCopy.hero.title, "/explore/": explorePageCopy.lead, "/mumbai/": explorePageCopy.lead};
    if (titles[path]) body = `<h1>${titles[path]}</h1>`;
    if (path === "/organizers/?q=run") {status = 301; headers.location = `${base}/explore/?q=run&show=organizers`;}
    if (path === "/host/apply/") {status = 301; headers.location = `${base}/host/#start`;}
    if (path === "/api/public-catalog") body = JSON.stringify({listings: [], directory: [{path: "/organizers/mumbai/club/"}]});
    if (path === "/api/public-catalog?path=%2Forganizers%2Fmumbai%2Fclub%2F") body = JSON.stringify(organizerPage);
    if (path === "/robots.txt") body = live ? "User-agent: *\nAllow: /" : "User-agent: *\nDisallow: /";
    if (path === "/sitemap.xml") body = `<url><loc>${brand.web.origin}/</loc></url>`;
    if (path === "/.well-known/apple-app-site-association") body = JSON.stringify({applinks: {}});
    if (path.startsWith("/f/")) body = `<title>Organizer form | ${brand.name}</title><link rel="canonical" href="${brand.web.origin}/f/">`;
    const result = {body, status, headers}; change(path, result);
    return new Response(result.body, {status: result.status, headers: result.headers});
  };
}
test("deployed acceptance covers public, dynamic, private, missing and native-link routes", async () => {
  for (const base of [preview, preview.replace("next-release", "next-candidate"), brand.web.origin]) {
    const result = await verifyDeployedWebsite(base, sourceSha, {fetchImpl: responder(base)});
    for (const path of ["/organizers/mumbai/club/", "/events/event/", "/f/next-release-private-marker/", "/not-a-real-next-release-route/", "/.well-known/apple-app-site-association"]) {
      assert.ok(result.checks.some(check => check.path === path));
    }
  }
});
test("deployed acceptance still reads a release from before the organizer directory", async () => {
  const older = (path, result) => {if (path === "/api/public-catalog") result.body = JSON.stringify(organizerPage);};
  const result = await verifyDeployedWebsite(preview, sourceSha, {fetchImpl: responder(preview, older)});
  assert.ok(result.checks.some(check => check.path === "/events/event/"));
});
test("deployed acceptance accepts the one-minute catalog cache on either release and nothing broader", async () => {
  const cached = (path, result) => {if (result.status === 200 && sharedCachePage(path)) result.headers["cache-control"] = "public, s-maxage=60";};
  await verifyDeployedWebsite(preview, sourceSha, {fetchImpl: responder(preview, cached)});
  for (const change of [
    (path, result) => {if (path === "/host/") result.headers["cache-control"] = "public, s-maxage=60";},
    (path, result) => {if (path.startsWith("/f/")) result.headers["cache-control"] = "public, s-maxage=60";},
    (path, result) => {if (path === "/events/not-a-real-next-release-event/") result.headers["cache-control"] = "public, s-maxage=60";},
    (path, result) => {if (path === "/mumbai/") result.headers["cache-control"] = "public, s-maxage=3600";},
  ]) await assert.rejects(verifyDeployedWebsite(preview, sourceSha, {fetchImpl: responder(preview, (path, result) => {cached(path, result); change(path, result);})}));
  assert.deepEqual(["/", "/explore/", "/mumbai/", "/organizers/indore/club/", "/events/e/"].map(sharedCachePage), [true, true, true, true, true]);
  assert.deepEqual(["/host/", "/claim/", "/privacy/", "/f/x/", "/booking/x/", "/api/public-catalog", "/eventsx/"].map(sharedCachePage), [false, false, false, false, false, false, false]);
});
test("deployed acceptance rejects stale builds, bad status, indexing leaks and bearer echoes", async () => {
  for (const change of [
    (path, result) => {if (path === "/") result.headers["x-catch-release"] = "b".repeat(40);},
    (path, result) => {if (path === "/explore/") result.status = 503;},
    (path, result) => {if (path === "/") delete result.headers["x-robots-tag"];},
    (path, result) => {if (path.startsWith("/f/")) result.body = "next-release-private-marker";},
    (path, result) => {if (path === "/api/public-catalog") result.headers["cache-control"] = "public, max-age=600";},
    (path, result) => {if (path === "/organizers/?q=run") result.headers.location = "https://unrelated.example/explore/?q=run&show=organizers";},
  ]) await assert.rejects(verifyDeployedWebsite(preview, sourceSha, {fetchImpl: responder(preview, change)}));
  await assert.rejects(verifyDeployedWebsite("https://unrelated.example", sourceSha));
  await assert.rejects(verifyDeployedWebsite(brand.web.origin, sourceSha, {fetchImpl: responder(brand.web.origin, (path, result) => {result.headers["x-robots-tag"] = "noindex";})}));
});

test("a page that rendered its unavailable state never passes as healthy", async () => {
  for (const [route, message] of [["/", homePageCopy.week.unavailable], ["/explore/", explorePageCopy.unavailable], ["/mumbai/", explorePageCopy.unavailable]]) {
    const degraded = (path, result) => {if (path === route) result.body += `<p>${message}</p>`;};
    await assert.rejects(verifyDeployedWebsite(preview, sourceSha, {fetchImpl: responder(preview, degraded)}),
      new RegExp(`${route.replaceAll("/", "\\/")} rendered its unavailable state`, "u"));
    // Failing closed is a failed release, not a pass.
    const closed = (path, result) => {if (path === route) {result.status = 503; result.body += `<p>${message}</p>`;}};
    await assert.rejects(verifyDeployedWebsite(preview, sourceSha, {fetchImpl: responder(preview, closed)}), /HTTP status/u);
  }
});

test("only a positive shared lifetime counts as a shared cache", async () => {
  // Live robots.txt is Next's metadata route default; the 26 Oct promotion's live check tripped on it.
  const robots = (path, result) => {
    if (result.status === 200 && sharedCachePage(path)) result.headers["cache-control"] = "public, s-maxage=60";
    if (path === "/robots.txt") result.headers["cache-control"] = "public, max-age=0, must-revalidate";
  };
  await verifyDeployedWebsite(brand.web.origin, sourceSha, {fetchImpl: responder(brand.web.origin, robots)});
  assert.deepEqual(["public, max-age=0, must-revalidate", "private, no-store", "no-store", "private, no-cache, no-store, max-age=0, must-revalidate",
    "public", "max-age=600", "private, max-age=600, s-maxage=60"].map(sharedCacheSeconds), [0, 0, 0, 0, 0, 0, 0]);
  assert.deepEqual(["public, s-maxage=60", "s-maxage=60", "public, max-age=600", "Public, Max-Age=300, S-MaxAge=3600"].map(sharedCacheSeconds), [60, 60, 600, 3600]);
});
test("the preview proves private page metadata; promotion and live stay release-neutral", async () => {
  const candidate = preview.replace("next-release", "next-candidate");
  const bare = (path, result) => {if (path.startsWith("/f/")) result.body = `<title>${brand.name}</title>`;};
  await assert.rejects(verifyDeployedWebsite(candidate, sourceSha, {fetchImpl: responder(candidate, bare)}), /its own title/u);
  await assert.rejects(verifyDeployedWebsite(candidate, sourceSha, {fetchImpl: responder(candidate,
    (path, result) => {if (path.startsWith("/f/")) result.body = `<title>Organizer form | ${brand.name}</title>`;})}), /canonical/u);
  await verifyDeployedWebsite(preview, sourceSha, {fetchImpl: responder(preview, bare)});
  await verifyDeployedWebsite(brand.web.origin, sourceSha, {fetchImpl: responder(brand.web.origin, bare)});
});

test("promotion checks the preview's release, which main may have moved past", () => {
  const release = "a".repeat(40), head = "b".repeat(40);
  assert.equal(expectedRelease({GITHUB_SHA: head, RELEASE_SHA: release}), release);
  assert.equal(expectedRelease({GITHUB_SHA: release}), release, "a preview checks its own commit");
});

test("the routes and copy are this source's own, so an older release fails them", async () => {
  // Promotion run 41025078900 checked a pre-#972 release against main's Explore
  // copy. Promotion therefore runs the release's own copy of this script.
  const older = (path, result) => {if (path === "/explore/") result.body = "<h1>Find your next plan.</h1>";};
  await assert.rejects(verifyDeployedWebsite(preview, sourceSha, {fetchImpl: responder(preview, older)}), /\/explore\/ rendered content/u);
});

test("the smoke runs from a bare release worktree: no installed package at runtime", () => {
  // Promotion runs this file from a worktree of the released commit, which has
  // no node_modules. Every runtime import must stay inside the website source.
  const website = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
  const seen = new Set(), pending = [fileURLToPath(new URL("./deployedSmoke.mjs", import.meta.url))];
  while (pending.length) {
    const file = pending.pop();
    if (seen.has(file)) continue;
    seen.add(file);
    const source = fs.readFileSync(file, "utf8");
    for (const match of source.matchAll(/^\s*(?:import|export)\s+(type\s+)?(?:[^;"']*?\sfrom\s+)?["']([^"']+)["']/gmu)) {
      const [, typeOnly, specifier] = match;
      if (typeOnly || specifier.startsWith("node:")) continue;
      assert.ok(specifier.startsWith("."), `${path.relative(website, file)} imports the package ${specifier} at runtime`);
      const target = path.resolve(path.dirname(file), specifier);
      assert.ok(target.startsWith(website + path.sep), `${path.relative(website, file)} imports ${specifier} from outside website/`);
      assert.ok(fs.existsSync(target), `${specifier} resolves to a file`);
      pending.push(target);
    }
  }
  assert.ok(seen.size > 3, "the import walk found the smoke's own imports");
});

test("acceptance waits, within a bound, for the deployment to answer as the release", async () => {
  const candidate = "https://catch-dating-app-64e51--next-candidate-tnpxnhes.web.app", previous = "3".repeat(40);
  const answers = (...releases) => {
    const asked = [];
    return {asked, fetchImpl: async (url, init) => {
      asked.push(url); assert.equal(init.redirect, "manual");
      const release = releases[Math.min(asked.length - 1, releases.length - 1)];
      return release instanceof Error ? Promise.reject(release) : new Response("<h1>Home</h1>", {headers: {"x-catch-release": release, age: "12", "x-cache": "HIT"}});
    }};
  };
  const slept = [], sleep = async ms => {slept.push(ms);};
  // Run 41075702618: seconds after its channel release, / still answered as the previous release.
  const settling = answers(previous, new Error("reset"), sourceSha);
  assert.deepEqual(await awaitServedRelease(candidate, sourceSha, {fetchImpl: settling.fetchImpl, sleep, delayMs: 5}),
    {attempt: 3, status: 200, release: sourceSha, age: "12", cache: "HIT"});
  assert.deepEqual(settling.asked, Array(3).fill(`${candidate}/`), "the wait asks the real path the checks ask");
  assert.deepEqual(slept, [5, 5]);
  const stuck = answers(previous);
  await assert.rejects(awaitServedRelease(candidate, sourceSha, {fetchImpl: stuck.fetchImpl, sleep, attempts: 4}),
    new RegExp(`did not serve ${sourceSha} after 4 attempts; last answer .*${previous}`, "u"));
  assert.equal(stuck.asked.length, 4);
  await assert.rejects(awaitServedRelease(candidate, "main", {fetchImpl: stuck.fetchImpl, sleep}));
});

test("a launching-soon, quiet or empty Explore or city page is healthy; a page with none of the leads is not", async () => {
  const soon = `<h1>Catch is coming to Mumbai</h1><p>${explorePageCopy.soonLead.replace("{liveCity}", "Indore")}</p>`;
  // Preview run 41083582506: a healthy launching-soon /explore/ failed on the live lead alone.
  // Release run 43280021079: with no open city to point to, the lead is soonLeadAlone.
  const soonAlone = `<h1>Catch is coming to Mumbai</h1><p>${explorePageCopy.soonLeadAlone}</p>`;
  // A launching-soon city no host has joined yet.
  const soonNoHosts = `<h1>Catch is coming to Mumbai</h1><p>${explorePageCopy.soonLeadNoHosts.replace("{liveCity}", "Indore")}</p>`;
  // Release run 44257407492: a live city with a thin week leads with the quiet copy (#1969).
  const quiet = `<h1>Quiet week in Mumbai</h1><p>${explorePageCopy.quiet.lead}</p>`;
  const noPlans = `<h1>No plans in Mumbai yet</h1><p>${explorePageCopy.liveNoPlansBody}</p>`;
  for (const route of ["/explore/", "/mumbai/"]) {
    for (const body of [soon, soonAlone, soonNoHosts, quiet, noPlans]) {
      await verifyDeployedWebsite(preview, sourceSha, {fetchImpl: responder(preview, (path, result) => {if (path === route) result.body = body;})});
    }
    await assert.rejects(verifyDeployedWebsite(preview, sourceSha, {fetchImpl: responder(preview, (path, result) => {if (path === route) result.body = "<h1>Something else</h1>";})}),
      new RegExp(`${route.replaceAll("/", "\\/")} rendered content`, "u"));
    await assert.rejects(verifyDeployedWebsite(preview, sourceSha, {fetchImpl: responder(preview, (path, result) => {if (path === route) result.body = `<p>${explorePageCopy.lead}</p>`;})}),
      /rendered content/u);
  }
  assert.deepEqual(exploreLeads, [explorePageCopy.lead, "Hosts here are setting up their first plans. Here’s who’s joining, and what’s on in ",
    "No plans here yet. See what’s on in ", "Hosts here are setting up their first plans.", explorePageCopy.quiet.lead, explorePageCopy.liveNoPlansBody]);
  assert.ok(!exploreLeads.some(lead => lead.includes("{")), "a lead never carries a placeholder");
});
