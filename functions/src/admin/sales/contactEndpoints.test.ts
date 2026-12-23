import assert from "node:assert/strict";
import {test} from "node:test";
import type {HttpsError} from "firebase-functions/v2/https";
import {endpointKinds, normalizeEndpoints, normalizeInstagram,
  normalizeWebsite, type ContactEndpoint, type EndpointKind} from
  "./contactEndpoints";
import {salesErrorDetails} from "./errors";

const endpoint = (kind: EndpointKind, value: string): ContactEndpoint =>
  ({kind, value, verificationStatus: "unverified"});

test("one Instagram handle, however it was written", () => {
  for (const value of ["Example.Lantern", "@example.lantern",
    "example.lantern ", "https://www.instagram.com/Example.Lantern/?hl=en",
    "instagram.com/example.lantern"]) {
    assert.equal(normalizeInstagram(value), "example.lantern", value);
  }
  for (const value of ["", "two words", "https://example.com/example.lantern",
    "https://instagram.com/"]) {
    assert.equal(normalizeInstagram(value), null, value);
  }
});

test("one website, however it was written", () => {
  for (const value of ["example.com", "http://Example.com/",
    "https://example.com/#top"]) {
    assert.equal(normalizeWebsite(value), "https://example.com", value);
  }
  assert.equal(normalizeWebsite("example.com/walks/"),
    "https://example.com/walks");
  for (const value of ["not a site", "javascript:alert(1)", "localhost",
    "https://user:pass@example.com", "https://instagram.com/example.lantern"]) {
    assert.equal(normalizeWebsite(value), null, value);
  }
});

test("a person's addresses are stored once, and each kind is checked", () => {
  assert.deepEqual(normalizeEndpoints([
    endpoint("email", " Person@Example.test "),
    endpoint("instagram", "@Example.Lantern"),
    endpoint("instagram", "https://instagram.com/example.lantern"),
    endpoint("website", "example.com/")]).map((row) => [row.kind, row.value]),
  [["email", "person@example.test"], ["instagram", "example.lantern"],
    ["website", "https://example.com"]]);
  for (const bad of [endpoint("instagram", "https://example.com/me"),
    endpoint("website", "https://instagram.com/me"),
    endpoint("email", "nobody"), endpoint("phone", "call me")]) {
    assert.throws(() => normalizeEndpoints([bad]), (error: unknown) =>
      salesErrorDetails(error as HttpsError)?.code ===
        "endpoint_not_recognized", bad.kind);
  }
});

test("a channel list names kinds and never an address", () => {
  const kinds = endpointKinds([endpoint("website", "https://example.com"),
    endpoint("email", "person@example.test"),
    endpoint("email", "other@example.test")]);
  assert.deepEqual(kinds, ["email", "website"]);
  assert.deepEqual(endpointKinds(undefined), []);
});
