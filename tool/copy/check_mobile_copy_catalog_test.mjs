#!/usr/bin/env node
import assert from "node:assert/strict";
import {
  catalogRows,
  fixedPluralCounts,
  validateMobileCopyCatalog,
} from "./check_mobile_copy_catalog.mjs";

const valid = {
  "@@locale": "en",
  greeting: "Hello",
  "@greeting": {
    description: "Greeting",
    "x-audience": "shared",
    "x-owner": "marketing",
    "x-surface": "startup",
    "x-max-chars": 20,
  },
};

assert.deepEqual(validateMobileCopyCatalog(valid), []);
assert.equal(catalogRows(valid)[0].key, "greeting");

const invalid = structuredClone(valid);
delete invalid["@greeting"]["x-owner"];
assert.ok(
  validateMobileCopyCatalog(invalid).some((error) => error.includes("x-owner")),
);

const identifierShaped = structuredClone(valid);
identifierShaped.hostsExampleVisiblecopyOrganizerid = "organizerId";
identifierShaped["@hostsExampleVisiblecopyOrganizerid"] = {
  description: "Identifier accidentally migrated into visible copy.",
  "x-audience": "host",
  "x-owner": "engineering",
  "x-surface": "host example",
};
assert.ok(
  validateMobileCopyCatalog(identifierShaped).some((error) =>
    error.includes("identifier-shaped Visiblecopy")
  ),
);
assert.deepEqual(
  validateMobileCopyCatalog(identifierShaped, {
    identifierAllowlist: new Set(["hostsExampleVisiblecopyOrganizerid"]),
  }),
  [],
);

// A count keeps its one form: "1 people" must not reach a screen.
const counts = {count: {type: "int"}, min: {type: "int"}, max: {type: "int"}, stop: {type: "int"}, name: {type: "String"}};
assert.deepEqual(fixedPluralCounts("{count} people are waiting", counts), [["{count} people", "count"]]);
assert.deepEqual(fixedPluralCounts("Search {count} people", {count: {type: "String"}}), [["{count} people", "count"]]);
for (const fine of [
  "{count, plural, =1{1 person} other{{count} people}} in line",
  "Plays {min} to {max} minutes",
  "Stop {stop} is now open",
  "{name} hosts tonight",
]) assert.deepEqual(fixedPluralCounts(fine, counts), [], fine);
const uncounted = structuredClone(valid);
uncounted.guests = "{count} guests";
uncounted["@guests"] = {...valid["@greeting"], placeholders: {count: {type: "int"}}};
assert.ok(validateMobileCopyCatalog(uncounted).some((error) => error.includes("reads wrong for one")));

console.log("Mobile copy catalog checks passed.");
