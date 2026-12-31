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

it(`sends the retired domain to ${brand.web.domain}, except app link files, Auth handlers and API calls`, () => {
  expect(canonicalProductionRedirect("catchdates.com", "/host/", "?utm_source=ig", true)) // brand-literal-ok: retired domain
    .toBe(`${brand.web.origin}/host/?utm_source=ig`);
  expect(canonicalProductionRedirect("www.catchdates.com", "/", "", true)).toBe(`${brand.web.origin}/`); // brand-literal-ok: retired domain
  expect(canonicalProductionRedirect("catchdates.com", "/.well-known/apple-app-site-association", "", true)).toBeNull(); // brand-literal-ok: retired domain
  expect(canonicalProductionRedirect("catchdates.com", "/__/auth/handler", "", true)).toBeNull(); // brand-literal-ok: retired domain
  expect(canonicalProductionRedirect("catchdates.com", "/api/join-waitlist", "", true)).toBeNull(); // brand-literal-ok: retired domain
  expect(canonicalProductionRedirect("catchdates.com", "/", "", false)).toBeNull(); // brand-literal-ok: retired domain
});

it("keeps forwarded retired hosts so the redirect can see them", () => {
  const headers = new Headers({"host": "catch-website-next-abc123-el.a.run.app", "x-forwarded-host": "catchdates.com"}); // brand-literal-ok: retired domain
  expect(websiteRequestHostname(headers, "catch-website-next")).toBe("catchdates.com"); // brand-literal-ok: retired domain
});

it("lets the Worker for organizers' own addresses read their page and its files, and nothing else", () => {
  const firebase = "catch-dating-app-64e51.web.app";
  for (const path of ["/site/www.example-events.test", "/_next/static/a.js", "/assets/a.svg", "/fonts/a.woff2", "/favicon.ico"]) {
    expect(isOwnAddressRead(firebase, path)).toBe(true);
    expect(canonicalProductionRedirect(firebase, path, "", true)).toBeNull();
    expect(isOwnAddressRead(brand.web.domain, path)).toBe(false);
    expect(canonicalProductionRedirect("catchdates.com", path, "", true)).toBe(`${brand.web.origin}${path}`); // brand-literal-ok: retired domain kept only to redirect
  }
  for (const path of ["/", "/sites/", "/organizers/", "/account/"]) expect(isOwnAddressRead(firebase, path)).toBe(false);
});
