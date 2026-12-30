import {brand} from "@catch/brand";
import {expect, it} from "vitest";
import {customDomainPage, privatePageIds} from "../app/privatePages";
import {privatePageMetadata, privatePageTitle} from "./privatePageMetadata";

it("titles a private page by its kind and keeps it out of search and referrers", () => {
  const form = privatePageMetadata("public_form");
  expect(privatePageTitle("public_form")).toBe(`Organizer form | ${brand.name}`);
  expect(form.description).toBe("Complete a secure organizer form in your browser without downloading an app.");
  expect(form.alternates?.canonical).toBe(`${brand.web.origin}/f/`);
  expect(form.openGraph?.images).toEqual([expect.objectContaining({
    url: expect.stringMatching(/\/assets\/og\/form\.png\?v=[0-9a-f]{12}$/u)})]);
  for (const page of [...privatePageIds, customDomainPage] as const) {
    const {robots, referrer} = privatePageMetadata(page);
    expect([robots, referrer], page).toEqual(["noindex, nofollow", "no-referrer"]);
  }
});

it("says nothing about what a wedding link opens", () => {
  expect(privatePageMetadata("programme_hotel")).toEqual(privatePageMetadata("programme_trip"));
  expect(privatePageTitle("programme_hotel")).toBe(`Your wedding link | ${brand.name}`);
});

it("gives another host only the bare name", () => {
  expect(privatePageMetadata(customDomainPage)).toEqual({robots: "noindex, nofollow", referrer: "no-referrer"});
  expect(privatePageTitle(customDomainPage)).toBe(brand.name);
});
