import assert from "node:assert/strict";
import test from "node:test";
import fs from "node:fs";
import {probePage, productionProbeContracts} from "./probeProduction.mjs";
import {brand} from "@catch/brand";

const contract = {
  path: "/privacy/",
  title: `Privacy policy | ${brand.name}`,
  canonicalPath: "/privacy/",
  markers: ["Privacy policy"],
};

test("production probes include the dynamic public Forms runtime", () => {
  assert.deepEqual(
    productionProbeContracts.find((entry) => entry.path.startsWith("/f/")),
    {
      path: "/f/__catch_public_form_route_probe__/",
      title: `Organizer form | ${brand.name}`,
      canonicalPath: "/f/",
      markers: [],
    }
  );
});

test("production probe accepts the expected route contract", async () => {
  const result = await probePage({
    baseUrl: brand.web.origin,
    contract,
    timeoutMs: 100,
    fetchImpl: async () => new Response(
      `<title>Privacy policy | ${brand.name}</title><link rel="canonical" href="${brand.web.origin}/privacy/" /><h1>Privacy policy</h1>`,
      {status: 200}
    ),
  });

  assert.equal(result.ok, true);
  assert.deepEqual(result.findings, []);
});
test("production probe reports status, metadata, and content drift", async () => {
  const result = await probePage({
    baseUrl: brand.web.origin,
    contract,
    timeoutMs: 100,
    fetchImpl: async () => new Response("not found", {status: 404}),
  });

  assert.equal(result.ok, false);
  assert.deepEqual(result.findings, [
    "expected HTTP 200, received 404",
    `missing title: Privacy policy | ${brand.name}`,
    `missing canonical: ${brand.web.origin}/privacy/`,
    "missing marker: Privacy policy",
  ]);
});


test("production probes check the retired directory's redirect to Explore", async () => {
  const directory = productionProbeContracts.find((entry) => entry.path === "/organizers/");
  assert.deepEqual(directory, {path: "/organizers/", status: 301, location: "/explore/?show=organisers"});
  const redirect = (location, status = 301) => async () => new Response(null, {status, headers: location ? {location} : {}});
  for (const location of [`${brand.web.origin}/explore/?show=organisers`, "/explore/?show=organisers"]) {
    const result = await probePage({baseUrl: brand.web.origin, contract: directory, timeoutMs: 100, fetchImpl: redirect(location)});
    assert.deepEqual(result.findings, []);
  }
  const stale = await probePage({baseUrl: brand.web.origin, contract: directory, timeoutMs: 100,
    fetchImpl: async () => new Response(`<title>Organisers, clubs and communities | ${brand.name}</title>`, {status: 200})});
  assert.deepEqual(stale.findings, ["expected HTTP 301, received 200",
    `expected redirect to ${brand.web.origin}/explore/?show=organisers, received none`]);
  const elsewhere = await probePage({baseUrl: brand.web.origin, contract: directory, timeoutMs: 100,
    fetchImpl: redirect("https://unrelated.example/explore/?show=organisers")});
  assert.equal(elsewhere.ok, false);
});

test("production probes check the retired host application's redirect to the trial", async () => {
  const application = productionProbeContracts.find((entry) => entry.path === "/host/apply/");
  assert.deepEqual(application, {path: "/host/apply/", status: 301, location: "/host/#start"});
  const result = await probePage({baseUrl: brand.web.origin, contract: application, timeoutMs: 100,
    fetchImpl: async () => new Response(null, {status: 301, headers: {location: `${brand.web.origin}/host/#start`}})});
  assert.deepEqual(result.findings, []);
});

test("production probes follow the canonical organiser and preserved visitor metadata", () => {
  const meta = JSON.parse(fs.readFileSync(new URL("../src/content/meta.json", import.meta.url), "utf8"));
  for (const [path, routeId] of [["/", "home"], ["/explore/", "visitor_discovery"]]) {
    const probe = productionProbeContracts.find((entry) => entry.path === path);
    const route = meta.routes[routeId];
    assert.ok(probe, `missing production probe for ${path}`);
    assert.equal(probe.title, route.title);
    assert.equal(probe.canonicalPath, route.canonicalPath);
    for (const marker of probe.markers) assert.ok(route.description.includes(marker), `marker must exist in the generated ${path} metadata`);
  }
});
