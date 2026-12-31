import {expect, it} from "vitest";
import {canonicalProductionRedirect, isOwnAddressRead, websiteRequestHostname} from "./surfaceHostPolicy";
import {brand} from "@catch/brand";

it(`sends the production Firebase hosts to ${brand.web.domain}, keeping the path and query`, () => {
  expect(canonicalProductionRedirect("catch-dating-app-64e51.web.app", "/organizers/mumbai/moonmoth/", "?ref=ig", true))
    .toBe(`${brand.web.origin}/organizers/mumbai/moonmoth/?ref=ig`);
  expect(canonicalProductionRedirect("catch-dating-app-64e51.firebaseapp.com", "/", "", true))
    .toBe(`${brand.web.origin}/`);
});

it("leaves Firebase Auth handlers, API calls, previews, other hosts and non-production runtimes alone", () => {
  expect(canonicalProductionRedirect("catch-dating-app-64e51.firebaseapp.com", "/__/auth/handler", "", true)).toBeNull();
  expect(canonicalProductionRedirect("catch-dating-app-64e51.web.app", "/api/join-waitlist", "", true)).toBeNull();
  expect(canonicalProductionRedirect("catch-dating-app-64e51--next-candidate-tnpxnhes.web.app", "/", "", true)).toBeNull();
  expect(canonicalProductionRedirect(brand.web.domain, "/", "", true)).toBeNull();
  expect(canonicalProductionRedirect("catchdates-dev.web.app", "/", "", true)).toBeNull();
  expect(canonicalProductionRedirect(null, "/", "", true)).toBeNull();
  expect(canonicalProductionRedirect("catch-dating-app-64e51.web.app", "/", "", false)).toBeNull();
});

it("lets the Worker for organizers' own addresses read their page and its files, and nothing else", () => {
  const firebase = "catch-dating-app-64e51.web.app";
  for (const path of ["/site/www.example-events.test", "/_next/static/a.js", "/assets/a.svg", "/fonts/a.woff2", "/favicon.ico"]) {
    expect(isOwnAddressRead(firebase, path)).toBe(true);
    expect(canonicalProductionRedirect(firebase, path, "", true)).toBeNull();
    expect(isOwnAddressRead(brand.web.domain, path)).toBe(false);
  }
  for (const path of ["/", "/sites/", "/organizers/", "/account/"]) expect(isOwnAddressRead(firebase, path)).toBe(false);
});
