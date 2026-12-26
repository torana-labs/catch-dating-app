import assert from "node:assert/strict";
import fs from "node:fs";
import test from "node:test";
const read = name => JSON.parse(fs.readFileSync(new URL(`../../../${name}`, import.meta.url), "utf8"));
test("Hosting keeps API routes ahead of the site and association files deployable", () => {
  const {hosting} = read("website/next-hosting.preview.json");
  assert.equal(hosting.public, "public");
  assert(fs.statSync(new URL(`../../${hosting.public}`, import.meta.url)).isDirectory());
  assert.deepEqual(hosting.rewrites.at(-1), {source: "**", run: {serviceId: "catch-website-next-preview", region: "asia-south1", pinTag: true}});
  const routed = hosting.rewrites.slice(0, -1);
  assert(routed.length > 5 && routed.every(rule => rule.function?.functionId), "every other rule names a function");
  assert(!hosting.ignore.includes("**/.*"), "association files must remain deployable");
  assert(hosting.headers.some(rule => rule.source === "**" && rule.headers.some(header => header.key === "X-Robots-Tag" && header.value.includes("noindex"))));
});
test("the website has one Hosting setup", () => {
  assert.deepEqual(read("firebase.json").hosting.map(site => site.target).sort(), ["admin", "app", "host"]);
});
test("Hosting leaves the cache policy of public catalog pages to the runtime", () => {
  const preview = read("website/next-hosting.preview.json").hosting;
  // The proxy sets public, s-maxage=60 on authorized catalog pages; a Hosting
  // rule over these families would replace that decision with a static one.
  for (const rule of preview.headers.filter(item => item.headers.some(header => header.key.toLowerCase() === "cache-control"))) {
    assert.match(rule.source, /^\/demo\//u, `${rule.source} must not set Cache-Control over public pages`);
  }
});
