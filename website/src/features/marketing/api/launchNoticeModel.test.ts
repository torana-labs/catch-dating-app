import {describe, expect, it} from "vitest";
import {websiteCities} from "@content/markets";
import {isJoinWaitlistHttpRequest} from "../../../shared/api/joinWaitlistContract";
import {launchNoticeRequest} from "./launchNoticeModel";

describe("launchNoticeRequest", () => {
  it("is a phone-only member request with marketing off unless ticked", () => {
    const request = launchNoticeRequest("Pune", "+919876543210", false);
    expect(isJoinWaitlistHttpRequest(request)).toBe(true);
    expect(request).toMatchObject({role: "member", whatsapp: {launchNotice: true, marketing: false}});
    expect(request).not.toHaveProperty("email");
    expect(launchNoticeRequest("Pune", "+919876543210", true).whatsapp?.marketing).toBe(true);
  });

  it("carries what the person would come to only when they picked something", () => {
    const request = launchNoticeRequest("Pune", "+919876543210", false, undefined, ["runs", "nights_out"]);
    expect(isJoinWaitlistHttpRequest(request)).toBe(true);
    expect(request.whatsapp?.interests).toEqual(["runs", "nights_out"]);
    expect(launchNoticeRequest("Pune", "+919876543210", false).whatsapp).not.toHaveProperty("interests");
  });

  it("names a listed city by catalog id and country, with how the site reached it", () => {
    const pune = websiteCities.find((city) => city.slug === "pune")!;
    const request = launchNoticeRequest(pune.label, "+919876543210", false, {slug: "pune", source: "network_guess"});
    expect(isJoinWaitlistHttpRequest(request)).toBe(true);
    expect(request).toMatchObject({city: pune.label, cityId: pune.id, countryIsoCode: pune.countryIsoCode, citySource: "network_guess"});
    // An unknown source is left out rather than guessed.
    expect(launchNoticeRequest(pune.label, "+919876543210", false, {slug: "pune"})).not.toHaveProperty("citySource");
  });

  it("sends only the label for a city the website does not list", () => {
    const request = launchNoticeRequest("Atlantis", "+919876543210", false, {slug: "atlantis", source: "picked"});
    expect(request).not.toHaveProperty("cityId");
    expect(request).not.toHaveProperty("citySource");
    expect(isJoinWaitlistHttpRequest(request)).toBe(true);
  });
});
