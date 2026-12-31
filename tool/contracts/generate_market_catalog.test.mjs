import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import test from "node:test";
import {
  canonicalMarketsFromCatalog,
  launchStatusForLifecycle,
  adTargetingFromCatalog,
  marketCatalogErrors,
  readMarketCatalog,
  repoRoot,
} from "../lib/market_catalog.mjs";
import {
  citiesNamed,
  cityTokens,
  compareHandLists,
  outputs,
  renderDartModule,
  renderRules,
  reservedSlugErrors,
  reservedWebsiteSlugs,
  schemaErrors,
  hostCitiesFromCatalog,
  websiteCitiesFromCatalog,
} from "./generate_market_catalog.mjs";
import {configCitiesDocument} from "../lib/location_markets.mjs";
import {createFunctionsRequire} from "../lib/repo_paths.mjs";
import * as schemaRegistry from "./generated/schema_contract_registry.mjs";

const catalog = readMarketCatalog();
const clone = () => structuredClone(catalog);
const city = (value, marketId) =>
  value.cities.find((entry) => entry.marketId === marketId);

test("the committed catalog passes its schema and cross-record rules", () => {
  assert.deepEqual(schemaErrors(catalog), []);
  assert.deepEqual(marketCatalogErrors(catalog), []);
});

test("every generated copy is current", () => {
  for (const output of outputs(catalog)) {
    const current = fs.readFileSync(path.join(repoRoot, output.path), "utf8");
    assert.equal(current, output.content, `${output.path} is stale`);
  }
});

test("lifecycles map onto the launch status apps already read", () => {
  assert.equal(launchStatusForLifecycle("live"), "launched");
  assert.equal(launchStatusForLifecycle("paused"), "paused");
  for (const lifecycle of ["hidden", "waitlist", "launching"]) {
    assert.equal(launchStatusForLifecycle(lifecycle), "planned");
  }
  const records = canonicalMarketsFromCatalog(catalog);
  assert.deepEqual(
    records.filter((record) => record.launchStatus === "launched")
      .map((record) => record.marketId),
    ["in-mh-mumbai", "in-mp-indore", "in-dl-delhi-ncr", "in-ka-bengaluru", "in-tg-hyderabad",
      "in-tn-chennai", "in-wb-kolkata", "in-mh-pune", "in-gj-ahmedabad", "in-ga-goa"]
  );
  for (const record of records) {
    const launched = record.launchStatus === "launched";
    assert.equal(record.profileSelectable, launched, record.marketId);
    assert.equal(record.exploreVisible, launched, record.marketId);
    assert.equal(record.hostCreatable, record.eventCreatable, record.marketId);
  }
});

test("hosts can set up in every Indian city, and in no other country yet", () => {
  // Within 80 km of a live city, whose hosts and venues these are.
  const underLiveNeighbour = new Set(["in-gj-gandhinagar", "in-up-meerut"]);
  for (const entry of catalog.cities) {
    assert.equal(entry.surfaces.hostCreatable,
      entry.countryIsoCode === "IN" && !underLiveNeighbour.has(entry.marketId), entry.marketId);
  }
  const host = hostCitiesFromCatalog(catalog);
  assert.ok(host.some((entry) => entry.id === "in-rj-jaipur"));
  assert.deepEqual(host.map((entry) => entry.label),
    host.map((entry) => entry.label).sort((a, b) => a.localeCompare(b, "en")));
  // Guests are still listed only the cities they were.
  assert.ok(!websiteCitiesFromCatalog(catalog).some((entry) => entry.id === "in-rj-jaipur"));
});

test("host flags go together, never in a paused city or a live city's suburb", () => {
  const value = clone();
  city(value, "in-rj-jaipur").surfaces.eventCreatable = false;
  city(value, "in-rj-udaipur").lifecycle = "paused";
  Object.assign(city(value, "in-gj-surat"), {latitude: 19.2183, longitude: 72.9781});
  const errors = marketCatalogErrors(value).join("\n");
  assert.match(errors, /in-rj-jaipur: hostCreatable and eventCreatable are on or off together/);
  assert.match(errors, /in-rj-udaipur: a paused city cannot be open to hosts/);
  assert.match(errors, /in-gj-surat: is within 80 km of live in-mh-mumbai/);
});

test("the schema rejects an unknown lifecycle and a missing surface", () => {
  const value = clone();
  city(value, "in-mh-pune").lifecycle = "soon";
  delete city(value, "in-mh-mumbai").surfaces.websiteListed;
  const errors = schemaErrors(value).join("\n");
  assert.match(errors, /lifecycle/);
  assert.match(errors, /websiteListed/);
});

test("cross-record rules catch collisions and lifecycle misuse", () => {
  const value = clone();
  city(value, "in-mh-pune").aliases.push("bombay");
  city(value, "in-rj-jaipur").surfaces.exploreVisible = true;
  city(value, "np-p3-kathmandu").surfaces.websiteListed = true;
  city(value, "in-tg-hyderabad").launchDate = "2026-12-01";
  value.countries[0].defaultMarketId = "np-p3-kathmandu";
  const errors = marketCatalogErrors(value).join("\n");
  assert.match(errors, /alias "bombay" of in-mh-pune already names in-mh-mumbai/);
  assert.match(errors, /in-rj-jaipur: exploreVisible needs lifecycle live/);
  assert.match(errors, /np-p3-kathmandu: a hidden city cannot be websiteListed/);
  assert.match(errors, /in-tg-hyderabad: launchDate is only for a launching city/);
  assert.match(errors, /IN: defaultMarketId np-p3-kathmandu is in another country/);
});

test("ad blocks need location IDs when on, live cities for guest ads, and no shared IDs", () => {
  const value = clone();
  city(value, "in-mp-indore").ads = {host: "on", guest: "off"};
  Object.assign(city(value, "in-ka-bengaluru"), {lifecycle: "waitlist"}).ads.guest = "on";
  city(value, "np-p3-kathmandu").ads = {host: "on", guest: "off", metaCityKeys: ["1"], googleGeoTargetIds: [2]};
  city(value, "in-tg-hyderabad").ads = {host: "on", guest: "off", metaCityKeys: ["1035921"], googleGeoTargetIds: [3]};
  const errors = marketCatalogErrors(value).join("\n");
  assert.match(errors, /in-mp-indore: ads switched on need metaCityKeys and googleGeoTargetIds/);
  assert.match(errors, /in-ka-bengaluru: guest ads need lifecycle live, not waitlist/);
  assert.match(errors, /np-p3-kathmandu: a hidden city cannot run host ads/);
  assert.match(errors, /Meta city key "meta:1035921" of in-tg-hyderabad already names in-mh-mumbai/);
  const bad = clone();
  city(bad, "in-mh-mumbai").ads.host = "yes";
  assert.match(schemaErrors(bad).join("\n"), /host/);
});

test("ad targeting is read per programme from the catalog", () => {
  const host = adTargetingFromCatalog(catalog, "host");
  assert.ok(host.marketIds.includes("in-mh-mumbai"));
  assert.ok(!host.marketIds.includes("in-mp-indore"));
  assert.equal(host.metaCityKeys.length, new Set(host.metaCityKeys).size);
  assert.deepEqual(adTargetingFromCatalog(catalog, "guest").marketIds, []);
  assert.throws(() => adTargetingFromCatalog(catalog, "everyone"), /Unknown ad programme/);
});

test("a launching city may carry a real launch date", () => {
  const value = clone();
  const jaipur = city(value, "in-rj-jaipur");
  jaipur.lifecycle = "launching";
  jaipur.launchDate = "2027-01-15";
  assert.deepEqual(marketCatalogErrors(value), []);
  jaipur.launchDate = "2027-02-30";
  assert.match(marketCatalogErrors(value).join("\n"), /not a real date/);
});

test("rules keep the launch-market block in step with live cities", () => {
  const rules = fs.readFileSync(path.join(repoRoot, "firestore.rules"), "utf8");
  const value = clone();
  const jaipur = city(value, "in-rj-jaipur");
  jaipur.lifecycle = "live";
  Object.assign(jaipur.surfaces, {
    profileSelectable: true,
    hostCreatable: true,
    eventCreatable: true,
    exploreVisible: true,
  });
  const next = renderRules(value, rules);
  assert.match(next, /'in-ga-goa',\n {8}'in-rj-jaipur'\n {6}\];/);
  assert.equal(renderRules(catalog, next), rules);
  assert.throws(() => renderRules(catalog, "service cloud.firestore {}"),
    /markers/);
});

test("Dart output escapes dollar signs and keeps lines within 80 columns", () => {
  const dart = renderDartModule(catalog);
  assert.match(dart, /currencySymbol: 'A\\\$',/);
  for (const line of dart.split("\n")) {
    assert.ok(line.length <= 80, `over 80 columns: ${line}`);
  }
});

test("the scanner counts distinct catalog cities named in literals", () => {
  const tokens = cityTokens(catalog);
  assert.equal(citiesNamed(`["mumbai", "Bombay", "in-mh-mumbai"]`, tokens), 1);
  assert.equal(
    citiesNamed(`const c = ['Pune', "in-mp-indore", \`bangalore\`];`, tokens),
    3
  );
  assert.equal(citiesNamed("Mumbai and Pune in prose", tokens), 0);
});

test("the allowlist only shrinks and rejects new hand-maintained lists", () => {
  const entry = (cities) => ({cities, kind: "pending", reason: "Migrates in PR 3."});
  const allowlist = {"a.ts": entry(6), "b.ts": entry(4)};
  const result = compareHandLists({"a.ts": 6, "b.ts": 3, "c.ts": 3}, allowlist);
  assert.equal(result.errors.length, 1);
  assert.match(result.errors[0], /^c\.ts: names 3 catalog cities \(0 allowed\)/);
  assert.deepEqual(result.stale, [{file: "b.ts", count: 3}]);
  assert.match(
    compareHandLists({}, {"d.ts": {cities: 3, kind: "other"}}).errors[0],
    /kind \(pending, fixture or reference\)/
  );
});

test("config/cities validates against its Firestore contract", () => {
  const requireFromFunctions = createFunctionsRequire();
  const Ajv = requireFromFunctions("ajv");
  const addFormats = requireFromFunctions("ajv-formats");
  const ajv = new (Ajv.default ?? Ajv)({allErrors: true, strict: false});
  (addFormats.default ?? addFormats)(ajv);
  const validate = ajv.compile(schemaRegistry.configCitiesDocumentSchema);
  const doc = configCitiesDocument();
  assert.ok(validate(doc), JSON.stringify(validate.errors));
  assert.equal(doc.version, 3);
  assert.deepEqual(doc.countries.map((country) => country.isoCode),
    ["IN", "NP", "AU", "US"]);
  const pune = doc.markets.find((market) => market.marketId === "in-mh-pune");
  assert.equal(pune.lifecycle, "live");
  assert.equal(pune.websiteListed, true);
  assert.equal(pune.launchStatus, "launched");
  const jaipur = doc.markets.find((market) => market.marketId === "in-rj-jaipur");
  assert.equal(jaipur.lifecycle, "hidden");
  assert.equal(jaipur.websiteListed, false);
  assert.equal(jaipur.launchStatus, "planned");
  for (const city of doc.cities) assert.equal(city.lifecycle, "live");
});

test("a reference allowlist entry needs a test that reads the catalog", () => {
  const entry = (validatedBy) =>
    ({"x.json": {cities: 3, kind: "reference", reason: "Selects cities by slug.", validatedBy}});
  const errorsFor = (validatedBy) =>
    compareHandLists({"x.json": 3}, entry(validatedBy)).errors.join("\n");
  assert.match(errorsFor(undefined), /needs validatedBy/);
  assert.match(errorsFor("operations/test/missing.test.mjs"), /does not exist/);
  assert.match(errorsFor("tool/contracts/market_catalog_fixture_reader.test.mjs"),
    /does not exist/);
  assert.match(errorsFor("tool/run.test.mjs"), /does not read contracts\/catalogs\/markets.json/);
  assert.equal(errorsFor("operations/test/supply-intake-market-catalog.test.mjs"), "");
});

test("no city slug or alias takes a website path", () => {
  const reserved = reservedWebsiteSlugs();
  for (const slug of ["cities", "explore", "host", "organizers", "api"]) assert.ok(reserved.has(slug), slug);
  assert.deepEqual(reservedSlugErrors(catalog, reserved), []);
  const value = clone();
  city(value, "in-mh-pune").aliases.push("cities");
  assert.match(reservedSlugErrors(value, reserved).join("\n"), /in-mh-pune: "cities" is a website path/);
});

test("each country's currency is listed once, with the same symbol", () => {
  const catalog = structuredClone(readMarketCatalog());
  catalog.currencies.push({...catalog.currencies[0]});
  catalog.countries[1] = {...catalog.countries[1], currencySymbol: "?"};
  catalog.countries[2] = {...catalog.countries[2], currencyCode: "XYZ"};
  const errors = marketCatalogErrors(catalog);
  assert.ok(errors.some((error) => error.startsWith("Duplicate currency")));
  assert.ok(errors.some((error) => error.includes("differs from currency")));
  assert.ok(errors.some((error) => error.includes("XYZ is not in currencies")));
});
