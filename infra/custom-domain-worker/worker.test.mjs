import assert from "node:assert/strict";
import fs from "node:fs";
import test from "node:test";
import worker, {FORWARDED_HEADERS, HTML_HEADERS, handle, originSetting} from "./src/index.mjs";

const site = "https://main-site.test";
/** The same website on Firebase Hosting, where the Worker reads. */
const pages = "https://pages.test";
const env = {SITE_ORIGIN: site, PAGE_ORIGIN: pages};
const own = "https://www.example-events.test";
const page = () => new Response("<h1>Page</h1>", {headers: {"content-type": "text/html; charset=utf-8", "cache-control": "public, s-maxage=60"}});

/** Sends one request through the Worker, recording what it asks the website for. */
async function send(path, {answer = page, base = own, ...init} = {}) {
  const calls = [];
  const response = await handle(new Request(`${base}${path}`, init), env, async (url, options) => {
    calls.push({url, ...options});
    return answer();
  });
  return {calls, response};
}

test("the address's front page is the website's page for that hostname", async () => {
  const {calls, response} = await send("/?utm_source=poster");
  assert.deepEqual(calls.map(({method, redirect, url}) => ({method, redirect, url})),
    [{method: "GET", redirect: "manual", url: `${pages}/site/www.example-events.test`}]);
  assert.equal(response.status, 200);
  assert.equal(await response.text(), "<h1>Page</h1>");
  // The website's one-minute cache rule is passed on as it is.
  assert.equal(response.headers.get("cache-control"), "public, s-maxage=60");
});

test("no header can choose the page", async () => {
  const {calls} = await send("/", {headers: {"host": "www.other-events.test", "x-forwarded-host": "www.other-events.test",
    "x-original-host": "www.other-events.test", "forwarded": "host=www.other-events.test"}});
  assert.equal(calls[0].url, `${pages}/site/www.example-events.test`);
  assert.doesNotMatch(JSON.stringify([...calls[0].headers]), /other-events/u);
});

test("the page's own files come from the same path on the website", async () => {
  for (const path of ["/_next/static/chunks/main.js?dpl=1", "/assets/icons/icon-32.png", "/fonts/body.woff2", "/favicon.ico"]) {
    const {calls, response} = await send(path, {answer: () => new Response("file", {headers: {"content-type": "text/javascript"}})});
    assert.deepEqual(calls.map((call) => call.url), [`${pages}${path}`], path);
    assert.equal(response.status, 200, path);
    assert.equal(response.headers.get("x-frame-options"), null, path);
  }
});

test("every other path opens on the main site with its path and query, and asks the website nothing", async () => {
  for (const path of ["/events/lantern-1/?ref=bio", "/api/public-catalog?path=/", "/site/www.other-events.test", "/favicon.ico/x",
    "/assets", "/_nextish/a.js", "/robots.txt/", "/sitemap.xml", "//elsewhere.test/a", "/.well-known/assetlinks.json"]) {
    const {calls, response} = await send(path);
    assert.equal(response.status, 302, path);
    assert.equal(response.headers.get("location"), `${site}${path}`, path);
    assert.equal(new URL(response.headers.get("location")).origin, site, path);
    assert.equal(calls.length, 0, path);
  }
});

test("robots.txt lets every crawler in and names no sitemap", async () => {
  const {calls, response} = await send("/robots.txt");
  assert.equal(await response.text(), "User-agent: *\nAllow: /\n");
  assert.equal(calls.length, 0);
});

test("only GET and HEAD are answered", async () => {
  for (const method of ["POST", "PUT", "PATCH", "DELETE", "OPTIONS"]) {
    const {calls, response} = await send("/", {method});
    assert.equal(response.status, 405, method);
    assert.equal(response.headers.get("allow"), "GET, HEAD");
    assert.equal(calls.length, 0);
  }
  assert.equal((await send("/", {method: "HEAD"})).calls[0].method, "HEAD");
});

test("http moves to https on the same address", async () => {
  const {calls, response} = await send("/events/a/?b=1", {base: "http://www.example-events.test"});
  assert.equal(response.status, 301);
  assert.equal(response.headers.get("location"), `${own}/events/a/?b=1`);
  assert.equal(calls.length, 0);
});

test("the website sees the listed request headers and nothing else", async () => {
  const listed = Object.fromEntries(FORWARDED_HEADERS.map((name) => [name, `sent-${name}`]));
  const {calls} = await send("/", {headers: {...listed, "cookie": "session=1", "authorization": "Bearer x", "referer": "https://a.test/",
    "cf-connecting-ip": "192.0.2.1", "x-forwarded-for": "192.0.2.1", "x-anything": "1"}});
  assert.deepEqual(Object.fromEntries(calls[0].headers), listed);
});

test("cookies never reach the visitor, and HTML carries the security headers", async () => {
  const {response} = await send("/", {answer: () => {
    const answer = page();
    answer.headers.append("set-cookie", "a=1");
    answer.headers.append("set-cookie", "b=2");
    return answer;
  }});
  assert.equal(response.headers.get("set-cookie"), null);
  assert.deepEqual(response.headers.getSetCookie(), []);
  for (const [name, value] of Object.entries(HTML_HEADERS)) assert.equal(response.headers.get(name), value, name);
});

test("a missing page, a failure, a redirect and a not-modified answer keep their status", async () => {
  const missing = await send("/", {answer: () => new Response("<h1>Missing</h1>", {status: 404, headers: {"content-type": "text/html"}})});
  assert.equal(missing.response.status, 404);
  assert.equal((await send("/", {answer: () => new Response("", {status: 503, headers: {"retry-after": "30"}})})).response.status, 503);
  assert.equal((await send("/", {answer: () => new Response(null, {status: 304})})).response.status, 304);
  for (const [location, expected] of [["/host/", `${site}/host/`], [`${pages}/host/?a=1`, `${site}/host/?a=1`], ["https://www.main-site.test/x", "https://www.main-site.test/x"]]) {
    const {calls, response} = await send("/", {answer: () => new Response(null, {status: 301, headers: {location}})});
    assert.equal(response.status, 301);
    assert.equal(response.headers.get("location"), expected);
    // One request to the website, whatever it answers.
    assert.equal(calls.length, 1);
  }
});

test("a website that cannot be reached, or stops the Worker as a bot, gives a plain 503 and a log line", async (t) => {
  const log = t.mock.method(console, "error", () => {});
  for (const answer of [() => {throw new Error("network down");},
    () => new Response("<script>challenge</script>", {status: 403, headers: {"cf-mitigated": "challenge", "content-type": "text/html"}})]) {
    const {response} = await send("/", {answer});
    assert.equal(response.status, 503);
    assert.equal(response.headers.get("cache-control"), "no-store");
    assert.doesNotMatch(await response.text(), /script|network/u);
  }
  assert.equal(log.mock.callCount(), 2);
});

test("both settings must be bare https origins", async () => {
  assert.equal(originSetting(env, "SITE_ORIGIN"), site);
  for (const value of [undefined, "", "main-site.test", "http://main-site.test", `${site}/`, `${site}/path`]) {
    assert.throws(() => originSetting({PAGE_ORIGIN: value}, "PAGE_ORIGIN"), /PAGE_ORIGIN/u, String(value));
  }
  await assert.rejects(worker.fetch(new Request(own), {}), /SITE_ORIGIN/u);
  await assert.rejects(worker.fetch(new Request(own), {SITE_ORIGIN: site}), /PAGE_ORIGIN/u);
});

test("wrangler.toml opens no other address, names no zone and holds no secret", () => {
  const wrangler = fs.readFileSync(new URL("./wrangler.toml", import.meta.url), "utf8");
  assert.match(wrangler, /^main = "src\/index\.mjs"$/mu);
  assert.match(wrangler, /^workers_dev = false$/mu);
  assert.match(wrangler, /^preview_urls = false$/mu);
  assert.match(wrangler, /^invocation_logs = false$/mu);
  assert.doesNotMatch(wrangler, /^\s*(?:\[?\[?routes?\b|zone_|(?:SITE|PAGE)_ORIGIN\s*=|\w*(?:token|secret)\w*\s*=)/imu);
});
